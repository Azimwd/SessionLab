import type { Json } from '../../../api/client';
import type { Die } from './physics';
const SUPPORTED=[4,6,8,10,12,20,100];
export type DiceEvent = { id:number; actor:number; session:number; title:string; dice:Die[] };
const valid=(dice:unknown):Die[]=>Array.isArray(dice)?dice.filter(d=>d && SUPPORTED.includes(d.sides) && Number.isInteger(d.value) && d.value>0 && d.value<=d.sides).slice(0,200):[];

export function diceEvent(event:Json):DiceEvent|undefined {
  if(!Number.isSafeInteger(event.id)) return;
  if(event.dice) return {...event,dice:valid(event.dice)} as DiceEvent;
  if(!['roll','ability'].includes(event.kind)) return;
  const p=event.payload||{}, dice:Die[]=[];
  const append=(roll:Json|undefined,label:string)=>{
    if(!roll) return;
    let chosen=false;
    for(const term of roll.terms || (Array.isArray(roll.values)?[{sides:20,values:roll.values}]:[])) {
      for(const value of term.values||[]) {
        const kept=!['advantage','disadvantage'].includes(roll.mode) || (!chosen && value===roll.chosen);
        if(kept) chosen=true;
        dice.push({sides:term.sides,value,kept,label});
      }
    }
  };
  for(const part of p.parts||[p]) {
    append(part.roll,'Бросок'); append(part.damage,'Урон / лечение');
    for(const roll of part.upcast||[]) append(roll,'Усиление');
    for(const effect of part.effects||[]) {append(effect.roll,'Дополнительный эффект');append(effect.critical_bonus,'Критический урон');}
  }
  return {id:event.id,actor:event.actor,session:event.session,title:p.label||p.name||'Бросок',dice:valid(dice)};
}

export class Delivery {
  private seen=new Set<number>();
  accept(event:DiceEvent) {
    if(this.seen.has(event.id)) return false;
    this.seen.add(event.id);
    if(this.seen.size>1000) this.seen.delete(this.seen.values().next().value!);
    return event.dice.length>0;
  }
}
