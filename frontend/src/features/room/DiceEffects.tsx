import { lazy, Suspense, useEffect, useRef, useState } from 'react';
import { Dice5, Settings2, X } from 'lucide-react';
import { useApp } from '../../app';
import { request, ApiError, type Json } from '../../api/client';
import { Button, Field } from '../../components/ui';
import { Delivery, diceEvent, type DiceEvent } from './dice/events';
import catalogue from './dice/catalogue.json';
import type { Die } from './dice/physics';
import './dice/dice.css';
const DiceScene=lazy(()=>import('./dice/DiceScene'));
const KEY='sl:dice-3d:v1';
function saved() {
  try {
    const s=JSON.parse(localStorage.getItem(KEY)||'{}');
    return {enabled:s.enabled!==false,others:s.others!==false,set:catalogue.sets.some(v=>v.id===s.set)?s.set:0};
  } catch {return {enabled:true,others:true,set:0};}
}

export default function DiceEffects() {
  const a=useApp(), [prefs,setPrefs]=useState(saved), [open,setOpen]=useState(false);
  const [current,setCurrent]=useState<DiceEvent|null>(null),[preview,setPreview]=useState<Die[]>([]),[status,setStatus]=useState('');
  const [reduced,setReduced]=useState(()=>window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  const queue=useRef<DiceEvent[]>([]), active=useRef(false), delivery=useRef(new Delivery()), prefsRef=useRef(prefs);
  const timer=useRef<ReturnType<typeof setTimeout>|undefined>(undefined), available=useRef(true);
  prefsRef.current=prefs;
  const skip=()=>{clearTimeout(timer.current);active.current=false;setCurrent(null);setPreview([]);const next=queue.current.shift();if(next){active.current=true;setCurrent(next);}};
  const skipRef=useRef(skip);skipRef.current=skip;
  const allowed=prefs.enabled&&!a.reduced&&!reduced;
  const allowedRef=useRef(allowed);allowedRef.current=allowed;
  useEffect(()=>{
    const media=window.matchMedia('(prefers-reduced-motion: reduce)'),change=()=>setReduced(media.matches);
    media.addEventListener('change',change);return()=>media.removeEventListener('change',change);
  },[]);
  useEffect(()=>{try{localStorage.setItem(KEY,JSON.stringify(prefs));}catch{/* Settings still apply for this visit. */}},[prefs]);
  useEffect(()=>{if(!allowed){queue.current=[];skipRef.current();}},[allowed]);
  useEffect(()=>{
    let stopped=false,cursor:number|undefined,pending:AbortController|undefined;
    const accept=(event:DiceEvent|undefined)=>{
      if(!event || !delivery.current.accept(event) || !available.current || !allowedRef.current || document.hidden)return;
      if(!prefsRef.current.others && event.actor!==a.user.id)return;
      if(active.current){if(queue.current.length<8)queue.current.push(event);return;}
      active.current=true;setPreview([]);setCurrent(event);
    };
    const poll=async()=>{
      if(stopped || document.hidden || pending)return;
      const controller=new AbortController();pending=controller;
      try {
        const data=await request(`/room/dice-events/?campaign=${a.cid}&view=${a.masterMode?'dm':'player'}${cursor===undefined?'':`&cursor=${cursor}`}`,'GET',undefined,controller.signal);
        if(stopped||controller.signal.aborted)return;
        cursor=data.cursor;for(const event of data.events)accept(diceEvent(event));
      } catch(e) {
        if(e instanceof ApiError && [401,403,404].includes(e.status)) {stopped=true;available.current=false;queue.current=[];skipRef.current();}
      } finally {if(pending===controller)pending=undefined;}
    };
    const local=(ev:Event)=>{const {campaign,event}=(ev as CustomEvent<{campaign:string;event:Json}>).detail||{};if(campaign===a.cid)accept(diceEvent(event));};
    const selection=(ev:Event)=>{
      if(!allowedRef.current||active.current)return;
      const {campaign,dice}=(ev as CustomEvent<{campaign:string;dice:Die[]}>).detail||{};
      if(campaign===a.cid)setPreview(dice||[]);
    };
    const visibility=()=>{if(document.hidden){pending?.abort();queue.current=[];skipRef.current();cursor=undefined;}else void poll();};
    void poll();const interval=setInterval(poll,2000);
    window.addEventListener('sl:roll',local);window.addEventListener('sl:dice-selection',selection);document.addEventListener('visibilitychange',visibility);
    return()=>{stopped=true;pending?.abort();clearInterval(interval);clearTimeout(timer.current);window.removeEventListener('sl:roll',local);window.removeEventListener('sl:dice-selection',selection);document.removeEventListener('visibilitychange',visibility);};
  },[a.cid,a.masterMode,a.user.id]);
  const onStatus=(message:string)=>{
    setStatus(message);
    if(message==='Бросок завершён'||message.includes('истории')) {
      clearTimeout(timer.current);timer.current=setTimeout(()=>skipRef.current(),message==='Бросок завершён'?2500:4500);
    }
  };
  const showing=allowed&&(current||preview.length>0);
  const physicalCount=current?.dice.reduce((n,d)=>n+(d.sides===100?2:1),0)||0;
  const caption=current?.dice.map(d=>`d${d.sides}: ${d.value}${d.kept?'':' (не учтён)'}`).join(', ');
  return <>
    <div className="dice-appearance">
      <Button variant="secondary" onClick={()=>setOpen(!open)} aria-expanded={open} aria-controls="dice-appearance-panel"><Settings2 size={16}/> Кубики</Button>
      {open&&<section id="dice-appearance-panel" className="dice-appearance-panel" aria-label="Внешний вид кубиков">
        <div className="section-title"><h3>3D-кубики</h3><button type="button" aria-label="Закрыть настройки кубиков" onClick={()=>setOpen(false)}><X size={18}/></button></div>
        <label className="dice-check"><input type="checkbox" checked={prefs.enabled} onChange={e=>setPrefs({...prefs,enabled:e.target.checked})}/> Показывать анимацию</label>
        <label className="dice-check"><input type="checkbox" checked={prefs.others} onChange={e=>setPrefs({...prefs,others:e.target.checked})}/> Показывать броски участников</label>
        <Field label="Набор моделей"><select value={prefs.set} onChange={e=>setPrefs({...prefs,set:Number(e.target.value)})}>{catalogue.sets.map(s=><option key={s.id} value={s.id}>{s.name}</option>)}</select></Field>
        {(a.reduced||reduced)&&<p>Анимация отключена настройкой уменьшения движения.</p>}
        <Button variant="secondary" disabled={!allowed} onClick={()=>{setOpen(false);queue.current=[];active.current=true;setPreview([]);setCurrent({id:0,actor:a.user.id,session:0,title:'Предпросмотр набора',dice:[4,6,8,10,12,20].map(sides=>({sides,value:sides,kept:true,label:'Предпросмотр'}))});}}>Предпросмотр набора</Button>
        <p className="muted">В предпросмотре показаны максимальные грани. D20 использует полумесяц для 20; ноль на D10 означает 10. D100 — пара D10: десятки и единицы.</p>
        <small>Модели <a href="https://sketchfab.com/3d-models/rpg-dice-set-2498c370c56842f89fa3d7096c72ed56" target="_blank" rel="noreferrer">ghosted</a>, CC BY 4.0</small>
      </section>}
    </div>
    {showing&&<div className="dice-scene" data-phase={status==='Бросок завершён'?'settled':'active'}>
      <Suspense fallback={null}><DiceScene set={prefs.set} event={current} preview={preview} onStatus={onStatus}/></Suspense>
      <div className="dice-scene-caption" role="status"><Dice5 size={19}/><div><strong>{current?.title||'Набор для броска'}</strong><span>{status}</span>{caption&&<small>{caption}</small>}{physicalCount>24&&<small>Показаны первые 24 кубика; полный результат — в истории.</small>}</div><button type="button" onClick={skip} aria-label="Скрыть текущую анимацию кубиков"><X size={20}/></button></div>
    </div>}
  </>;
}
