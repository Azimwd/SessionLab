import * as THREE from 'three';
import { simulate, type Die, type Hull } from './physics';
self.onmessage=(e:MessageEvent<{dice:Die[];width:number;depth:number;hulls:[number,{vertices:number[][];faces:number[][];normals:number[][]}][];values:Record<string,number[]>}>)=>{
  const {dice,width,depth,values}=e.data;
  const hulls=new Map<number,Hull>(e.data.hulls.map(([s,h])=>[s,{faces:h.faces,vertices:h.vertices.map(v=>new THREE.Vector3(...v as [number,number,number])),normals:h.normals.map(v=>new THREE.Vector3(...v as [number,number,number]))}]));
  for(let attempt=0;attempt<4;attempt++) {
    try {
      const tracks=simulate(dice,hulls,values,width,depth);
      self.postMessage({tracks:tracks.map(t=>({...t,rotation:t.rotation.toArray()}))}); return;
    } catch { /* A cocked die is resimulated before any frames are shown. */ }
  }
  self.postMessage({error:'Не удалось показать бросок. Сохранённый результат доступен в истории.'});
};
