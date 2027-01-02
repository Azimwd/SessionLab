import { act, cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import DiceEffects from './DiceEffects';
const mocks=vi.hoisted(()=>({app:{cid:'1',masterMode:false,user:{id:2},reduced:false},request:vi.fn()}));
vi.mock('../../app',()=>({useApp:()=>mocks.app}));
vi.mock('../../api/client',async original=>({...await original<typeof import('../../api/client')>(),request:mocks.request}));
vi.mock('./dice/DiceScene',()=>({default:({event,preview}:{event:any;preview:any[]})=><div data-testid="dice-stage">{event?`event-${event.id}`:`preview-${preview.length}`}</div>}));
const event={id:7,actor:2,session:1,kind:'roll',payload:{roll:{terms:[{sides:20,values:[12]}]}}};
function local(ev=event,campaign='1') {fireEvent(window,new CustomEvent('sl:roll',{detail:{campaign,event:ev}}));}
beforeEach(()=>{
  localStorage.clear();mocks.app.reduced=false;mocks.request.mockReset();mocks.request.mockResolvedValue({cursor:0,events:[],more:false});
  vi.spyOn(window,'matchMedia').mockReturnValue({matches:false,addEventListener:vi.fn(),removeEventListener:vi.fn()} as any);
});
afterEach(()=>{cleanup();vi.restoreAllMocks();vi.useRealTimers();});
it('starts with a history baseline and never repeats an own POST delivered again by polling',async()=>{
  vi.useFakeTimers();render(<DiceEffects/>);
  await act(async()=>{});expect(mocks.request.mock.calls[0][0]).not.toContain('cursor=');
  await act(async()=>local());expect(screen.getByTestId('dice-stage')).toHaveTextContent('event-7');
  fireEvent.click(screen.getByLabelText('Скрыть текущую анимацию кубиков'));
  mocks.request.mockResolvedValue({cursor:7,events:[{...event,dice:[{sides:20,value:12,kept:true,label:'Бросок'}]}],more:false});
  await act(async()=>{await vi.advanceTimersByTimeAsync(2000);});
  expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();
});
it('persists false settings and consumes muted foreign rolls without replay on re-enabling',async()=>{
  render(<DiceEffects/>);await waitFor(()=>expect(mocks.request).toHaveBeenCalled());
  fireEvent.click(screen.getByRole('button',{name:'Кубики'}));fireEvent.click(screen.getByLabelText('Показывать броски участников'));
  local({...event,id:8,actor:9});expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();
  fireEvent.click(screen.getByLabelText('Показывать броски участников'));local({...event,id:8,actor:9});
  expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();
  fireEvent.click(screen.getByLabelText('Показывать анимацию'));expect(JSON.parse(localStorage.getItem('sl:dice-3d:v1')!).enabled).toBe(false);
  cleanup();render(<DiceEffects/>);fireEvent.click(screen.getByRole('button',{name:'Кубики'}));expect(screen.getByLabelText('Показывать анимацию')).not.toBeChecked();
});
it('honours reduced motion and ignores another campaign',async()=>{
  mocks.app.reduced=true;render(<DiceEffects/>);local();expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();
  fireEvent.click(screen.getByRole('button',{name:'Кубики'}));expect(screen.getByRole('button',{name:'Предпросмотр набора'})).toBeDisabled();
  cleanup();mocks.app.reduced=false;render(<DiceEffects/>);local(event,'other');expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();
});
it('stops an active scene when the OS reduced-motion preference changes',async()=>{
  let listener=()=>{};
  const media={matches:false,addEventListener:(_name:string,fn:()=>void)=>{listener=fn;},removeEventListener:vi.fn()};
  vi.mocked(window.matchMedia).mockReturnValue(media as any);
  render(<DiceEffects/>);await act(async()=>local());expect(screen.getByTestId('dice-stage')).toBeInTheDocument();
  media.matches=true;act(()=>listener());expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();
  fireEvent.click(screen.getByRole('button',{name:'Кубики'}));expect(screen.getByRole('button',{name:'Предпросмотр набора'})).toBeDisabled();
  expect(screen.getByLabelText('Показывать анимацию')).toBeChecked();
});
it('clears active private dice and stops delivery after access is revoked',async()=>{
  const {ApiError}=await import('../../api/client');vi.useFakeTimers();render(<DiceEffects/>);await act(async()=>{});
  local();await act(async()=>{});expect(screen.getByTestId('dice-stage')).toBeInTheDocument();
  mocks.request.mockRejectedValue(new ApiError('Forbidden',403));await act(async()=>{await vi.advanceTimersByTimeAsync(2000);});
  expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();local({...event,id:9});expect(screen.queryByTestId('dice-stage')).not.toBeInTheDocument();
});
