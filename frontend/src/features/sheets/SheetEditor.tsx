import { useEffect, useRef, useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { Link } from 'react-router-dom';
import { Dice5, RotateCcw, ArrowUpRight, EyeOff } from 'lucide-react';
import { useApp, useData } from '../../app';
import { request, type Json } from '../../api/client';
import { Card, Button, Field, Badge, ErrorBox, Loading, Confirm, Modal } from '../../components/ui';
import { abilities, skills, conditions, modifier, signed } from './constants';
import { RollResult } from '../room/RollResult';
import ActionList from './ActionList';
import { AttackEffectsCast } from './AttackEffects';
import { SheetRail, SheetOverview } from './ClassicPanels';
import { FavoriteActions, HealthHistory, TimedConditions } from '../room/SessionTools';

const healthFields=['hp_max','hp_current','hp_temp','death_successes','death_failures'];
const editable=['abilities','skills','saves','proficiency_override','armor_class',...healthFields,'speed','initiative_bonus','spell_ability','slots','conditions','inventory','notes','background'];
export default function SheetEditor({character}:{character:Json}) {
  const a=useApp();const suffix=`?campaign=${a.cid}`;
  const qc=useQueryClient();
  const query=useData<Json>(`/characters/${character.id}/sheet/${suffix}`);
  const actions=useData<Json[]>(`/characters/${character.id}/abilities/${suffix}`);
  const draftKey=`sl:sheet-draft:${a.user.id}:${a.cid}:${character.id}`;
  const [cached] = useState<Json|null>(()=>{try{return JSON.parse(sessionStorage.getItem(draftKey)||'null');}catch{return null;}});
  const [draft,setDraft]=useState<Json|null>(cached),[dirty,setDirty]=useState(!!cached),[tab,setTab]=useState('overview');
  const draftRef=useRef<Json|null>(cached);
  useEffect(()=>{if(dirty && draft)sessionStorage.setItem(draftKey,JSON.stringify(draft));else sessionStorage.removeItem(draftKey);},[draftKey,dirty,draft]);
  const [mode,setMode]=useState('normal'),[visibility,setVisibility]=useState('public'),[amount,setAmount]=useState(1);
  const [effectCast,setEffectCast]=useState<{item:Json;level:number;trigger?:boolean;attackMode?:string}|null>(null);
  const [result,setResult]=useState<Json|null>(null),[confirm,setConfirm]=useState('');
  useEffect(()=>{if(query.data && !dirty){const next=structuredClone(query.data);draftRef.current=next;setDraft(next);}},[query.data,dirty]);
  useEffect(()=>{
    if(!query.data?.hp_hidden||!draftRef.current)return;
    const next:Json={...draftRef.current,hp_hidden:true,can_manage_hp_privacy:false};
    for(const key of healthFields)delete next[key];
    draftRef.current=next;setDraft(next);
  },[query.data]);
  useEffect(()=>{if(!dirty)return;const fn=(e:BeforeUnloadEvent)=>{e.preventDefault();e.returnValue='';};window.addEventListener('beforeunload',fn);return()=>window.removeEventListener('beforeunload',fn);},[dirty]);
  const save=useMutation({mutationFn:(snapshot:Json)=>request(`/characters/${character.id}/sheet/${suffix}`,'PATCH',{version:snapshot.version,...Object.fromEntries(editable.filter(k=>snapshot[k]!==undefined&&(!healthFields.includes(k)||!query.data?.hp_hidden)).map(k=>[k,snapshot[k]]))}),onSuccess:(r,snapshot)=>{
    qc.setQueryData([`/characters/${character.id}/sheet/${suffix}`],r);
    const current=draftRef.current!;
    const changed=editable.some(key=>JSON.stringify(current[key])!==JSON.stringify(snapshot[key]));
    const next=changed?{...current,version:r.version}:r;
    draftRef.current=next;setDraft(next);setDirty(changed);a.refresh();
  },onError:()=>query.refetch()});
  const privacy=useMutation({mutationFn:({hidden,version}:{hidden:boolean;version:number})=>request(`/characters/${character.id}/sheet/${suffix}`,'PATCH',{version,hp_private:hidden}),onSuccess:(r,snapshot)=>{
    const current=draftRef.current;
    if(current){
      const changed=editable.some(key=>JSON.stringify(current[key])!==JSON.stringify(r[key]));
      const next=changed?{...current,hp_private:r.hp_private,version:current.version===snapshot.version?r.version:current.version}:r;
      draftRef.current=next;setDraft(next);setDirty(changed);
    }
    qc.setQueryData([`/characters/${character.id}/sheet/${suffix}`],r);a.refresh();
  },onError:()=>query.refetch()});
  const stale=!!(dirty&&draft&&query.data&&query.data.version!==draft.version);
  const valid=!!draft&&Object.values(draft.abilities).every(v=>typeof v==='number'&&Number.isInteger(v)&&v>=1&&v<=30)
    &&(query.data?.hp_hidden||(draft.hp_current>=0&&draft.hp_current<=draft.hp_max&&draft.hp_max>=1))
    &&Object.values(draft.slots).every(v=>{const slot=v as Json;return Number.isInteger(slot.max)&&Number.isInteger(slot.used)&&slot.used>=0&&slot.used<=slot.max&&slot.max<=20;});
  useEffect(()=>{
    if(!dirty||!draft||!valid||stale||save.isPending||save.isError||privacy.isPending)return;
    const timer=window.setTimeout(()=>save.mutate(draftRef.current!),650);
    return()=>window.clearTimeout(timer);
  },[draft,dirty,valid,stale,save.isPending,save.isError,privacy.isPending]);
  const roll=useMutation({mutationFn:(body:Json)=>request(`/room/rolls/${suffix}`,'POST',{character:character.id,mode,visibility,...body}),onSuccess:(r)=>{setResult(r);a.refresh();}});
  const cast=useMutation({mutationFn:({item,level,trigger=false,attackMode,effects,effect_target}:{item:Json;level:number;trigger?:boolean;attackMode?:string;effects?:string[];effect_target?:number})=>request(`/abilities/${item.id}/use/${suffix}`,'POST',{slot_level:level,trigger,...(attackMode?{mode:attackMode}:{}),...(effects?{effects}:{}),...(effect_target?{effect_target}:{}),visibility}),onSuccess:(r)=>{setResult(r);a.refresh();actions.refetch();},onError:(e)=>a.notify(e.message)});
  const prepareCast=(args:{item:Json;level:number;trigger?:boolean;attackMode?:string})=>{
    if(args.item.resolution==='attack'&&args.item.attack_effects?.length)setEffectCast(args);else cast.mutate(args);
  };
  const resource=useMutation({mutationFn:(verb:string)=>request(`/characters/${character.id}/resources/${suffix}`,'POST',{action:verb,amount,version:query.data?.version}),onSuccess:()=>{a.refresh();setConfirm('');}});
  const set=(key:string,value:unknown)=>{const next={...draftRef.current!,[key]:value};draftRef.current=next;setDraft(next);setDirty(true);if(save.isError)save.reset();};
  if(query.isPending || !draft) return query.error?<ErrorBox error={query.error} retry={()=>query.refetch()}/>:<Loading/>;
  if(query.error)return <ErrorBox error={query.error} retry={()=>query.refetch()}/>;
  const sh=query.data!, busy=roll.isPending||cast.isPending||resource.isPending||privacy.isPending;
  const blocked=dirty||!a.sid||busy;
  const disabledReason=dirty?'Изменения листа сохраняются, подождите немного.':!a.sid?'В кампании нет активной сессии. Мастер должен начать сессию.':busy?'Дождитесь завершения предыдущего действия.':'';
  const rollCheck=(kind:string,key?:string)=>roll.mutate({kind,key});
  return <><div className="sheet-hero classic-sheet-identity"><div><span className="eyebrow">ЛИСТ ПЕРСОНАЖА</span><h1>{character.name}</h1></div><div className="classic-identity-grid"><div><small>Класс</small><strong>{character.character_class || 'Не указан'}</strong></div><div><small>Вид</small><strong>{character.species || 'Не указан'}</strong></div><div><small>Уровень</small><strong>{character.level}</strong></div><div><small>Мастерство</small><strong>{signed(sh.computed.proficiency)}</strong></div></div></div>
    <div className="sheet-toolbar"><Field label="Режим броска"><select value={mode} onChange={e=>setMode(e.target.value)}><option value="normal">Обычный</option><option value="advantage">Преимущество</option><option value="disadvantage">Помеха</option></select></Field><Field label="Результаты видны"><select value={visibility} onChange={e=>setVisibility(e.target.value)}><option value="public">Всей комнате</option><option value="dm">Только мастеру</option></select></Field><Link className="button secondary" to={a.masterMode?'/master':'/room'}>Общий стол <ArrowUpRight size={16}/></Link></div>
    {actions.data?.some((item:Json)=>item.attack_effects?.some((e:Json)=>e.frequency==='turn'||e.advantage_first))&&<Button variant="ghost" disabled={dirty||busy} title="Во время боя лимиты переключаются вместе с инициативой" onClick={()=>resource.mutate('next_turn')}>Новый ход вне боя · сбросить лимиты эффектов</Button>}
    {effectCast&&<AttackEffectsCast item={effectCast.item} level={character.level} onClose={()=>setEffectCast(null)} onConfirm={(effects,effect_target)=>{cast.mutate({...effectCast,effects,effect_target});setEffectCast(null);}}/>}
    {!a.sid && <p className="save-callout">Лист можно заполнять сейчас. Броски доступны после начала сессии.</p>}
    {dirty && <div className={`save-bar ${stale?'conflict':''}`} role="status"><span>{stale?'Лист изменился в другом окне. Загрузите актуальную версию.':save.isError?'Не удалось сохранить. Правки остались на этом устройстве.':!valid?'Проверьте значения листа: характеристики, хиты и ячейки.':save.isPending?'Сохраняем изменения…':'Сохраним изменения автоматически…'}</span>{save.isError&&!stale&&<Button variant="secondary" onClick={()=>save.mutate(draftRef.current!)}>Повторить</Button>}{stale&&<Button variant="secondary" onClick={()=>setConfirm('discard')}>Загрузить актуальный лист</Button>}</div>}
    {(save.error||privacy.error||roll.error||cast.error||resource.error) && <ErrorBox error={save.error||privacy.error||roll.error||cast.error||resource.error}/>}
    <div className="classic-sheet-layout">
      <div className="classic-sheet-main">
        <Card className="classic-health-panel">
          {sh.hp_hidden?<><h2>Хиты</h2><p className="muted classic-health-hidden"><EyeOff size={16} aria-hidden="true"/> ХП скрыты владельцем персонажа</p></>:<>
            <div className="classic-health-main"><div><h2>Хиты <strong>{sh.hp_current}<small> / {sh.hp_max}</small></strong></h2><p>{sh.hp_temp>0?`${sh.hp_temp} временных хитов`:'Временных хитов нет'}</p></div><div className="classic-health-bar" role="meter" aria-label="Текущие хиты" aria-valuemin={0} aria-valuemax={sh.hp_max} aria-valuenow={sh.hp_current}><span style={{width:`${Math.max(0,Math.min(100,sh.hp_current/Math.max(1,sh.hp_max)*100))}%`}}/></div></div>
            <details className="classic-health-edit"><summary>Изменить значения хитов</summary><div className="classic-health-fields"><Field label="Текущие хиты"><input aria-label="Текущие хиты на обзоре" type="number" min={0} max={draft.hp_max} value={draft.hp_current} onChange={e=>set('hp_current',Number(e.target.value))}/></Field><Field label="Максимум"><input aria-label="Максимальные хиты на обзоре" type="number" min={1} max={10000} value={draft.hp_max} onChange={e=>set('hp_max',Number(e.target.value))}/></Field><Field label="Временные хиты"><input aria-label="Временные хиты на обзоре" type="number" min={0} max={10000} value={draft.hp_temp} onChange={e=>set('hp_temp',Number(e.target.value))}/></Field></div></details>
            <div className="hp-controls"><Field label="Количество"><input aria-label="Изменение хитов" type="number" min={0} max={10000} value={amount} onChange={e=>setAmount(Number(e.target.value))}/></Field><Button variant="danger" disabled={dirty||busy||amount<0||!Number.isInteger(amount)} onClick={()=>resource.mutate('damage')}>Урон</Button><Button variant="secondary" disabled={dirty||busy||amount<0||!Number.isInteger(amount)} onClick={()=>resource.mutate('heal')}>Лечение</Button><Button variant="ghost" disabled={dirty||busy} onClick={()=>resource.mutate('temporary')}>Временные хиты</Button></div>
            <div className="classic-health-foot"><span>Спасброски от смерти · успехи {sh.death_successes}/3 · провалы {sh.death_failures}/3</span><Button variant="ghost" disabled={blocked||sh.hp_current!==0||sh.death_failures>=3||sh.death_successes>=3} onClick={()=>rollCheck('death')}>Бросить</Button></div>
          </>}
          {sh.can_manage_hp_privacy&&<div className="classic-health-privacy"><label className="check-line"><input type="checkbox" checked={privacy.isPending?!!privacy.variables?.hidden:!!sh.hp_private} disabled={save.isPending||busy} onChange={e=>privacy.mutate({hidden:e.target.checked,version:sh.version})}/> Скрыть мои ХП от остальных</label><p className="muted" role="status">{privacy.isPending?'Сохраняем видимость ХП…':sh.hp_private?'Ваши ХП скрыты от мастера и остальных игроков. Вы продолжаете видеть их.':'Текущие, максимальные и временные ХП будут видны только вам — на сайте и в DMHub. Мастер и другие игроки их не увидят.'}</p></div>}
        </Card>
    <FavoriteActions character={character.id} items={actions.data||[]} sheet={sh} disabled={blocked} onUse={(item,level)=>prepareCast({item,level})}/>
    <TimedConditions character={character.id} sheet={sh} disabled={dirty||busy}/>
    <HealthHistory character={character.id}/>
        <div className="sheet-tabs" role="tablist" aria-label="Разделы листа">{[['overview','Обзор'],['combat','Атаки'],['spells','Заклинания'],['stats','Характеристики'],['resources','Ресурсы'],['notes','Инвентарь и заметки']].map(([key,label])=><button role="tab" aria-selected={tab===key} key={key} onClick={()=>setTab(key)}>{label}</button>)}</div>
        {tab==='overview' && <SheetOverview sheet={sh} draft={draft} actions={actions.data||[]} characterId={character.id} disabled={blocked} busy={busy} restoreDisabled={dirty||busy} onUse={(item,level)=>prepareCast({item,level})} onTab={setTab} onRoll={rollCheck} onChange={set} onRestore={()=>setConfirm('restore_slots')}/>}
    {tab==='combat' && <Card><ActionList kind="attack" items={actions.data||[]} sheet={sh} characterId={character.id} busy={busy} disabled={blocked} disabledReason={disabledReason} mode={mode} onUse={(item,level,trigger,attackMode)=>prepareCast({item,level,trigger,attackMode})} loading={actions.isPending} error={actions.error}/></Card>}
    {tab==='stats' && <><div className="ability-grid">{Object.entries(abilities).map(([k,n])=><Card key={k} className="ability-card"><label><span>{n}</span><input aria-label={n} type="number" min={1} max={30} value={draft.abilities[k]} onChange={e=>set('abilities',{...draft.abilities,[k]:Number(e.target.value)})}/></label><strong>{signed(modifier(draft.abilities[k]))}</strong><Button variant="secondary" disabled={blocked} onClick={()=>rollCheck('ability',k)}><Dice5 size={14}/> Проверка</Button><label className="check-line"><input type="checkbox" checked={draft.saves.includes(k)} onChange={e=>set('saves',e.target.checked?[...draft.saves,k]:draft.saves.filter((v:string)=>v!==k))}/>Спасбросок: владение</label></Card>)}</div><Card><div className="section-title"><h2>Навыки</h2><Badge>Модификаторы рассчитываются автоматически</Badge></div><div className="skill-grid">{Object.entries(skills).map(([key,[name,ability]])=><div className="skill-row" key={key}><div><strong>{name}</strong><small>{abilities[ability]}</small></div><select aria-label={`Владение: ${name}`} value={draft.skills[key]||0} onChange={e=>set('skills',{...draft.skills,[key]:Number(e.target.value)})}><option value={0}>Нет владения</option><option value={1}>Владение</option><option value={2}>Экспертиза</option></select><button className="skill-roll" aria-label={`Бросить ${name}`} disabled={blocked} onClick={()=>rollCheck('skill',key)}><b>{signed(sh.computed.skills[key])}</b><Dice5 size={16}/></button></div>)}</div></Card></>}
    {tab==='spells' && <><Card><Field label="Основная характеристика магии"><select value={draft.spell_ability} onChange={e=>set('spell_ability',e.target.value)}>{Object.entries(abilities).map(([key,name])=><option key={key} value={key}>{name}</option>)}</select></Field><div className="section-title"><div><h2>Ячейки заклинаний</h2><p>При применении заклинания ячейка списывается автоматически.</p></div><Button variant="secondary" disabled={dirty||busy} onClick={()=>setConfirm('restore_slots')}><RotateCcw size={15}/> Восстановить</Button></div><div className="slots-grid">{Object.entries(draft.slots).map(([level,value])=>{const slot=value as Json;return <div className="slot-card" key={level}><Badge>{level} уровень</Badge><strong>{slot.max-slot.used}<small> осталось</small></strong><Field label={`Всего ячеек ${level} ур.`}><input type="number" min={0} max={20} value={slot.max} onChange={e=>set('slots',{...draft.slots,[level]:{...slot,max:Number(e.target.value)}})}/></Field><Field label={`Потрачено ${level} ур.`}><input type="number" min={0} max={slot.max} value={slot.used} onChange={e=>set('slots',{...draft.slots,[level]:{...slot,used:Number(e.target.value)}})}/></Field></div>;})}</div></Card><Card><div className="spell-summary"><Badge>Атака {signed(sh.computed.spell_attack)}</Badge><Badge>Сложность спасброска {sh.computed.spell_dc}</Badge><span>{abilities[sh.spell_ability]}</span></div><ActionList kind="spell" items={actions.data||[]} sheet={sh} characterId={character.id} busy={busy} disabled={blocked} disabledReason={disabledReason} mode={mode} onUse={(item,level,trigger,attackMode)=>prepareCast({item,level,trigger,attackMode})} loading={actions.isPending} error={actions.error}/></Card></>}
    {tab==='resources' && <><Card><h2>Боевые параметры</h2><div className="form-grid">{[['hp_max','Максимальные хиты',1,10000],['hp_current','Текущие хиты',0,10000],['hp_temp','Временные хиты',0,10000],['armor_class','Класс доспеха',0,50],['speed','Скорость (футы)',0,1000],['initiative_bonus','Доп. бонус инициативы',-30,30],['death_successes','Успешные спасброски от смерти',0,3],['death_failures','Проваленные спасброски от смерти',0,3]].filter(([key])=>!sh.hp_hidden||!healthFields.includes(String(key))).map(([key,label,min,max])=><Field key={key} label={String(label)}><input type="number" min={Number(min)} max={Number(max)} value={draft[String(key)]} onChange={e=>set(String(key),Number(e.target.value))}/></Field>)}<Field label="Бонус мастерства" hint="Пустое поле — автоматически по уровню"><input type="number" min={0} max={15} value={draft.proficiency_override??''} placeholder={String(sh.computed.proficiency)} onChange={e=>set('proficiency_override',e.target.value===''?null:Number(e.target.value))}/></Field><Field label="Заклинательная характеристика"><select value={draft.spell_ability} onChange={e=>set('spell_ability',e.target.value)}>{Object.entries(abilities).map(([k,n])=><option key={k} value={k}>{n}</option>)}</select></Field></div><h3>Состояния</h3><div className="condition-picker">{conditions.map(c=><label key={c} className={draft.conditions.includes(c)?'selected':''}><input type="checkbox" checked={draft.conditions.includes(c)} onChange={e=>set('conditions',e.target.checked?[...draft.conditions,c]:draft.conditions.filter((v:string)=>v!==c))}/>{c}</label>)}</div></Card></>}
    {tab==='notes' && <Card><p className="save-callout">Эти записи видны только владельцу персонажа и мастеру.</p>{[['inventory','Инвентарь и снаряжение'],['background','Предыстория и особенности'],['notes','Личные заметки']].map(([key,label])=><Field key={key} label={label}><textarea rows={6} maxLength={20000} value={draft[key]} onChange={e=>set(key,e.target.value)} placeholder="Можно писать свободным текстом…"/></Field>)}</Card>}
      </div>
      <SheetRail sheet={sh} draft={draft} blocked={blocked} onRoll={(kind,key)=>rollCheck(kind,key)} onEdit={()=>setTab('stats')} onChange={set}/>
    </div>
    {result && <Modal title="Результат действия" onClose={()=>setResult(null)}><RollResult allowApply large event={result}/><Button variant="secondary" onClick={()=>setResult(null)}>Продолжить</Button></Modal>}
    {confirm && <Confirm title={confirm==='discard'?'Отменить несохранённые правки?':'Восстановить все ячейки?'} text={confirm==='discard'?'Загрузится последняя сохранённая версия листа.':'Используйте после отдыха или по решению мастера. В журнале появится запись.'} busy={resource.isPending} onClose={()=>setConfirm('')} onConfirm={()=>{if(confirm==='discard'){const next=structuredClone(sh);draftRef.current=next;setDirty(false);setDraft(next);setConfirm('');save.reset();}else resource.mutate('restore_slots');}}/>}
  </>;
}
