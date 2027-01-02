import { expect,it } from 'vitest';
import { Delivery,diceEvent } from './events';
it('extracts multi-attacks, damage, critical dice and keeps one advantage duplicate',()=>{
  const ev=diceEvent({id:7,actor:2,session:1,kind:'ability',payload:{parts:[{roll:{values:[20,20],chosen:20,mode:'advantage'},damage:{terms:[{sides:8,values:[3]}]},effects:[{critical_bonus:{terms:[{sides:6,values:[6]}]}}]}]}})!;
  expect(ev.dice.map(d=>[d.sides,d.value,d.kept])).toEqual([[20,20,true],[20,20,false],[8,3,true],[6,6,true]]);
  const delivery=new Delivery();expect(delivery.accept(ev)).toBe(true);expect(delivery.accept({...ev,title:'updated'})).toBe(false);
  expect(diceEvent({id:8,kind:'damage',payload:{source_event:7}})).toBeUndefined();
});
it('validates feed faces without spreading arbitrary raw payload into dice',()=>{
  expect(diceEvent({id:1,dice:[{sides:20,value:21},{sides:6,value:2},{sides:3,value:1}]})!.dice).toHaveLength(1);
});
