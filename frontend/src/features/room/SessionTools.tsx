import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { Activity, Clock3, RotateCcw, Star, Timer, Plus, Check } from 'lucide-react';
import { useApp, useAction, useData } from '../../app';
import { Button, Confirm, ErrorBox, Field, Modal } from '../../components/ui';
import type { Json } from '../../api/client';
import { conditions } from '../sheets/constants';
import './session-tools.css';

function useTools(character?:number) {
  const a=useApp();
  const query=useData<Json>(`/session-tools/?campaign=${a.cid}${character?`&character=${character}`:''}`,!!a.cid);
  const action=useAction('Изменения сохранены');
  const send=(body:Json,done?:()=>void)=>action.mutate({path:`/session-tools/?campaign=${a.cid}`,body}, {onSuccess:()=>{query.refetch();done?.();}});
  return {a,query,action,send};
}

export function ConnectionDiagnostics() {
  const {a,query}=useTools();
  const d=query.data?.diagnostics;
  return <details className="session-tool-section connection-details"><summary><Activity size={16}/> Подключение и синхронизация</summary>
    {query.isPending&&<p role="status">Проверяем подключение…</p>}
    {query.error&&<ErrorBox error={query.error} retry={()=>query.refetch()}/>}
    {d&&<><dl className="session-facts"><div><dt>Кампания</dt><dd>{d.campaign.name}</dd></div><div><dt>Сессия</dt><dd>{d.session?.name||'Нет активной сессии'}</dd></div><div><dt>Обновлено</dt><dd>{new Date(d.server_time).toLocaleTimeString('ru-RU')}</dd></div><div><dt>Мод DMHub</dt><dd>Поддерживается протокол {d.protocol}. Проверка установленной версии доступна в настройках мода.</dd></div></dl>
      {!d.session&&<p className="muted">{a.masterMode?'Начните сессию в управлении кампанией.':'Мастер должен начать сессию.'}</p>}
    </>}
    <div className="actions"><Button variant="secondary" disabled={query.isFetching} onClick={()=>{a.refresh();query.refetch();}}>Проверить связь</Button><Link className="button ghost" to="/profile">Настроить DMHub</Link></div>
  </details>;
}

export function HealthHistory({character}:{character?:number}) {
  const {query,action,send}=useTools();
  const [undo,setUndo]=useState<Json|null>(null);
  const rows:Json[]=(query.data?.health_changes||[]).filter((r:Json)=>!character||r.character===character);
  return <details className="session-tool-section"><summary><RotateCcw size={16}/> Отмена урона и лечения</summary>
    <p className="muted">Отмена восстановит здоровье до действия, если после него лист не менялся. Бросок и потраченные ячейки сохраняются.</p>
    {query.isPending&&<p role="status">Загрузка истории…</p>}{query.error&&<ErrorBox error={query.error} retry={()=>query.refetch()}/>}
    <ol className="session-history-list">{rows.map(r=><li key={r.id}><div><strong>{r.name}</strong><small>{({damage:'Урон',heal:'Лечение',temporary:'Временные хиты'} as Record<string,string>)[r.action]||r.action} · {r.actor} · {new Date(r.created_at).toLocaleTimeString('ru-RU',{hour:'2-digit',minute:'2-digit'})}</small></div>{r.undone?<span className="muted">Отменено</span>:r.can_undo?<Button variant="secondary" disabled={action.isPending} onClick={()=>setUndo(r)}>Отменить</Button>:<span className="muted">Лист изменён</span>}</li>)}</ol>
    {!query.isPending&&!query.error&&!rows.length&&<p className="muted">Здесь появятся изменения здоровья, которые можно отменить.</p>}
    {action.error&&<ErrorBox error={action.error}/>}
    {undo&&<Confirm title={`Отменить изменение: ${undo.name}?`} text="Восстановится предыдущее здоровье. В истории останется запись об отмене." busy={action.isPending} onClose={()=>setUndo(null)} onConfirm={()=>send({command:'undo',change:undo.id},()=>setUndo(null))}/>}
  </details>;
}

export function TimedConditions({character,sheet,disabled}:{character:number;sheet:Json;disabled:boolean}) {
  const {action,send}=useTools();
  const [name,setName]=useState(conditions[0]),[rounds,setRounds]=useState('');
  const change=(operation:string,other:Json={})=>send({command:'condition',operation,character,version:sheet.version,...other});
  const blocked=disabled||action.isPending;
  return <details className="session-tool-section" open={sheet.concentration_pending||undefined}><summary><Timer size={16}/> Состояния и длительность {sheet.conditions.length>0&&`· ${sheet.conditions.length}`}</summary>
    {sheet.concentration_pending&&<div className="concentration-reminder" role="status"><strong>Проверьте концентрацию после урона</strong><p>Совершите спасбросок по правилам вашей игры, затем укажите исход.</p><div className="actions"><Button variant="secondary" disabled={blocked} onClick={()=>change('concentration_passed')}><Check size={15}/> Сохранена</Button><Button variant="ghost" disabled={blocked} onClick={()=>change('concentration_failed')}>Потеряна</Button></div></div>}
    <p className="muted">Счётчик уменьшается при новом раунде инициативы. На нуле появится напоминание; состояние снимается вручную.</p>
    <ul className="condition-timers">{sheet.conditions.map((c:string)=><li key={c}><span><Timer size={15}/>{c}</span><label><span className="sr-only">Осталось раундов: {c}</span><input type="number" min={0} max={1000} placeholder="Без срока" defaultValue={sheet.condition_durations?.[c]??''} key={`${c}:${sheet.condition_durations?.[c]}`} disabled={blocked} onBlur={e=>{const value=e.target.value===''?null:Number(e.target.value);if(value!==(sheet.condition_durations?.[c]??null))change('set',{condition:c,rounds:value});}}/></label>{sheet.condition_durations?.[c]===0&&<strong className="timer-expired">Срок истёк</strong>}<Button variant="ghost" disabled={blocked} onClick={()=>change('remove',{condition:c})}>Снять</Button></li>)}</ul>
    <form className="session-inline-form" onSubmit={e=>{e.preventDefault();change('set',{condition:name,rounds:rounds===''?null:Number(rounds)});}}><Field label="Состояние"><select value={name} onChange={e=>setName(e.target.value)}>{conditions.map(c=><option key={c}>{c}</option>)}</select></Field><Field label="Раундов" hint="Пусто — без срока"><input type="number" min={1} max={1000} value={rounds} onChange={e=>setRounds(e.target.value)}/></Field><Button disabled={blocked}><Plus size={16}/> Добавить состояние</Button></form>
    {action.error&&<ErrorBox error={action.error}/>}
  </details>;
}

