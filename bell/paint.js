/* Original ink-and-wash scenery drawn in five depth planes. */
(() => {
'use strict';
const C=document.querySelector('#view'), g=C.getContext('2d',{alpha:false});
const W=960,H=540,T=Math.PI*2;
const grainCanvas=document.createElement('canvas');grainCanvas.width=grainCanvas.height=128;
const grainCtx=grainCanvas.getContext('2d'), noise=grainCtx.createImageData(128,128);
let seed=84;
for(let i=0;i<noise.data.length;i+=4){seed=(seed*1664525+1013904223)>>>0;
 noise.data[i]=noise.data[i+1]=noise.data[i+2]=(seed&255)>126?242:13;
 noise.data[i+3]=(seed>>>24)&19;
}
grainCtx.putImageData(noise,0,0);const grain=g.createPattern(grainCanvas,'repeat');
const clamp=(v,a,b)=>Math.min(b,Math.max(a,v));
const hash=i=>{const f=Math.sin(i*127.1+311.7)*43758.5453;return f-Math.floor(f)};
const rect=(x,y,w,h,c)=>{g.fillStyle=c;g.fillRect(x,y,w,h)};
function shape(c,a){g.fillStyle=c;g.beginPath();a.forEach(([x,y],i)=>i?g.lineTo(x,y):g.moveTo(x,y));g.closePath();g.fill()}
function ellipse(x,y,rx,ry,c,rot=0){g.fillStyle=c;g.beginPath();g.ellipse(x,y,Math.max(.1,rx),Math.max(.1,ry),rot,0,T);g.fill()}
function line(c,w,fn){g.strokeStyle=c;g.lineWidth=w;g.beginPath();fn();g.stroke()}
function glow(x,y,r,c){const f=g.createRadialGradient(x,y,0,x,y,r);f.addColorStop(0,c);f.addColorStop(1,'transparent');g.fillStyle=f;g.fillRect(x-r,y-r,r*2,r*2)}
function arch(x,y,w,h,c,depth=0){
 g.fillStyle=c;g.beginPath();g.moveTo(x,y+h);g.lineTo(x,y+w*.65);
 g.quadraticCurveTo(x+w*.18,y+w*.19,x+w*.5,y);
 g.quadraticCurveTo(x+w*.82,y+w*.19,x+w,y+w*.65);
 g.lineTo(x+w,y+h);g.closePath();g.fill();
 if(depth)arch(x+depth,y+depth*1.6,w-2*depth,h-depth*1.6,'#172632',0);
}
function tower(x,y,w,h,c,lit,i){
 rect(x,y,w,h,c);
 shape(c,[[x-w*.12,y],[x+w*.48,y-w*.9],[x+w*1.13,y]]);
 for(let j=0;j<3;j++)if(hash(i*30+j)>.23)arch(x+w*.36,y+16+j*w*.46,w*.18,w*.29,lit);
 rect(x+w*.10,y+h*.68,w*.80,3,'#c5cdd61b');
}
function vines(x,y,d,c,n=8,dir=1){
 line(c,1.6,()=>{g.moveTo(x,y);g.bezierCurveTo(x-12*dir,y-d*.29,x+16*dir,y-d*.67,x+19*dir,y-d)});
 for(let i=1;i<n;i++){
 const t=i/n, xx=x+(t*t*22-2)*dir,yy=y-d*t, s=i%2?1:-1;
 ellipse(xx+5*s,yy,7*(1-t*.6),2.5,c,s*.64);
 }
}
function bell(x,y,s,c,detail,t){
 g.save();g.translate(x,y);g.rotate(Math.sin(t*.49)*.039);
 line(detail,2,()=>{g.moveTo(0,-s*1.75);g.lineTo(0,-s*.47)});
 ellipse(0,s*.52,s*.18,s*.19,detail);
 g.fillStyle=c;g.beginPath();g.moveTo(-s*.56,s*.37);g.quadraticCurveTo(-s*.30,s*.09,-s*.31,-s*.23);
 g.quadraticCurveTo(0,-s*.74,s*.31,-s*.23);g.quadraticCurveTo(s*.30,s*.09,s*.56,s*.37);g.closePath();g.fill();
 line(detail,1.6,()=>{g.moveTo(-s*.55,s*.37);g.lineTo(s*.55,s*.37)});
 g.restore();
}
function hills(z,cam,t){
 const [top,mid,light,far,shadow,near,accent]=z.colors;
 const grad=g.createLinearGradient(0,0,20,H);grad.addColorStop(0,top);grad.addColorStop(.63,mid);grad.addColorStop(1,top);
 rect(0,0,W,H,grad); const sx=680-Math.sin(cam.x*.0009)*96, sy=z.theme==='ward'?170:128;
 glow(sx,sy,325,light+'76');glow(sx,sy,140,light+'7d');
 if(z.theme==='gate'||z.theme==='bell') {
  ellipse(sx,sy,55,55,accent+'ad');ellipse(sx+3,sy-3,54,54,light+'1a');
  for(let a=0;a<10;a++)ellipse(sx+38*hash(a),sy+(hash(a+45)-.5)*77,7+hash(a+11)*9,2,top+'24',-.12);
 }
 for(let layer=0;layer<2;layer++){
 const k=layer?.19:.085, step=154-layer*14, offset=cam.x*k;
 const y=layer?245:197;
 for(let i=Math.floor(offset/step)-1;i<Math.ceil((offset+W)/step)+1;i++){
  const x=i*step-offset,h=55+hash(i+layer*500)*165, f=layer?shadow:far;
  if(z.theme==='ward'||z.theme==='forge'||z.theme==='bell') {
   const tall=y-h*.56+(cam.y*.075)*(1+layer);
   if(z.theme==='ward'){
    // Low flood arches and fractured spans, not the same roofline as the mountain.
    rect(x,tall+112,step+6,330,f);
    arch(x+10,tall+136,step*.82,338,layer?far:mid);
    arch(x+22,tall+153,step*.63,330,layer?near+'ca':shadow+'81');
    rect(x,tall+109,step+8,5,light+'35');
    if(i%3===0){rect(x+11,tall+41,38,69,f);arch(x+20,tall+60,15,29,light+'44');}
    if(i%2)line(light+'2e',2,()=>{g.moveTo(x,tall+115);g.lineTo(x+step*.25,tall+120);g.lineTo(x+step*.79,tall+115)});
   }else if(z.theme==='forge'){
    const chimney=x+step*.26;
    shape(f,[[x-10,H],[x,tall+103],[chimney,tall+103],[chimney+8,tall-37],[chimney+26,tall-42],[chimney+32,tall+102],[x+step*.52,tall+102],[x+step*.67,tall+73],[x+step*.89,tall+110],[x+step,H]]);
    rect(chimney+5,tall-44,23,6,f);rect(x+step*.56,tall+155,step*.24,21,accent+'40');
    rect(x+step*.56,tall+151,step*.24,5,accent+'65');bell(x+step*.87,tall+89,step*.32,f,accent+'56',t);
   }else{
    const w=step*.57;
    tower(x,tall,w,h+290,f,light+(layer?'35':'24'),i);
    rect(x-w*.06,tall+w*.51,w*1.08,6,f);
    if(i%2){arch(x+w*.22,tall+57,w*.56,100,layer?light+'54':mid);line(light+'59',1,()=>{g.moveTo(x+w*.5,tall+78);g.lineTo(x+w*.5,tall+165)});}
    arch(x+step*.52,tall+100,step*.68,305,f);
   }
  } else {
   if(z.theme==='well'){
    g.fillStyle=f;g.beginPath();g.moveTo(x-15,H);g.bezierCurveTo(x+21,y+58,x-12,y-119,x+33,y-116-h*.25);
    g.bezierCurveTo(x+46,y-38,x+29,y+40,x+105,H);g.closePath();g.fill();
    line(light+'24',2,()=>{g.moveTo(x+23,H);g.quadraticCurveTo(x+34,y+54,x+36,y-79)});
    if(i%3===0)arch(x+step*.45,y-15,step*.56,240,f);
   }else{
    const a=hash(i+20);
    shape(f,[[x-16,H],[x-8,y-h*.15],[x+step*.17,y-h*(.24+a*.38)],[x+step*.31,y-h*.58],[x+step*(.39+a*.22),y-h*.90],[x+step*.59,y-h*(.48+a*.09)],[x+step*.77,y-h*.60],[x+step,y-h*.23],[x+step+21,H]]);
    if(layer&&i%3===0)tower(x+step*.1,y-h*.23,step*.31,h+220,f,light+'33',i);
   }
  }
 }
 }
 const ground=455-cam.y*.16;
 const haze=g.createLinearGradient(0,340,0,H);haze.addColorStop(0,'transparent');haze.addColorStop(.60,light+'26');haze.addColorStop(1,top+'ea');
 rect(0,310,W,230,haze);
 if(z.theme==='ward'){
  const water=430+Math.sin(t*.7)*7-cam.y*.045;
  const f=g.createLinearGradient(0,water,0,H);f.addColorStop(0,light+'42');f.addColorStop(1,top+'f0');rect(0,water,W,H-water,f);
  for(let i=0;i<32;i++){const x=((hash(i)*1150-cam.x*.13+t*8)%1150+1150)%1150-64;rect(x,water+(H-water)*hash(i+2),16+hash(i+66)*91,1,accent+'25')}
 }
 for(let i=0;i<56;i++){const x=((hash(i+100)*1100-cam.x*.28+t*(i%3+2))%1100+1100)%1100-30,y=((hash(i)*H-t*(i%3+1)*2)%H+H)%H,r=.55+hash(i+5)*1.6;
  ellipse(x,y,r,r,accent+(i%4===0?'89':'39'))}
 // Near-side recessed arches and suspended chains form a separate depth plane.
 const span=405, sc=cam.x*.58;
 for(let i=Math.floor(sc/span)-1;i<Math.ceil((sc+W)/span)+1;i++){
  const x=i*span-sc;
  if(z.theme==='gate'||z.theme==='well'){
   g.globalAlpha=.48;vines(x+30,ground+90,185+hash(i)*165,top,11,i%2?1:-1);
   vines(x+45,ground+80,124+hash(i+9)*138,shadow,10,i%3?1:-1);g.globalAlpha=1;
   if(z.theme==='well')for(let j=0;j<5;j++){const yy=160+hash(i*13+j)*280, xx=x+hash(i*3+j+45)*110;glow(xx,yy,24,accent+'40');ellipse(xx,yy,3,6,accent+'b8',.6)}
  }else{
   g.globalAlpha=.59;
   line(near,4,()=>{g.moveTo(x+10,-15);g.quadraticCurveTo(x+75,208-cam.y*.22,x+205,21)});
   for(let j=0;j<9;j++)ellipse(x+205+j*1.25,30+j*12,2.2,4,near,.25);
   if(z.theme==='forge'||z.theme==='bell')bell(x+249,120+38*hash(i)-cam.y*.21,58,z.theme==='bell'?near:shadow,accent+'6a',t);
   g.globalAlpha=1;
  }
 }
 if(z.theme==='bell'){const x=545-cam.x*.036%312;glow(x,214,206,accent+'50');bell(x,195,125,near+'d9',accent+'89',t)}
}
function slab(p,z,cx,cy){
 const x=p.x-cx,y=p.y-cy,w=p.w, d=p.route?98:38, c=z.colors;
 if(x+w<-20||x>W+22||y>H+12||y+d<0)return;
 shape('#0c111d',[[x-1,y+4],[x+w+5,y+4],[x+w+7,y+d+9],[x+16,y+d+12]]);
 const f=g.createLinearGradient(0,y,0,y+d);f.addColorStop(0,c[4]);f.addColorStop(1,'#101423');
 shape(f,[[x,y],[x+w,y],[x+w+9,y+22],[x+w-8,y+d-11],[x+w*.67,y+d+1],[x+w*.36,y+d-8],[x+17,y+d+6],[x-4,y+20]]);
 const idx=Math.floor(p.x/19), step=p.route?39:32;
 for(let j=0;j<w/step;j++){
  const xx=x+j*step, id=idx+j, h=16+hash(id)*28;
  const w0=step-4-hash(id+25)*7;
  shape(j%2?c[5]+'d6':c[3]+'8e',[[xx+2,y+5],[xx+w0,y+3+hash(id+15)*5],[xx+w0-5,y+h*.6],[xx+w0*.61,y+h],[xx+3+hash(id+2)*7,y+h*.97]]);
  line('#abb1a827',1,()=>{g.moveTo(xx+5,y+9);g.lineTo(xx+w0-4,y+7);g.lineTo(xx+w0-8,y+h*.57)});
  if(j%3===2)line('#d0d8c327',1,()=>{g.moveTo(xx+10,y+h+14);g.lineTo(xx+26,y+h+10);g.lineTo(xx+32,y+h+11)});
  if(p.route&&j%3===1&&j*step<w-25){line('#090e1a94',1.2,()=>{g.moveTo(xx+17,y+21);g.lineTo(xx+28,y+35);g.lineTo(xx+8,y+58);g.lineTo(xx+13,y+80)});}
  if(hash(id+400)>.73 && j*step<w-30)vines(xx+8,y+1,19+hash(id)*28,c[z.theme==='well'?2:4],5,j%2?1:-1);
 }
 line(c[2],2,()=>{g.moveTo(x,y+1);g.lineTo(x+14,y-1);g.lineTo(x+w*.40,y+.8);g.lineTo(x+w*.78,y-.4);g.lineTo(x+w,y+1)});
}
function actor(x,y,v,t,enemy=false,kind='mite',wind=0,flash=false){
 const big=kind==='warden'?1.65:1, walk=Math.min(1,Math.abs(v)/100), step=Math.sin(t*(enemy?11:19))*7*walk, h=enemy?16:19;
 g.save();g.translate(x,y);g.scale(big*(v<-.1?-1:1),big);
 ellipse(0,1,19,3.6,'#080a14a1');
 const tint=enemy?'#612f40':'#376f78', glowc=enemy?'#f5bc9c':'#eff5d9', mask=enemy?'#c9927d':'#d4d1be';
 if(kind==='mite'&&enemy){
  for(let j=0;j<3;j++)line('#211925',2.5,()=>{g.moveTo(-8+j*8,-10);g.lineTo(-13+j*11,-8+step*.34);g.lineTo(-17+j*14,-1)});
  ellipse(-4,-10,17,11,'#312136',-.18);ellipse(-6,-13,14,7,'#714359',-.28);ellipse(9,-9,6,6,'#463039');ellipse(12,-10,1.7,1.4,'#ffd4a2');
  g.restore();return;
 }
 if(kind==='moth'){
  for(const dir of [-1,1]) {
   g.save();g.scale(dir,1);
   g.fillStyle='#aa819db1';g.beginPath();g.moveTo(0,-20);
   g.quadraticCurveTo(19,-48+Math.sin(t*26)*10,34,-24);g.quadraticCurveTo(19,-10,8,-13);g.closePath();g.fill();
   line('#e4b8d074',1.3,()=>{g.moveTo(5,-19);g.quadraticCurveTo(13,-23,25,-27)});
   g.restore();
  }
  ellipse(0,-18,6,12,'#52405a');ellipse(2,-25,4,4,'#e7bf9a');g.restore();return;
 }
 line('#121520',4,()=>{g.moveTo(-6,-10);g.lineTo(-7+step,-1);g.moveTo(6,-10);g.lineTo(7-step,-.5)});
 g.fillStyle=tint;g.beginPath();g.moveTo(-11,-27);g.quadraticCurveTo(-12,-12,-22-walk*8,-2);
 g.quadraticCurveTo(-7,-5,-3,-10);g.quadraticCurveTo(6,-4,12,-2);g.quadraticCurveTo(10,-14,10,-24);g.closePath();g.fill();
 line('#bad9b76b',1.1,()=>{g.moveTo(-10,-23);g.quadraticCurveTo(-9,-13,-16-walk*6,-7)});
 g.save();g.translate(0,Math.sin(t*walk*15)*1.35);
 if(kind==='warden'){
  g.fillStyle=flash?'#fff0bd':'#ac7b5e';g.beginPath();g.moveTo(-17,-22);g.bezierCurveTo(-10,-25,-14,-47,0,-48);g.bezierCurveTo(14,-47,9,-29,17,-22);g.closePath();g.fill();
  line('#e5b98b',1.3,()=>{g.moveTo(-17,-24);g.lineTo(16,-24)});
  rect(-7,-32,13,3,'#312033');rect(-3,-32,5,1.5,'#ffc49a');
  line('#e6b588',3,()=>{g.moveTo(10,-12);g.lineTo(23,-32-wind*10)});
  ellipse(24,-35-wind*10,5,9,'#675347',.6);
 }else{
  g.fillStyle=flash?'#fff0bd':mask;g.beginPath();g.moveTo(-8,-24);
  g.bezierCurveTo(-19,-33,-10,-44,2,-43);
  g.quadraticCurveTo(16,-39,13,-25);g.quadraticCurveTo(6,-17,-2,-20);g.closePath();g.fill();
  shape('#192333',[[-6,-31],[11,-32],[9,-25],[2,-24],[-5,-26]]);
  rect(3,-29,5,1.45,glowc);
  if(enemy){
   line('#e6ae88',2.6,()=>{g.moveTo(8,-17);g.lineTo(28,-26-wind*13)});
   ellipse(-8,-14,7,10,'#4f3847');
  }else{
   line('#efbf8b',2.2,()=>{g.moveTo(-7,-23);g.quadraticCurveTo(-13,-19,-25-walk*10,-19+Math.sin(t*9)*3)});
   line('#e5d9bb',2.5,()=>{g.moveTo(9,-16);g.lineTo(23,-14+Math.sin(t*3)*3)});
   rect(12,-17,3,7,'#a58a60');
  }
 }
 g.restore();g.restore();
}
function marker(o,type,active,t,c,cx,cy){
 const x=o.x-cx,y=o.y-cy;if(x<-100||x>W+100||y<-110||y>H+140)return;
 if(type==='bench'){
  rect(x-26,y-10,52,6,'#875a46');rect(x-20,y-9,4,9,'#502f2e');rect(x+16,y-9,4,9,'#502f2e');
  line(c[2],1.4,()=>{g.moveTo(x-25,y-10);g.lineTo(x+25,y-10)});
  rect(x+23,y-61,2,62,'#313743');glow(x+23,y-60,58,active?'#fbdc8755':'#fbdc8732');ellipse(x+23,y-60,3.2,6,'#f3ca84');
 } else if(type==='exit'){
  arch(x-50,y-135,100,135,'#9b9585',6);
  arch(x-40,y-124,80,124,active?'#504740':'#181b26');
  if(active)glow(x,y-54,105,'#e6bd8668');
  for(let i=-3;i<4;i++)rect(x+i*10-1,y-76,2,76,active?'#ffca8160':'#6e778069');
 } else {
  const yy=y-28+Math.sin(t*3.5+x)*4,key=type==='seal',col=active?'#8b9473':key?'#fbd8a4':'#c4e6db';
  if(!active)glow(x,yy,49,key?'#ecb2644d':'#a1eedf52');
  shape(col,[[x,yy-10],[x+8,yy],[x,yy+10],[x-8,yy]]);
  line('#282934',1,()=>{g.moveTo(x,yy-7);g.lineTo(x,yy+7)});
  rect(x-9,y-3,18,3,'#767583');
 }
}
function paint(s){
 const {zone:z,cam,p,marks,foes,t,particles}=s;
 hills(z,cam,t);
 for(const q of marks.platforms)slab(q,z,cam.x,cam.y);
 for(const q of marks.benches)marker(q,'bench',s.bench===q.id,t,z.colors,cam.x,cam.y);
 for(const q of marks.seals)marker(q,'seal',s.seals.has(q.id),t,z.colors,cam.x,cam.y);
 for(const q of marks.echoes)marker(q,'echo',s.echoes.has(q.id),t,z.colors,cam.x,cam.y);
 marker(marks.exit,'exit',s.seals.size===2&&!foes.some(e=>e.kind==='warden'&&e.hp>0),t,z.colors,cam.x,cam.y);
 for(const e of foes){
  if(e.hp<=0||e.x<cam.x-92||e.x>cam.x+W+92)continue;
  const x=e.x-cam.x,y=e.y-cam.y;
  if(e.state==='tell')glow(x,y-22,76,'#fb956763');
  actor(x,y,e.face*(8+Math.abs(e.vx)),t,true,e.kind,e.state==='tell'?1:0,e.flash>0);
  if(e.kind==='warden'){rect(x-46,y-84,92,3,'#7f5b61');rect(x-46,y-84,92*e.hp/e.max,3,'#ffd1a1')}
 }
 if(!p.inv||p.inv>2||Math.floor(p.inv*15)%2===0)actor(p.x-cam.x,p.y-cam.y,p.face*Math.max(.3,Math.abs(p.vx)),t);
 if(p.swing>0){
  const x=p.x-cam.x,y=p.y-cam.y, a=1-p.swing/.22;
  g.save();g.translate(x,y-20);g.scale(p.face,1);g.globalAlpha=(1-a)*.75;
  line('#f8e2b7',4+8*(1-a),()=>{g.ellipse(11,2,56,29,-.35,-1.28+a,1.05+a)});
  g.restore();
 }
 for(const o of particles){g.globalAlpha=clamp(o.life*3,0,1);ellipse(o.x-cam.x,o.y-cam.y,o.r,o.r,o.c)}g.globalAlpha=1;
 // The silhouette on the lens plane moves faster than the playable floor.
 for(let i=Math.floor(cam.x*1.25/392)-1;i<Math.ceil((cam.x*1.25+W)/392)+1;i++){
  const x=i*392-cam.x*1.25,y=H+33;
  g.globalAlpha=.88;vines(x,y,88+hash(i)*58,'#0a111b',8,i%2?1:-1);
  vines(x+8,y,65+hash(i+86)*54,'#101b27',8,-1);g.globalAlpha=1;
 }
 const f=g.createRadialGradient(W*.52,H*.51,192,W*.5,H*.51,W*.62);
 f.addColorStop(0,'#090a1300');f.addColorStop(1,'#080b17ba');g.fillStyle=f;g.fillRect(0,0,W,H);
 g.globalAlpha=.22;if(grain){g.fillStyle=grain;g.fillRect(0,0,W,H)}g.globalAlpha=1;
}
window.BellPaint=paint;
})();
