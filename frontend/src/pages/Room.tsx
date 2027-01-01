import { useState } from 'react';
import { Link } from 'react-router-dom';
import { ArrowUpRight, BookOpen, Users, Shield, Heart, Radio, Eye, EyeOff } from 'lucide-react';
import { useApp, useData, useAction } from '../app';
import { Card, Header, Badge, Empty, ErrorBox, Loading, Pagination, Button } from '../components/ui';
import type { Json } from '../api/client';
import DiceTray from '../features/room/DiceTray';
import Initiative from '../features/room/Initiative';
import Scene from '../features/room/Scene';
import { RollResult } from '../features/room/RollResult';
import { ConnectionDiagnostics } from '../features/room/SessionTools';

export default function Room() {
  const a=useApp();
  const [page,setPage]=useState(1),[allSessions,setAllSessions]=useState(false),[folderFilter,setFolderFilter]=useState('');
  const view=a.masterMode?'dm':'player';
  const state=useData<Json>(`/room/?campaign=${a.cid}&view=${view}`,!!a.cid);
  const log=useData<Json>(`/room/events/?campaign=${a.cid}&view=${view}&page=${page}${a.sid && !allSessions?`&session=${a.sid}`:''}`,!!a.cid);
  const visibility=useAction('Видимость стола обновлена');
  const sceneVisibility=useAction('Видимость цели обновлена');
  if(state.isPending) return <Loading/>;
  if(state.error) return <ErrorBox error={state.error} retry={()=>state.refetch()}/>;
  const party=state.data?.party || [];
  const npcs=state.data?.npcs||[];
  const folderList:Json[]=state.data?.folders||[];
  const tableNpcs:Json[]=a.masterMode?(state.data?.table_npcs??npcs):npcs;
  const hasSceneNpcs=a.masterMode&&tableNpcs.some(npc=>npc.scene_target);
  const tableFolders:Json[]=hasSceneNpcs?[{id:'scene-npcs',name:'NPC в сцене'},...folderList]:folderList;
  const selectedFolder=tableFolders.find(f=>String(f.id)===folderFilter)
    ||(hasSceneNpcs?tableFolders[0]:folderList.find(f=>f.is_system)||folderList[0]);
  const displayed=selectedFolder?.id==='scene-npcs'?tableNpcs:selectedFolder?
    [...party,...tableNpcs].filter((c:Json)=>String(c.folder||'unfiled')===String(selectedFolder.id)):[];
  const controlled=a.masterMode?[...party,...npcs]:state.data?.own_characters||party.filter((c:Json)=>c.owner===a.user.id);
  const tableVisible=state.data?.table_visible_to_players!==false;
  const setVisibility=(body:Json)=>visibility.mutate({path:`/room/table-visibility/?campaign=${a.cid}`,body});
  const sheetLink=(c:Json)=>{
    const params=new URLSearchParams({character:String(c.id)});
    if (c.scene_target) params.set('target',String(c.scene_target));
    return `${a.masterMode?'/master/sheets':'/sheet'}?${params}`;
  };
  const setCharacterVisibility=(c:Json)=>{
    if (c.scene_target) {
      sceneVisibility.mutate({path:`/scene/targets/${c.scene_target}/?campaign=${a.cid}`,method:'PATCH',
        body:{version:c.scene_version,visible:!c.table_visible}});
    } else {
      setVisibility({scope:'character',character:c.id,visible:!c.table_visible});
    }
  };
  return <><Header eyebrow={a.masterMode?'ПРОСТРАНСТВО МАСТЕРА':'ВАША ГРУППА · ОБЩИЙ СТОЛ'} title={a.masterMode?'Стол мастера':'Игровая комната'} subtitle={`${a.campaign?.name} · ${state.data?.session?.name || 'Сессия ещё не началась'}`} action={<Link className="button secondary" to={a.masterMode?'/dm':'/sheet'}>{a.masterMode?'Управление сессией':'Мой персонаж'} <ArrowUpRight size={16}/></Link>}/>
    <div className="room-banner"><Radio size={18}/><span>Общий стол: броски, хиты и порядок ходов обновляются у участников автоматически.</span><Badge tone={a.connection==='live'?'green':'amber'}>{a.connection==='live'?'На связи':'Переподключение'}</Badge></div>
    <ConnectionDiagnostics/>
    {!state.data?.session && <Card><Empty title="Собираемся за столом" text={a.masterMode?'Создайте и начните сессию в управлении. Листы персонажей можно заполнить уже сейчас.':'Мастер скоро начнёт сессию. Пока можно подготовить персонажа.'} action={<Link className="button" to={a.masterMode?'/dm':'/sheet'}>{a.masterMode?'Открыть управление':'Заполнить лист'}</Link>}/></Card>}
    <div className="section-title spacer room-table-heading"><h2><Users size={19}/> За столом</h2><div className="room-table-tools">{!!tableFolders.length&&<select aria-label="Папка за столом" value={String(selectedFolder?.id||'')} onChange={e=>setFolderFilter(e.target.value)}>{tableFolders.map(f=><option key={f.id} value={f.id}>{f.name}</option>)}</select>}{a.masterMode&&<>{selectedFolder?.id!=='scene-npcs'&&<Button variant="secondary" disabled={visibility.isPending||!selectedFolder} onClick={()=>setVisibility({scope:'folder',folder:selectedFolder.id,visible:!selectedFolder.visible_to_players})}>{selectedFolder?.visible_to_players?<><EyeOff size={15}/> Скрыть папку от игроков</>:<><Eye size={15}/> Показать папку игрокам</>}</Button>}<Button variant="ghost" disabled={visibility.isPending} onClick={()=>setVisibility({scope:'table',visible:!tableVisible})}>{tableVisible?'Скрыть весь стол':'Показать весь стол'}</Button></>}<Badge>{a.masterMode&&!tableVisible?'Весь стол скрыт':`${displayed.length} персонажей`}</Badge></div></div>
    {sceneVisibility.error&&<ErrorBox error={sceneVisibility.error}/>}
    {(!a.masterMode&&!tableVisible)?<Card><Empty title="Мастер скрыл отображение за столом" text="Броски и инициатива остаются доступны в комнате."/></Card>:<><div className="party-grid">{displayed.map((c:Json)=><Card key={c.scene_target?`scene-${c.scene_target}`:c.id} className="party-card"><div className="section-title">{c.avatar_url?<img className="avatar" src={c.avatar_url} alt=""/>:<div className="avatar">{c.name[0]}</div>}<Badge>{c.level} ур.</Badge></div><div className="party-identity"><h3 title={c.name}>{c.name}</h3>{!!c.conditions.length&&<div className="party-condition-list" aria-label="Состояния">{c.conditions.map((v:string)=><abbr key={v} className="party-condition-pill" title={v} aria-label={v} tabIndex={0}>{v.slice(0,3)}</abbr>)}</div>}</div><small>{c.character_class || 'Класс не указан'} · {c.owner_name}</small><div className="inline-tags"><Badge>{c.kind==='npc'?'NPC / противник':'Игрок'}</Badge>{a.masterMode&&!c.table_visible&&<Badge>Скрыт от игроков</Badge>}</div><div className="party-vitals"><span><Heart size={15}/>{c.hp_current===undefined?'ХП скрыты':<>{c.hp_current}/{c.hp_max}{c.hp_temp?` +${c.hp_temp}`:''}</>}</span><span><Shield size={15}/>{c.armor_class}</span></div>{c.hp_current!==undefined&&<div className="hp-bar"><i style={{width:`${Math.min(100,c.hp_current/Math.max(1,c.hp_max)*100)}%`}}/></div>}<div className="room-card-stats"><span>Инициатива <b>{c.initiative>=0?'+':''}{c.initiative}</b></span><span>Скорость <b>{c.speed} фт.</b></span>{Object.entries(c.abilities||{}).map(([key,value])=><span key={key}>{({str:'СИЛ',dex:'ЛОВ',con:'ТЕЛ',int:'ИНТ',wis:'МДР',cha:'ХАР'} as Record<string,string>)[key]} <b>{String(value)}</b></span>)}</div><div className="room-card-actions">{(a.masterMode || c.owner===a.user.id) && <Link className="text-link" to={sheetLink(c)}><BookOpen size={14}/> Открыть лист</Link>}{a.masterMode&&<button className="text-link" disabled={visibility.isPending||sceneVisibility.isPending} aria-label={`${c.table_visible?'Скрыть':'Показать'} ${c.name} игрокам`} onClick={()=>setCharacterVisibility(c)}>{c.table_visible?<EyeOff size={14}/>:<Eye size={14}/>} {c.table_visible?'Скрыть':'Показать'}</button>}</div></Card>)}</div>{!displayed.length&&<Empty title={a.masterMode?'В выбранной папке нет персонажей':folderList.length?'В папке пока нет видимых персонажей':'Мастер пока не открыл папки'} action={a.masterMode?<Link className="button" to="/master/sheets">Открыть листы</Link>:undefined}/>}</>}
    <Scene characters={[...party,...npcs]}/>
    <div className="room-columns"><div className="room-main"><Card><Initiative tracker={state.data!.initiative} party={party} npcs={npcs} folders={folderList} master={a.masterMode}/></Card><Card><div className="section-title"><div><div className="eyebrow">СОХРАНЯЕТСЯ МЕЖДУ СЕССИЯМИ</div><h2>Журнал комнаты</h2></div><Button variant="ghost" onClick={()=>{setAllSessions(!allSessions);setPage(1);}}>{allSessions?'Текущая сессия':'Все сессии'}</Button></div>{log.error?<ErrorBox error={log.error} retry={()=>log.refetch()}/>:log.isPending?<Loading/>:<><div className="room-journal" aria-live="polite" aria-relevant="additions">{log.data?.results?.map((e:Json)=><RollResult allowApply={a.masterMode||e.actor===a.user.id} key={e.id} event={e}/>)}</div>{!log.data?.count && <p className="muted">Первый бросок откроет историю этой сессии.</p>}<Pagination page={page} setPage={setPage} count={log.data?.count || 0}/></>}</Card></div><Card className="dice-column"><DiceTray characters={controlled} folders={folderList}/></Card></div>
  </>;
}
