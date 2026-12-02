// Runs inside imok 1v1 at collection-v1 (76738cc) through ../mansion_export/probe.py (see README.md).
// Builds each gun's detailed loadout model (heroModel, the same one 1v1 draws in first person and in the characters'
// hands) and returns it as a GLB, set up the way collection/weapons/weapon_model.gd expects a gun:
//   - pointing down -Z, real-world size, the right hand's grip at GRIP (fighter.gd's GUN_GRIP)
//   - markers: "Muzzle" (barrel tip), "Sight" (the rear sight, on the sight line), "Fore" (where the left hand goes)
//   - the gun's own colour named "accent" (a skin replaces it), the crossbow's loaded bolt named "bolt_loaded"
//   - effects that only work in the web game left out: muzzle heat glows, sprites, the fired-state duplicates
// The Dual Pistols come out as one pistol ("duals"): the game puts one in each hand.
(async()=>{const X=__X,T=X.THREE; const {GLTFExporter}=await import('/__export/gltf_exporter.js');
const IDS={mp5:'smg',uzi:'hornet',vector:'vector',p90:'p90',ump:'ump',sting:'sting',duals:'duals',crossbow:'crossbow',shotgun:'shotgun',rocket:'rocket'};
// metres per 1v1 unit: the SMGs and crossbow share one, so they keep 1v1's sizes against each other (MP5 0.59 m,
// crossbow 0.97 m); the pistol is drawn smaller so a 1911 is about its real 0.23 m
const SCALE={duals:0.33}, S0=0.48;
const GRIP={duals:[0,-0.05,0]}, GRIP0=[0,-0.08,0.03];
const out={};
for(const [ours,web] of Object.entries(IDS)){
  const g=X.heroModel(web,X.B.roundedBox,true); const U=g.userData;
  // drop what the exporter can't carry or the game draws itself
  const rm=[]; g.traverse(o=>{ if(o.isSprite||o.isLine||o.isLineSegments||o.isPoints||o.isLight) rm.push(o);
    else if(o.isMesh){ const ms=Array.isArray(o.material)?o.material:[o.material];
      if(!o.visible||o.userData.fpOnly||ms.some(m=>m.userData&&m.userData.fired)||ms.every(m=>m.transparent&&m.opacity<=0.01)) rm.push(o); } });
  if(ours==='duals') for(const c of g.children) if(c.isGroup&&Math.abs(c.position.x)>0.3) rm.push(c);   // the second pistol
  for(const o of rm) o.parent&&o.parent.remove(o);
  // name the materials: the gun's colour is "accent"; failing that (the pistols are steel), the bright bare metal
  // (matched on hue: the finish mutes and darkens it, by different amounts on different parts)
  const want={}; new T.Color(X.GUNS[web].color).getHSL(want); let acc=0; const mats=new Set(); g.traverse(o=>{ if(o.isMesh) (Array.isArray(o.material)?o.material:[o.material]).forEach(m=>mats.add(m)); });
  for(const m of mats){ m.name='m'; if(want.s>.3&&want.l<.85&&m.color&&!m.transparent&&!m.map&&!(m.emissive&&m.emissive.getHex())){ const h={}; m.color.getHSL(h); const dh=Math.min(Math.abs(h.h-want.h),1-Math.abs(h.h-want.h));
    if(h.s>.2&&h.l>.12&&dh<.06){m.name='accent';acc++;} } }
  if(!acc){ // no colour to go by (the Vector is black, the P90 silver, the pistols steel): the material that covers the most of the gun
    const area=new Map(), a=new T.Vector3(), b=new T.Vector3(), c=new T.Vector3();
    g.updateMatrixWorld(true);
    g.traverse(o=>{ if(!o.isMesh||Array.isArray(o.material)) return; const m=o.material; if(!m.color||m.transparent||(m.emissive&&m.emissive.getHex())) return;
      const p=o.geometry.attributes.position, ix=o.geometry.index, n=ix?ix.count:p.count; let s=0;
      for(let i=0;i<n;i+=3){ a.fromBufferAttribute(p,ix?ix.getX(i):i).applyMatrix4(o.matrixWorld); b.fromBufferAttribute(p,ix?ix.getX(i+1):i+1).applyMatrix4(o.matrixWorld); c.fromBufferAttribute(p,ix?ix.getX(i+2):i+2).applyMatrix4(o.matrixWorld); s+=b.sub(a).cross(c.sub(a)).length()/2; }
      area.set(m,(area.get(m)||0)+s); });
    const best=[...area.entries()].sort((x,y)=>y[1]-x[1])[0]; if(best){best[0].name='accent';acc++;} }
  g.traverse(o=>{ if(o.isMesh){ const ms=Array.isArray(o.material)?o.material:[o.material]; if(ms.some(m=>m.userData&&m.userData.loaded)) o.name='bolt_loaded'; } });
  // 1v1 draws a new canvas for many parts' wear and roughness maps; the same picture becomes one texture, and then
  // the same finish one material, so the game can merge those parts into one draw call
  const texBy=new Map(), matBy=new Map(), key=t=>{ if(!t||!t.image) return ''; const im=t.image; try{ return (im.toDataURL?im.toDataURL():im.src||'')+'|'+t.repeat.x+','+t.repeat.y+'|'+t.wrapS+'|'+t.colorSpace; }catch(e){ return t.uuid; } };
  for(const m of mats) for(const slot of ['map','roughnessMap','metalnessMap','normalMap','bumpMap','emissiveMap','alphaMap']){ const t=m[slot]; if(!t) continue; const k=key(t); if(!texBy.has(k)) texBy.set(k,t); m[slot]=texBy.get(k); }
  const mkey=m=>JSON.stringify([m.type,m.name,m.color&&m.color.getHex(),m.emissive&&m.emissive.getHex(),m.emissiveIntensity,m.metalness,m.roughness,m.transparent,m.opacity,m.side,
    ...['map','roughnessMap','metalnessMap','normalMap','bumpMap','emissiveMap','alphaMap'].map(s=>m[s]?m[s].uuid:''),m.normalScale&&m.normalScale.x,m.bumpScale,m.userData&&m.userData.loaded?1:0]);
  g.traverse(o=>{ if(!o.isMesh||Array.isArray(o.material)) return; const k=mkey(o.material); if(!matBy.has(k)) matBy.set(k,o.material); o.material=matBy.get(k); });
  mats.clear(); g.traverse(o=>{ if(o.isMesh) (Array.isArray(o.material)?o.material:[o.material]).forEach(m=>mats.add(m)); });
  // place it: turned to face -Z, scaled, the grip on GRIP
  const s=SCALE[ours]||S0, gp=GRIP[ours]||GRIP0, hr=(U.hands&&U.hands.r)||[0,-.2,-.1];
  const root=new T.Group(); root.name='gun_'+ours; const inner=new T.Group(); inner.name='model'; root.add(inner); inner.add(g);
  inner.rotation.y=Math.PI; inner.scale.setScalar(s);
  inner.position.set(gp[0]+hr[0]*s, gp[1]-hr[1]*s, gp[2]+hr[2]*s);
  const P=(x,y,z)=>new T.Vector3(x,y,z).multiplyScalar(s).applyAxisAngle(new T.Vector3(0,1,0),Math.PI).add(inner.position);
  const mark=(n,v)=>{const o=new T.Object3D();o.name=n;o.position.copy(v);root.add(o);return [+v.x.toFixed(4),+v.y.toFixed(4),+v.z.toFixed(4)];};
  const marks={Muzzle:mark('Muzzle',P(0,U.muzY??.05,U.muzZ||1)),
    Sight:mark('Sight',P(0,ours==='duals'?U.muzY??.06:U.sightY||.2,U.rearZ||-.1)),
    Fore:mark('Fore',P(...((U.hands&&U.hands.l&&ours!=='duals')?U.hands.l:[0,-.1,.3])))};
  root.updateMatrixWorld(true);
  const bb=new T.Box3().setFromObject(root), sz=bb.getSize(new T.Vector3());
  let tris=0, meshes=0; root.traverse(o=>{ if(o.isMesh){meshes++; const gi=o.geometry; tris+=(gi.index?gi.index.count:gi.attributes.position.count)/3;} });
  const glb=await new GLTFExporter().parseAsync(root,{binary:true,onlyVisible:true,maxTextureSize:512});
  const u8=new Uint8Array(glb); let b=''; for(let i=0;i<u8.length;i+=32768) b+=String.fromCharCode.apply(null,u8.subarray(i,i+32768));
  const accs=[...mats].filter(m=>m.name==='accent').map(m=>'#'+m.color.getHexString());
  out[ours]={glb:btoa(b),accs,nmats:mats.size,ntex:texBy.size,want:X.GUNS[web].color,bytes:u8.length,size:sz.toArray().map(v=>+v.toFixed(3)),min:bb.min.toArray().map(v=>+v.toFixed(3)),max:bb.max.toArray().map(v=>+v.toFixed(3)),
    marks,accent:acc,meshes,tris:Math.round(tris),removed:rm.length};
}
return out;})()
