import { useEffect, useRef } from 'react';
import { DiceRenderer } from './renderer';
import type { DiceEvent } from './events';
import type { Die } from './physics';
export default function DiceScene({set,event,preview,onStatus}:{set:number;event:DiceEvent|null;preview:Die[];onStatus:(status:string)=>void}) {
  const canvas=useRef<HTMLCanvasElement>(null), renderer=useRef<DiceRenderer|null>(null);
  const labels=useRef<HTMLDivElement>(null);
  const current=useRef({event,preview,onStatus});current.current={event,preview,onStatus};
  const run=()=>{
    const r=renderer.current,c=current.current;if(!r)return;
    if(c.event) {c.onStatus('Кубики падают…');r.roll(c.event.dice,()=>c.onStatus('Бросок завершён'),c.onStatus);}
    else {r.preview(c.preview);c.onStatus('Кубики выбраны');}
  };
  useEffect(()=>{
    let cancelled=false,r:DiceRenderer;
    onStatus('Загружаем ваш набор кубиков…');
    try {r=new DiceRenderer(canvas.current!,labels.current!);}catch {onStatus('3D недоступно в этом браузере. Результаты доступны в истории.');return;}
    r.load(set).then(()=>{if(!cancelled){renderer.current=r;run();}}).catch(()=>{if(!cancelled)onStatus('Не удалось загрузить модели. Результат доступен в истории; проверьте соединение.');});
    const resize=()=>r.resize();window.addEventListener('resize',resize);
    return()=>{cancelled=true;renderer.current=null;window.removeEventListener('resize',resize);r.dispose();};
  },[set]);
  useEffect(run,[event,preview]);
  return <><canvas ref={canvas} className="dice-scene-canvas" aria-hidden="true"/><div ref={labels} className="dice-face-labels" aria-hidden="true"/></>;
}