export function FavoriteActions({character,items,sheet,disabled,onUse}:{character:number;items:Json[];sheet:Json;disabled:boolean;onUse:(item:Json,level:number)=>void}) {
  const {query,action,send}=useTools(character);
  const [editing,setEditing]=useState(false),[choose,setChoose]=useState<Json|null>(null),[level,setLevel]=useState(1);
  const favorites:Json[]=query.data?.favorites||[];
  const entries=favorites.map(f=>({pref:f,item:items.find(item=>item.id===f.action_id)})).filter(e=>e.item);
  const fire=(item:Json)=>{
    if(disabled)return;
    if(item.kind==='spell'&&item.level>0){setChoose(item);const available=Object.entries(sheet.slots).find(([n,v])=>Number(n)>=item.level&&(item.upcast_allowed||Number(n)===item.level)&&(v as Json).max>(v as Json).used);setLevel(available?Number(available[0]):item.level);}else onUse(item,0);
  };
  useEffect(()=>{
    const key=(e:KeyboardEvent)=>{
      const target=e.target instanceof Element?e.target:null;
      if(disabled||editing||choose||e.repeat||!e.altKey||e.ctrlKey||e.metaKey||e.shiftKey||target?.closest('input,textarea,select,[contenteditable="true"],[role="dialog"]')||document.querySelector('[role="dialog"]'))return;
      const slot=Number(e.code.replace('Digit',''));
      const found=entries.find(({pref})=>pref.shortcut===slot);
      if(found){e.preventDefault();fire(found.item!);}
    };
    window.addEventListener('keydown',key);return()=>window.removeEventListener('keydown',key);
  },[entries,disabled,editing,choose,onUse]);
  const pin=(item:Json,favorite:boolean,shortcut:number|null)=>send({command:'favorite',character,action:item.id,favorite,shortcut});
  const slots=choose?Object.entries(sheet.slots).filter(([k,v])=>Number(k)>=choose.level&&(choose.upcast_allowed||Number(k)===choose.level)&&(v as Json).max>(v as Json).used):[];
  return <section className="session-favorites" aria-label="Избранные действия"><div className="section-title"><h3><Star size={16}/> Избранные действия</h3><Button variant="ghost" onClick={()=>setEditing(!editing)}>{editing?'Готово':'Настроить'}</Button></div>
    <div className="favorite-actions">{entries.map(({item,pref})=><Button variant="secondary" key={item!.id} disabled={disabled} onClick={()=>fire(item!)}>{item!.name}{pref.shortcut&&<kbd>Alt+{pref.shortcut}</kbd>}</Button>)}</div>
    {!entries.length&&<p className="muted">Закрепите частые атаки и заклинания — они будут рядом с ХП и в моде.</p>}
    {editing&&<div className="favorite-settings">{!items.length&&<p>Сначала добавьте атаку или заклинание в лист.</p>}{items.map(item=>{const pref=favorites.find(f=>f.action_id===item.id);return <div className="favorite-setting" key={item.id}><label><input type="checkbox" checked={!!pref} disabled={action.isPending} onChange={e=>pin(item,e.target.checked,pref?.shortcut??null)}/>{item.name}</label>{pref&&<Field label={`Клавиша: ${item.name}`}><select value={pref.shortcut??''} disabled={action.isPending} onChange={e=>pin(item,true,e.target.value?Number(e.target.value):null)}><option value="">Без клавиши</option>{[1,2,3,4,5,6].map(n=><option key={n} value={n}>Alt+{n} · слот {n}</option>)}</select></Field>}</div>;})}<p className="muted">В DMHub назначьте клавиши командам избранного в настройках управления. Номера слотов общие.</p></div>}
    {query.error&&<ErrorBox error={query.error} retry={()=>query.refetch()}/>}{action.error&&<ErrorBox error={action.error}/>}
    {choose&&<Modal title={`Ячейка: ${choose.name}`} onClose={()=>setChoose(null)}>{slots.length?<><Field label="Уровень ячейки"><select value={level} onChange={e=>setLevel(Number(e.target.value))}>{slots.map(([k,v])=><option key={k} value={k}>{k} уровень · осталось {(v as Json).max-(v as Json).used}</option>)}</select></Field><Button disabled={disabled||!slots.some(([k])=>Number(k)===level)} onClick={()=>{onUse(choose,level);setChoose(null);}}>Применить</Button></>:<p>Нет подходящих свободных ячеек.</p>}</Modal>}
  </section>;
}
