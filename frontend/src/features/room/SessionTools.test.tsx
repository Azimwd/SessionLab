import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { FavoriteActions, HealthHistory, TimedConditions } from './SessionTools';
import EncounterPresets from './EncounterPresets';

const mocks=vi.hoisted(()=>({mutate:vi.fn(),refresh:vi.fn(),data:{} as any}));
vi.mock('../../app',()=>({
  useApp:()=>({cid:1,sid:3,masterMode:true,refresh:mocks.refresh}),
  useData:()=>({data:mocks.data,isPending:false,isFetching:false,refetch:vi.fn()}),
  useAction:()=>({mutate:mocks.mutate,isPending:false,error:null}),
}));
afterEach(cleanup);
beforeEach(()=>{mocks.mutate.mockReset();mocks.data={favorites:[{action_id:10,shortcut:1}],health_changes:[],presets:[]};});
const sword={id:10,name:'Клинок',kind:'attack',level:0};

it('uses favorite hotkeys once and ignores text entry and repeated keydown',()=>{
  const cast=vi.fn();
  render(<><FavoriteActions character={7} sheet={{slots:{}}} items={[sword]} disabled={false} onUse={cast}/><input aria-label="Заметка"/></>);
  fireEvent.keyDown(document.body,{key:'1',code:'Digit1',altKey:true});
  expect(cast).toHaveBeenCalledWith(sword,0);
  fireEvent.keyDown(document.body,{key:'1',code:'Digit1',altKey:true,repeat:true});
  fireEvent.keyDown(screen.getByLabelText('Заметка'),{key:'1',code:'Digit1',altKey:true});
  expect(cast).toHaveBeenCalledTimes(1);
});

it('selects the first available higher spell slot without leaving the cast button stuck',()=>{
  const cast=vi.fn(),spell={...sword,kind:'spell',level:1,upcast_allowed:true};
  render(<MemoryRouter><FavoriteActions character={7} sheet={{slots:{'1':{max:1,used:1},'3':{max:1,used:0}}}} items={[spell]} disabled={false} onUse={cast}/></MemoryRouter>);
  fireEvent.click(screen.getByRole('button',{name:'Клинок Alt+1'}));
  expect(screen.getByRole('combobox',{name:'Уровень ячейки'})).toHaveValue('3');
  fireEvent.click(screen.getByRole('button',{name:'Применить'}));
  expect(cast).toHaveBeenCalledWith(spell,3);
});

it('requires confirmation before undo and sends only the history identity',()=>{
  mocks.data.health_changes=[{id:12,character:7,name:'Герой',action:'damage',actor:'Игрок',created_at:'2027-01-01T10:00:00Z',can_undo:true,before:{hp_current:999}}];
  render(<HealthHistory character={7}/>);
  fireEvent.click(screen.getByText('Отмена урона и лечения'));
  expect(screen.queryByText('999')).not.toBeInTheDocument();
  fireEvent.click(screen.getByRole('button',{name:'Отменить'}));
  expect(mocks.mutate).not.toHaveBeenCalled();
  fireEvent.click(screen.getByRole('button',{name:'Подтвердить'}));
  expect(mocks.mutate.mock.calls[0][0]).toMatchObject({path:'/session-tools/?campaign=1',body:{command:'undo',change:12}});
});

it('keeps expired conditions until removal and confirms concentration explicitly',()=>{
  render(<TimedConditions character={7} sheet={{version:4,conditions:['Концентрация'],condition_durations:{'Концентрация':0},concentration_pending:true}} disabled={false}/>);
  expect(screen.getByText('Срок истёк')).toBeInTheDocument();
  expect(mocks.mutate).not.toHaveBeenCalled();
  fireEvent.click(screen.getByRole('button',{name:'Потеряна'}));
  expect(mocks.mutate.mock.calls[0][0].body).toEqual({command:'condition',operation:'concentration_failed',character:7,version:4});
});

it('edits a saved encounter through fields and sends the selected NPC count',()=>{
  render(<MemoryRouter><EncounterPresets characters={[{id:8,name:'Страж',kind:'npc'}]} types={{fire:'Огонь'}}/></MemoryRouter>);
  fireEvent.click(screen.getByText('Сохранённые составы встреч'));
  fireEvent.click(screen.getByRole('button',{name:'Создать состав'}));
  fireEvent.change(screen.getByLabelText('Название встречи'),{target:{value:'Дозор'}});
  fireEvent.change(screen.getByLabelText('Количество'),{target:{value:'3'}});
  fireEvent.click(screen.getByRole('button',{name:'Сохранить состав'}));
  expect(mocks.mutate.mock.calls[0][0].body).toMatchObject({command:'preset_save',name:'Дозор',roster:[{source:8,count:3,visible:true}]});
});
