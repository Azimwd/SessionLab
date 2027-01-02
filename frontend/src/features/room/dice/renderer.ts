import * as THREE from 'three';
import { catalogue, loadSet, disposeModels, type Model } from './models';
import { physicalDice, type Die, type Track } from './physics';

export class DiceRenderer {
  private renderer:THREE.WebGLRenderer;
  private scene=new THREE.Scene();
  private camera=new THREE.OrthographicCamera();
  private models?:Map<number,Model>;
  private dice:THREE.Group[]=[];
  private worker?:Worker;
  private frame=0;
  private dead=false;
  private width=20;
  private depth=15;
  private labels:{node:HTMLSpanElement;die:THREE.Group}[]=[];
  constructor(canvas:HTMLCanvasElement,private labelLayer:HTMLDivElement) {
    this.renderer=new THREE.WebGLRenderer({canvas,alpha:true,antialias:true});
    this.renderer.setPixelRatio(Math.min(devicePixelRatio||1,1.5));
    this.renderer.shadowMap.enabled=true;
    this.renderer.shadowMap.type=THREE.PCFShadowMap;
    this.renderer.outputColorSpace=THREE.SRGBColorSpace;
    this.scene.add(new THREE.HemisphereLight(0xffffff,0x999999,2.6));
    const light=new THREE.DirectionalLight(0xffffff,3);
    light.position.set(-10,25,12);light.castShadow=true;
    light.shadow.mapSize.set(1024,1024);
    light.shadow.camera.left=-35;light.shadow.camera.right=35;light.shadow.camera.top=35;light.shadow.camera.bottom=-35;
    light.shadow.bias=-.0005; this.scene.add(light);
    const floor=new THREE.Mesh(new THREE.PlaneGeometry(200,200),new THREE.ShadowMaterial({opacity:.22}));
    floor.rotation.x=-Math.PI/2;floor.position.y=-.01;floor.receiveShadow=true;this.scene.add(floor);
    this.camera.position.set(0,45,.001);this.camera.up.set(0,0,-1);this.camera.lookAt(0,0,0);
    this.resize();
  }
  async load(set:number) {
    const models=await loadSet(set);
    if(this.dead) {disposeModels(models);return;}
    this.models=models;
  }
  resize() {
    const px=Math.max(28,Math.min(48,window.innerWidth/12));
    this.width=window.innerWidth/px;this.depth=window.innerHeight/px;
    this.renderer.setSize(window.innerWidth,window.innerHeight,false);
    this.camera.left=-this.width/2;this.camera.right=this.width/2;this.camera.top=this.depth/2;this.camera.bottom=-this.depth/2;
    this.camera.near=.1;this.camera.far=100;this.camera.updateProjectionMatrix();this.draw();
  }
  private draw() {
    if(this.dead)return;
    this.renderer.render(this.scene,this.camera);
    for(const {node,die} of this.labels) {
      const p=die.position.clone().project(this.camera);
      node.style.transform=`translate(${(p.x+1)*window.innerWidth/2}px,${(1-p.y)*window.innerHeight/2+30}px) translateX(-50%)`;
      node.hidden=!die.visible;
    }
  }
  private reset(dice:Die[]) {
    cancelAnimationFrame(this.frame);this.worker?.terminate();
    this.labelLayer.replaceChildren();this.labels=[];
    this.dice.forEach(d=>this.scene.remove(d));
    let percentile=0;
    const entries=physicalDice(dice), cols=Math.max(1,Math.min(8,Math.floor(this.width/1.8))), rows=Math.ceil(entries.length/cols);
    this.dice=entries.map(({die,percentile:part},i)=>{
      const model=this.models!.get(die.sides)!;
      const mesh=new THREE.Mesh(model.geometry,model.material);mesh.castShadow=true;
      const group=new THREE.Group();group.add(mesh);
      // Kept/unused is communicated by the result caption, not by changing supplied textures.
      group.position.set((i%cols-(Math.min(cols,entries.length)-1)/2)*1.6,.9,(Math.floor(i/cols)-(rows-1)/2)*1.8);
      if(part) {
        if(part==='tens')percentile++;
        const node=document.createElement('span');node.textContent=`D100 № ${percentile}: ${part==='tens'?'десятки':'единицы'}`;
        this.labelLayer.appendChild(node);this.labels.push({node,die:group});
      }
      this.scene.add(group);return group;
    });
  }
  preview(dice:Die[]) { if(!this.models)return;this.reset(dice);this.draw(); }
  roll(dice:Die[],done:()=>void,fail:(message:string)=>void) {
    if(!this.models || this.dead)return;
    this.reset(dice);
    // Lift the selected set off the board before its throw, rather than changing it in place.
    this.dice.forEach(d=>d.visible=false);this.draw();
    let worker:Worker;
    try {worker=new Worker(new URL('./physics.worker.ts',import.meta.url),{type:'module'});}catch{fail('3D-анимация недоступна. Результат сохранён в истории.');return;}
    this.worker=worker;
    worker.onerror=()=>{ if(this.worker===worker){worker.terminate();fail('Анимация недоступна. Результат сохранён в истории.');} };
    worker.onmessage=(e:MessageEvent<{error?:string;tracks:(Omit<Track,'rotation'>&{rotation:number[]})[]}>)=>{
      if(this.dead || this.worker!==worker)return;
      worker.terminate(); this.worker=undefined;
      if(e.data.error){fail(e.data.error);return;}
      const tracks=e.data.tracks, duration=tracks[0]?.frames.length||0;
      tracks.forEach((t,i)=>{
        this.dice[i].visible=true;
        this.dice[i].children[0].quaternion.fromArray(t.rotation);
      });
      const started=performance.now(), a=new THREE.Quaternion(), b=new THREE.Quaternion();
      const animate=(now:number)=>{
        if(this.dead)return;
        const f=Math.max(0,Math.min(duration-1,(now-started)*.06)), k=Math.floor(f), mix=f-k;
        tracks.forEach((t,i)=>{
          const p=t.frames[k],q=t.frames[Math.min(duration-1,k+1)], mesh=this.dice[i];
          mesh.position.set(p.p[0]+(q.p[0]-p.p[0])*mix,p.p[1]+(q.p[1]-p.p[1])*mix,p.p[2]+(q.p[2]-p.p[2])*mix);
          a.fromArray(p.q);b.fromArray(q.q);mesh.quaternion.copy(a.slerp(b,mix));
        });
        this.draw();
        if(f<duration-1)this.frame=requestAnimationFrame(animate);else done();
      };
      this.frame=requestAnimationFrame(animate);
    };
    worker.postMessage({dice,width:this.width,depth:this.depth,values:catalogue.values,
      hulls:[...this.models].map(([s,m])=>[s,{vertices:m.hull.vertices.map(v=>v.toArray()),faces:m.hull.faces,normals:m.hull.normals.map(v=>v.toArray())}])});
  }
  dispose() {
    this.dead=true;cancelAnimationFrame(this.frame);this.worker?.terminate();
    this.labelLayer.replaceChildren();
    this.models&&disposeModels(this.models);
    this.scene.traverse(obj=>{const m=obj as THREE.Mesh;if(m.isMesh && !this.dice.some(d=>d.children.includes(m))) {m.geometry.dispose();if(!Array.isArray(m.material))m.material.dispose();}});
    // React StrictMode reuses the canvas during its effect replay; losing that context
    // makes the next renderer query a lost GPU context and fail before loading models.
    this.renderer.dispose();
  }
}
