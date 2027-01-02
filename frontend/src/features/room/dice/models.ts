import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import catalogue from './catalogue.json';
import { hullOf, type Hull } from './physics';

export { catalogue };
export type Model = { geometry:THREE.BufferGeometry; material:THREE.Material|THREE.Material[]; hull:Hull };
export async function loadSet(id:number):Promise<Map<number,Model>> {
  const loader=new GLTFLoader();
  const gltf=await loader.loadAsync(`/assets/dice/rpg_dice_set.glb?v=${catalogue.sha256}`);
  const set=catalogue.sets.find(s=>s.id===id)||catalogue.sets[0];
  const models=new Map<number,Model>();
  // getDependency loads exactly the mesh resource, without the source display layout.
  for(const [sides,index] of Object.entries(set.meshes)) {
    const mesh=await gltf.parser.getDependency('mesh',index) as THREE.Mesh;
    const geometry=mesh.geometry.clone();
    const rawHull=hullOf(geometry);
    const center=rawHull.vertices.reduce((sum,v)=>sum.add(v),new THREE.Vector3()).divideScalar(rawHull.vertices.length);
    geometry.translate(-center.x,-center.y,-center.z);
    const radius=Math.max(...rawHull.vertices.map(v=>v.distanceTo(center)));
    geometry.scale(.78/radius,.78/radius,.78/radius);
    models.set(Number(sides),{geometry,material:mesh.material,hull:hullOf(geometry)});
  }
  // Keep only this set; release the remaining six texture sets loaded by GLTFLoader.
  const kept=new Set([...models.values()].flatMap(m=>Array.isArray(m.material)?m.material:[m.material]));
  const unused=new Set<THREE.Material>();
  gltf.scene.traverse(obj=>{
    const mesh=obj as THREE.Mesh;
    if(!mesh.isMesh) return;
    mesh.geometry.dispose();
    for(const m of Array.isArray(mesh.material)?mesh.material:[mesh.material]) if(!kept.has(m)) unused.add(m);
  });
  unused.forEach(disposeMaterial);
  return models;
}
function disposeMaterial(material:THREE.Material) {
  for(const value of Object.values(material)) if(value instanceof THREE.Texture) { value.dispose(); const bitmap=value.source.data; if(typeof bitmap?.close==='function') bitmap.close(); }
  material.dispose();
}
export function disposeModels(models:Map<number,Model>) {
  const materials=new Set<THREE.Material>();
  models.forEach(m=>{m.geometry.dispose();for(const mat of Array.isArray(m.material)?m.material:[m.material])materials.add(mat);});
  materials.forEach(disposeMaterial);
}
