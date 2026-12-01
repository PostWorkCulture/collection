(async()=>{const X=__X,T=X.THREE; const {GLTFExporter}=await import('/__export/gltf_exporter.js');
X.buildMap("valley"); const M={...X.M}; const FA=X.M.floorAt;   // (a copy: the page can start building something else while the trees load)
await new Promise(r=>setTimeout(r,9000));   // the Tripo trees load in the background
M.group.updateMatrixWorld(true);
const rm=[]; let inv=0, inst=0;
M.group.traverse(o=>{ if(o.isSprite||o.isLineSegments||o.isLight||o.isLine||o.isPoints) rm.push(o);
  else if(o.isInstancedMesh){ rm.push(o); inst++; }
  else if(o.isMesh){ const ms=Array.isArray(o.material)?o.material:[o.material]; if(ms.every(m=>m.visible===false||(m.transparent&&m.opacity<=0.01))){o.visible=false;inv++;} }});
for(const o of rm) o.parent&&o.parent.remove(o);
// name the big pieces Godot needs to find: the ground (the largest vertex-coloured mesh) and the water surface
let ground=null, gv=0; M.group.traverse(o=>{ if(o.isMesh&&o.geometry&&o.geometry.attributes.color){ const n=o.geometry.attributes.position.count; if(n>gv){gv=n;ground=o;} } });
if(ground) ground.name='valley_ground';
let rocks=0; M.group.traverse(o=>{ if(o.isMesh&&o!==ground&&o.visible&&o.material&&!Array.isArray(o.material)&&o.material.flatShading){ o.name='rock_'+(rocks++); } });   // the crags and slabs (crag() is the only flat-shaded material): the game collides with their own shape
M.group.traverse(o=>{ if(o.isMesh&&o.material&&(o.material.isShaderMaterial||o.material.type==='ShaderMaterial')) o.name=(o.name||'')+'_shader'; });
const boxes=M.boxes.map(b=>({b:[b.x0,b.y0,b.z0,b.x1,b.y1,b.z1].map(v=>+(+v).toFixed(3)),p:b.prop||'',hp:b.hp||0,m:b.mesh?1:0,see:b.see?1:0}));
const pick=o=>{const r={}; for(const k of Object.keys(o)){ const v=o[k]; if(typeof v==='number'||typeof v==='boolean'||typeof v==='string') r[k]=v; else if(v&&typeof v.x==='number'&&typeof v.z==='number') r[k]={x:v.x,y:v.y||0,z:v.z}; } return r;};
const zips=(M.zips||[]).map(pick), ladders=(M.ladders||[]).map(pick);
const G0x=-82,G0z=-72,GS=0.5,NX=329,NZ=289, grid=[];
for(let j=0;j<NZ;j++) for(let i=0;i<NX;i++) grid.push(+FA(G0x+i*GS,G0z+j*GS).toFixed(3));
const glb=await new GLTFExporter().parseAsync(M.group,{binary:true,onlyVisible:true,maxTextureSize:1024});
const u8=new Uint8Array(glb); let s=''; for(let i=0;i<u8.length;i+=32768) s+=String.fromCharCode.apply(null,u8.subarray(i,i+32768));
return {bounds:M.bounds, boxes, zips, ladders, spawns:M.spawns, shop:M.shopAt, grid:{x0:G0x,z0:G0z,step:GS,nx:NX,nz:NZ,h:grid}, glb:btoa(s), size:u8.length, removed:rm.length, inst, inv, ground_verts:gv, rocks};})()
