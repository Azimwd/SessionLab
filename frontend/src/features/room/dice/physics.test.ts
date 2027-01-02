// @vitest-environment node
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { expect, it } from 'vitest';
import * as THREE from 'three';
import catalogue from './catalogue.json';
import { hullOf, physicalDice, readFace, simulate, symmetry, type Die } from './physics';

const bytes=readFileSync(new URL('../../../../public/assets/dice/rpg_dice_set.glb',import.meta.url));
const jsonSize=bytes.readUInt32LE(12), gltf=JSON.parse(bytes.subarray(20,20+jsonSize).toString()), binary=bytes.subarray(28+jsonSize);
function attribute(index:number) {
  const a=gltf.accessors[index], view=gltf.bufferViews[a.bufferView], count=a.type==='VEC3'?3:2, out=[];
  for(let i=0;i<a.count;i++)for(let j=0;j<count;j++)out.push(binary.readFloatLE((view.byteOffset||0)+(a.byteOffset||0)+i*(view.byteStride||count*4)+j*4));
  return new THREE.Float32BufferAttribute(out,count);
}
function geometry(index:number) {
  const mesh=gltf.meshes[index].primitives[0], g=new THREE.BufferGeometry();
  g.setAttribute('position',attribute(mesh.attributes.POSITION));g.setAttribute('normal',attribute(mesh.attributes.NORMAL));
  const h=hullOf(g), c=h.vertices.reduce((v,p)=>v.add(p),new THREE.Vector3()).divideScalar(h.vertices.length);
  const radius=Math.max(...h.vertices.map(v=>v.distanceTo(c)));g.translate(-c.x,-c.y,-c.z);g.scale(.78/radius,.78/radius,.78/radius);return g;
}
it('uses the unchanged uploaded GLB and all seven complete sets',()=>{
  expect(createHash('sha256').update(bytes).digest('hex')).toBe(catalogue.sha256);
  expect(catalogue.sets).toHaveLength(7);
  expect(catalogue.credit.license).toContain('CC-BY-4.0');
  for(const set of catalogue.sets)for(const [s,index] of Object.entries(set.meshes)) {
    const hull=hullOf(geometry(index)),values=catalogue.values[s as keyof typeof catalogue.values];
    expect(hull.faces).toHaveLength(Number(s));expect([...values].sort((a,b)=>a-b)).toEqual(Array.from({length:Number(s)},(_,i)=>i+1));
    const base=hullOf(geometry(catalogue.sets[0].meshes[s as keyof typeof set.meshes]));
    hull.normals.forEach((normal,i)=>expect(normal.distanceTo(base.normals[i])).toBeLessThan(.001));
    hull.faces.forEach(face=>{
      const [a,b,c]=face.map(j=>hull.vertices[j]);
      expect(b.clone().sub(a).cross(c.clone().sub(b)).dot(a)).toBeGreaterThan(0);
    });
  }
});
it('maps every labelled face onto every other face by an actual mesh symmetry',()=>{
  for(const [s,index] of Object.entries(catalogue.sets[0].meshes)) {
    const hull=hullOf(geometry(index));
    hull.faces.forEach((_,from)=>hull.faces.forEach((_,to)=>{
      const rotation=symmetry(hull,from,to);
      expect(hull.normals[from].clone().applyQuaternion(rotation).distanceTo(hull.normals[to])).toBeLessThan(.002);
      // The starting mesh envelope is identical throughout replay, not changed at the last frame.
      expect(hull.vertices.every(v=>hull.vertices.some(w=>w.distanceTo(v.clone().applyQuaternion(rotation))<.002))).toBe(true);
    }));
    expect(catalogue.values[s as keyof typeof catalogue.values]).toHaveLength(Number(s));
  }
});
it('splits percentile extremes and rejects invalid/unsupported faces',()=>{
  const die=(value:number,sides=100)=>({value,sides,kept:true,label:'test'});
  expect(physicalDice([die(100),die(1),die(99)]).map(d=>d.die.value)).toEqual([10,10,10,1,9,9]);
  expect(physicalDice([die(101),die(0),die(1,3)])).toEqual([]);
  expect(physicalDice(Array.from({length:50},()=>die(1,20)))).toHaveLength(24);
});
it('replays physical collisions with the saved value on the final face',()=>{
  const hulls=new Map(Object.entries(catalogue.sets[0].meshes).map(([s,index])=>[Number(s),hullOf(geometry(index))]));
  const dice:Die[]=[4,6,8,10,12,20].map(sides=>({sides,value:Math.ceil(sides/2),kept:true,label:'test'}));
  let tracks:ReturnType<typeof simulate>|undefined;
  for(let attempt=0;attempt<4 && !tracks;attempt++)try{tracks=simulate(dice,hulls,catalogue.values,25,18);}catch{/* Same cocked-die retry as the worker. */}
  expect(tracks).toBeDefined();
  tracks!.forEach(track=>{
    const last=track.frames.at(-1)!,q=new THREE.Quaternion(...last.q).multiply(track.rotation),h=hulls.get(track.die.sides)!;
    const fi=readFace(h,q,track.die.sides);
    expect(catalogue.values[String(track.die.sides) as keyof typeof catalogue.values][fi]).toBe(track.die.value);
    expect(track.frames.length).toBeGreaterThan(90);
    track.frames.forEach(frame=>{expect(Math.abs(frame.p[0])).toBeLessThan(12.6);expect(Math.abs(frame.p[2])).toBeLessThan(9.1);});
  });
},15000);
it('settles a batch of twenty D20 without changing any saved value',()=>{
  const hull=hullOf(geometry(catalogue.sets[0].meshes['20'])),hulls=new Map([[20,hull]]);
  const dice=Array.from({length:20},(_,i)=>({sides:20,value:i+1,kept:true,label:'test'}));
  let tracks:ReturnType<typeof simulate>|undefined;
  for(let attempt=0;attempt<4 && !tracks;attempt++)try{tracks=simulate(dice,hulls,catalogue.values,25,18);}catch{/* Discard a cocked visual path. */}
  expect(tracks).toHaveLength(20);
  tracks!.forEach(t=>expect(catalogue.values['20'][readFace(hull,new THREE.Quaternion(...t.frames.at(-1)!.q).multiply(t.rotation),20)]).toBe(t.die.value));
},15000);
