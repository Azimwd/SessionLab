import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { Reveal } from '../../pages/Effects';
import { EFFECT_DROP_MS } from './effect-drop-choreography';

const preferences = vi.hoisted(() => ({ profile: false, system: false }));
const mediaListeners = new Set<(event: { matches: boolean }) => void>();
vi.mock('../../app', () => ({ useApp: () => ({ reduced: preferences.profile }), useData: vi.fn(), useAction: vi.fn() }));
vi.mock('motion/react', async importOriginal => {
  const { createElement, forwardRef } = await import('react');
  // Playback is inspected in the browser; these tests exercise state and timers.
  const div = forwardRef<HTMLDivElement, Record<string, any>>(({ initial, animate, transition, ...props }, ref) => createElement('div', { ...props, ref }));
  return { ...await importOriginal<typeof import('motion/react')>(), motion: { div }, useReducedMotion: () => preferences.system };
});

const effect = {
  title: 'Ключ проводника', category: 'gift', rarity: 'common',
  description: 'Один раз перебросьте проверку выживания.',
  duration: 'До конца сессии', use_limit: 1, homebrew: true,
};
const roll = { id: 42, status: 'active', snapshot: effect, choices: [] };

beforeEach(() => {
  preferences.profile = false; preferences.system = false; mediaListeners.clear(); vi.useFakeTimers();
  vi.spyOn(window, 'matchMedia').mockReturnValue({
    get matches() { return preferences.system; },
    media: '(prefers-reduced-motion: reduce)',
    addEventListener: (_type: string, listener: (event: { matches: boolean }) => void) => mediaListeners.add(listener),
    removeEventListener: (_type: string, listener: (event: { matches: boolean }) => void) => mediaListeners.delete(listener),
  } as unknown as MediaQueryList);
});
afterEach(() => { cleanup(); vi.useRealTimers(); vi.restoreAllMocks(); });

describe('D&D effect card drop', () => {
  it('animates the confirmed card, then exposes its full mechanic once', () => {
    expect(EFFECT_DROP_MS).toBe(10_000);
    const { container } = render(<Reveal roll={roll} close={vi.fn()} choose={vi.fn()} busy={false}/>);
    expect(container.ownerDocument.querySelector('.effect-drop-face')).toHaveTextContent(effect.title);
    expect(screen.queryByRole('heading', { name: effect.title })).not.toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Пропустить анимацию' })).toBeEnabled();
    act(() => vi.advanceTimersByTime(4200));
    expect(document.querySelector('.effect-drop-stage')).not.toBeNull();
    expect(screen.queryByRole('heading', { name: effect.title })).not.toBeInTheDocument();
    act(() => vi.advanceTimersByTime(EFFECT_DROP_MS - 4201));
    expect(screen.queryByRole('heading', { name: effect.title })).not.toBeInTheDocument();
    act(() => vi.advanceTimersByTime(1));
    expect(screen.getByRole('heading', { name: effect.title })).toBeVisible();
    expect(screen.getByText(effect.description)).toBeVisible();
    expect(screen.getByText('Сохранено · карточка #42')).toBeVisible();
    expect(container.ownerDocument.querySelector('.effect-drop-stage')).toBeNull();
  });

  it('skips immediately without closing or selecting another outcome', () => {
    const close = vi.fn(), choose = vi.fn();
    render(<Reveal roll={roll} close={close} choose={choose} busy={false}/>);
    fireEvent.click(screen.getByRole('button', { name: 'Пропустить анимацию' }));
    expect(screen.getByRole('heading', { name: effect.title })).toBeVisible();
    act(() => vi.advanceTimersByTime(EFFECT_DROP_MS));
    expect(screen.getAllByRole('heading', { name: effect.title })).toHaveLength(1);
    expect(close).not.toHaveBeenCalled();
    expect(choose).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole('button', { name: 'Продолжить историю' }));
    expect(close).toHaveBeenCalledOnce();
  });

  it.each(['profile', 'system'] as const)('shows the result immediately with %s reduced motion', key => {
    preferences[key] = true;
    render(<Reveal roll={roll} close={vi.fn()} choose={vi.fn()} busy={false}/>);
    expect(screen.getByRole('heading', { name: effect.title })).toBeVisible();
    expect(screen.queryByRole('button', { name: 'Пропустить анимацию' })).not.toBeInTheDocument();
    expect(document.querySelector('.effect-drop-stage')).toBeNull();
  });

  it('replays the same confirmed card without selecting another outcome', () => {
    const choose = vi.fn();
    render(<Reveal roll={roll} close={vi.fn()} choose={choose} busy={false}/>);
    act(() => vi.advanceTimersByTime(EFFECT_DROP_MS));
    fireEvent.click(screen.getByRole('button', { name: 'Повторить анимацию' }));
    expect(document.querySelector('.effect-drop-face')).toHaveTextContent(effect.title);
    act(() => vi.advanceTimersByTime(EFFECT_DROP_MS));
    expect(screen.getByRole('heading', { name: effect.title })).toBeVisible();
    expect(choose).not.toHaveBeenCalled();
  });

  it('honours reduced motion when it changes during the drop', () => {
    const view = render(<Reveal roll={roll} close={vi.fn()} choose={vi.fn()} busy={false}/>);
    act(() => {
      preferences.system = true;
      for (const listener of mediaListeners) listener({ matches: true });
    });
    expect(screen.getByRole('heading', { name: effect.title })).toBeVisible();
    expect(document.querySelector('.effect-drop-stage')).toBeNull();
    act(() => {
      preferences.system = false;
      for (const listener of mediaListeners) listener({ matches: false });
    });
    expect(document.querySelector('.effect-drop-stage')).toBeNull();
    view.unmount();
    expect(mediaListeners.size).toBe(0);
  });

  it('keeps all server-provided choices and shows the accepted choice without replaying', () => {
    const choose = vi.fn(), close = vi.fn();
    const choices = [effect, { ...effect, title: 'Перо рассказчика' }, { ...effect, title: 'Тихий шаг' }];
    const pending = { ...roll, status: 'rolled', snapshot: {}, choices };
    const view = render(<Reveal roll={pending} close={close} choose={choose} busy={false}/>);
    act(() => vi.advanceTimersByTime(EFFECT_DROP_MS));
    for (const choice of choices) expect(screen.getByRole('heading', { name: choice.title })).toBeVisible();
    fireEvent.click(screen.getAllByRole('button', { name: 'Выбрать эту' })[1]);
    expect(choose).toHaveBeenCalledExactlyOnceWith(1);
    view.rerender(<Reveal roll={{ ...roll, snapshot: choices[1] }} close={close} choose={choose} busy={false}/>);
    expect(screen.getByRole('heading', { name: 'Перо рассказчика' })).toBeVisible();
    expect(document.querySelector('.effect-drop-stage')).toBeNull();
  });
});
