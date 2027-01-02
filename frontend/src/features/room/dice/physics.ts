import * as THREE from 'three';
import { Body, ContactMaterial, ConvexPolyhedron, Material, Plane, Vec3, World } from 'cannon-es';

export type Die = { sides: number; value: number; kept: boolean; label: string };
export type Hull = { vertices: THREE.Vector3[]; faces: number[][]; normals: THREE.Vector3[] };
export type Pose = { p: [number,number,number]; q: [number,number,number,number] };
export type Track = { frames: Pose[]; rotation: THREE.Quaternion; die: Die; percentile?: 'tens'|'units' };
export const SUPPORTED = [4,6,8,10,12,20,100];

export function physicalDice(dice: Die[]) {
  return dice.filter(d => SUPPORTED.includes(d.sides) && Number.isInteger(d.value) && d.value>=1 && d.value<=d.sides)
    .flatMap<{die:Die;percentile?:'tens'|'units'}>(d => d.sides===100 ? [
      { die:{...d,sides:10,value:Math.floor((d.value%100)/10)||10}, percentile:'tens' as const },
      { die:{...d,sides:10,value:(d.value%10)||10}, percentile:'units' as const },
    ] : [{ die:d, percentile:undefined }]).slice(0,24);
}

/** Collision polygons come solely from the uploaded mesh; merge coplanar triangles. */
export function hullOf(geometry: THREE.BufferGeometry): Hull {
  const pos=geometry.getAttribute('position'), normal=geometry.getAttribute('normal');
  const vertices:THREE.Vector3[]=[], faces:number[][]=[], normals:THREE.Vector3[]=[];
  for(let i=0;i<pos.count;i++) {
    const p=new THREE.Vector3().fromBufferAttribute(pos,i), n=new THREE.Vector3().fromBufferAttribute(normal,i).normalize();
    let vi=vertices.findIndex(v=>v.distanceTo(p)<.0001);
    if(vi<0) { vi=vertices.length; vertices.push(p); }
    let fi=normals.findIndex(v=>v.dot(n)>.99999);
    if(fi<0) { fi=normals.length; normals.push(n); faces.push([]); }
    if(!faces[fi].includes(vi)) faces[fi].push(vi);
  }
  faces.forEach((face,i)=>{
    const center=face.reduce((sum,j)=>sum.add(vertices[j]),new THREE.Vector3()).divideScalar(face.length);
    const x=vertices[face[0]].clone().sub(center).normalize(), y=new THREE.Vector3().crossVectors(normals[i],x);
    face.sort((a,b)=>Math.atan2(vertices[a].clone().sub(center).dot(y),vertices[a].clone().sub(center).dot(x))-
      Math.atan2(vertices[b].clone().sub(center).dot(y),vertices[b].clone().sub(center).dot(x)));
  });
  return { vertices,faces,normals };
}

/** A verified rotational symmetry changes the printed face, never the physical envelope. */
export function symmetry(hull: Hull, from: number, to: number) {
  const center=(fi:number)=>hull.faces[fi].reduce((v,j)=>v.add(hull.vertices[j]),new THREE.Vector3()).divideScalar(hull.faces[fi].length);
  const a=hull.vertices[hull.faces[from][0]].clone().sub(center(from)).normalize(), n=hull.normals[from];
  const src=new THREE.Matrix4().makeBasis(a,new THREE.Vector3().crossVectors(n,a),n);
  for(const vi of hull.faces[to]) {
    const b=hull.vertices[vi].clone().sub(center(to)).normalize(), m=hull.normals[to];
    const dst=new THREE.Matrix4().makeBasis(b,new THREE.Vector3().crossVectors(m,b),m);
    const q=new THREE.Quaternion().setFromRotationMatrix(dst.multiply(src.clone().transpose())).normalize();
    if(hull.vertices.every(v=>hull.vertices.some(w=>w.distanceTo(v.clone().applyQuaternion(q))<.002))) return q;
  }
  throw new Error('Нумерация модели не совпала с формой кубика');
}

export function readFace(hull:Hull, q:THREE.Quaternion, sides:number) {
  let best=0, score=-Infinity;
  hull.normals.forEach((n,i)=>{ const y=n.clone().applyQuaternion(q).y*(sides===4?-1:1); if(y>score){score=y;best=i;} });
  return best;
}

export function simulate(dice:Die[], hulls:Map<number,Hull>, values:Record<string,number[]>, width:number, depth:number): Track[] {
  const world=new World({gravity:new Vec3(0,-25,0),allowSleep:true});
  const material=new Material('dice');
  world.defaultContactMaterial.friction=.35;
  world.addContactMaterial(new ContactMaterial(material,material,{friction:.35,restitution:.42}));
  const wall=(p:Vec3,n:Vec3)=>{
    const body=new Body({mass:0,material,shape:new Plane(),position:p});
    body.quaternion.setFromVectors(new Vec3(0,0,1),n); world.addBody(body);
  };
  wall(new Vec3(),new Vec3(0,1,0));
  wall(new Vec3(-width/2,0,0),new Vec3(1,0,0)); wall(new Vec3(width/2,0,0),new Vec3(-1,0,0));
  wall(new Vec3(0,0,-depth/2),new Vec3(0,0,1)); wall(new Vec3(0,0,depth/2),new Vec3(0,0,-1));
  const entries=physicalDice(dice);
  const bodies=entries.map(({die},i)=>{
    const hull=hulls.get(die.sides)!;
    const body=new Body({mass:1,material,
      shape:new ConvexPolyhedron({vertices:hull.vertices.map(v=>new Vec3(v.x,v.y,v.z)),faces:hull.faces}),
      linearDamping:.28, angularDamping:.3,sleepSpeedLimit:.18,sleepTimeLimit:.35});
    body.position.set(-width*.3+(i%4)*1.6,3+Math.floor(i/4)*1.7,(i%6-2.5)*Math.min(1.7,depth/8));
    body.velocity.set(5+Math.random()*4,-1,Math.random()*5-2.5);
    body.angularVelocity.set(Math.random()*16-8,Math.random()*16-8,Math.random()*16-8);
    body.quaternion.setFromEuler(Math.random()*6,Math.random()*6,Math.random()*6);
    world.addBody(body); return body;
  });
  const tracks:Track[]=entries.map(d=>({...d,frames:[],rotation:new THREE.Quaternion()}));
  for(let frame=0;frame<720;frame++) {
    bodies.forEach((b,i)=>tracks[i].frames.push({p:[b.position.x,b.position.y,b.position.z],q:[b.quaternion.x,b.quaternion.y,b.quaternion.z,b.quaternion.w]}));
    if(frame>90 && bodies.every(b=>b.sleepState===Body.SLEEPING)) break;
    world.step(1/60);
  }
  bodies.forEach((body,i)=>{
    // Do not replay a cocked die or a simulation that never came to rest.
    const hull=hulls.get(entries[i].die.sides)!, q=new THREE.Quaternion(body.quaternion.x,body.quaternion.y,body.quaternion.z,body.quaternion.w);
    const fi=readFace(hull,q,entries[i].die.sides);
    if(body.sleepState!==Body.SLEEPING || Math.abs(hull.normals[fi].clone().applyQuaternion(q).y)<.98) throw new Error('Кубики не улеглись. Результат сохранён в истории.');
    tracks[i].rotation=symmetry(hull,values[String(entries[i].die.sides)].indexOf(entries[i].die.value),fi);
  });
  return tracks;
}
