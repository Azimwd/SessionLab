import { useState } from 'react';
import { Bookmark, Plus } from 'lucide-react';
import { useAction, useApp, useData } from '../../app';
import { Button, Confirm, ErrorBox, Field, Modal } from '../../components/ui';
import type { Json } from '../../api/client';
import { DefenseFields } from './Scene';
import { conditions } from '../sheets/constants';

export default function EncounterPresets({characters,types}:{characters:Json[];types:Json}) {
  const a=useApp(),query=useData<Json>(`/session-tools/?campaign=${a.cid}`,!!a.cid&&a.masterMode),action=useAction('Состав встречи обновлён');
  const [draft,setDraft]=useState<Json|null>(null),[confirm,setConfirm]=useState<{row:Json;command:string}|null>(null);
  const sources=characters.filter(c=>c.kind==='npc'&&!c.scene_copy);
  const send=(body:Json,done?:()=>void)=>action.mutate({path:`/session-tools/?campaign=${a.cid}`,body},{onSuccess:()=>{query.refetch();done?.();}});
  const update=(index:number,value:Json)=>setDraft({...draft!,roster:draft!.roster.map((r:Json,i:number)=>i===index?{...r,...value}:r)});
  const add=()=>setDraft({...draft!,roster:[...draft!.roster,{source:sources[0]?.id,count:1,visible:true,targetable:true,defenses:{},conditions:[]}]});
  if(!a.masterMode)return null;
  return <details className="session-tool-section"><summary><Bookmark size={16}/> Сохранённые составы встреч</summary>
    <p className="muted">Сохраните NPC, количества, состояния и настройки целей. При загрузке они добавятся в текущую сцену с отдельными листами.</p>
    <div className="actions"><Button variant="secondary" disabled={!sources.length} onClick={()=>setDraft({name:'',roster:[{source:sources[0]?.id,count:1,visible:true,targetable:true,defenses:{},conditions:[]}]})}><Plus size={16}/> Создать состав</Button><Button variant="ghost" disabled={!a.sid} onClick={()=>setDraft({name:'',from_scene:true,roster:[]})}>Сохранить текущую сцену</Button></div>
    {query.error&&<ErrorBox error={query.error} retry={()=>query.refetch()}/>}
    <ul className="encounter-presets">{query.data?.presets?.map((row:Json)=><li key={row.id}><div><strong>{row.name}</strong><small>{row.roster.reduce((n:number,r:Json)=>n+r.count,0)} NPC · {row.roster.map((r:Json)=>`${r.name} × ${r.count}`).join(', ')}</small></div><div className="actions"><Button variant="secondary" disabled={!a.sid||action.isPending} onClick={()=>setConfirm({row,command:'preset_apply'})}>Добавить в сцену</Button><Button variant="ghost" onClick={()=>setDraft(structuredClone({...row,preset:row.id}))}>Изменить</Button><Button variant="ghost" disabled={action.isPending} onClick={()=>setConfirm({row,command:'preset_archive'})}>В архив</Button></div></li>)}</ul>
    {!query.isPending&&!query.data?.presets?.length&&<p className="muted">Сохранённых составов пока нет.</p>}
    {action.error&&<ErrorBox error={action.error}/>}
    {draft&&<Modal title={draft.preset?'Изменить состав':'Сохранить состав встречи'} onClose={()=>setDraft(null)}><form onSubmit={e=>{e.preventDefault();send({...draft,command:'preset_save'},()=>setDraft(null));}}>
      <Field label="Название встречи"><input required autoFocus maxLength={80} value={draft.name} onChange={e=>setDraft({...draft,name:e.target.value})}/></Field>
      {draft.from_scene?<p>Сохранятся NPC текущей сцены, количества и настройки видимости и защиты. Текущее здоровье в состав не входит.</p>:<>{draft.roster.map((row:Json,index:number)=><fieldset className="encounter-row" key={index}><legend>Группа {index+1}</legend><div className="form-grid"><Field label="NPC"><select required value={row.source||''} onChange={e=>update(index,{source:Number(e.target.value),name:undefined})}>{sources.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></Field><Field label="Количество"><input required type="number" min={1} max={20} value={row.count} onChange={e=>update(index,{count:Number(e.target.value)})}/></Field></div>
        <label className="check-line"><input type="checkbox" checked={row.visible} onChange={e=>update(index,{visible:e.target.checked})}/> Видны игрокам</label><label className="check-line"><input type="checkbox" checked={row.targetable} onChange={e=>update(index,{targetable:e.target.checked})}/> Доступны как цели</label>
        <DefenseFields types={types} value={row.defenses} onChange={v=>update(index,{defenses:v})}/><details><summary>Состояния</summary><div className="condition-picker">{conditions.map(c=><label key={c}><input type="checkbox" checked={(row.conditions||[]).includes(c)} onChange={e=>update(index,{conditions:e.target.checked?[...(row.conditions||[]),c]:(row.conditions||[]).filter((v:string)=>v!==c),condition_durations:Object.fromEntries(Object.entries(row.condition_durations||{}).filter(([key])=>key!==c))})}/>{c}</label>)}</div></details>
        <div className="form-grid">{(row.conditions||[]).map((c:string)=><Field key={c} label={`Срок (раундов): ${c}`} hint="Пусто — без срока"><input type="number" min={0} max={1000} value={row.condition_durations?.[c]??''} onChange={e=>update(index,{condition_durations:e.target.value===''?Object.fromEntries(Object.entries(row.condition_durations||{}).filter(([key])=>key!==c)):{...(row.condition_durations||{}),[c]:Number(e.target.value)}})}/></Field>)}</div>
        <Button type="button" variant="ghost" onClick={()=>setDraft({...draft,roster:draft.roster.filter((_:Json,i:number)=>i!==index)})}>Убрать группу из состава</Button></fieldset>)}<Button type="button" variant="secondary" disabled={draft.roster.length>=20||!sources.length} onClick={add}><Plus size={16}/> Добавить группу</Button></>}
      {action.error&&<ErrorBox error={action.error}/>}<div className="actions"><Button disabled={action.isPending||(!draft.from_scene&&!draft.roster.length)}>Сохранить состав</Button><Button type="button" variant="ghost" onClick={()=>setDraft(null)}>Отмена</Button></div>
    </form></Modal>}
    {confirm&&<Confirm title={confirm.command==='preset_apply'?`Добавить «${confirm.row.name}» в сцену?`:`Убрать «${confirm.row.name}» в архив?`} text={confirm.command==='preset_apply'?'К существующим участникам добавятся NPC из сохранённого состава.':'Участники текущей сцены сохранятся.'} busy={action.isPending} onClose={()=>setConfirm(null)} onConfirm={()=>send({command:confirm.command,preset:confirm.row.id,version:confirm.row.version},()=>setConfirm(null))}/>}
  </details>;
}
