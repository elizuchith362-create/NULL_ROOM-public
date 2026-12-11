(() => {
'use strict';
const m=window.BellMap, $=id=>document.getElementById(id), W=960,H=540;
const labels={
 echo:{gate:'高台上还系着一截旧布。布背面已经被风磨白了。',water:'石头下面有一道刻痕，水涨到过这个位置。',flower:'井壁渗水。白花总是朝光最弱的地方开。'},
 intro:'风从断裂的城门穿过，摇响了听不见的钟。',
 ending:'你逐渐看见了那邪恶源头所居之处，继续，杀死或绕开那些怪物以求接着前进。',
 title:'蚀钟庭', retry:'从歇脚台再出发', died:'余响归寂',
 openBench:'歇息', readEcho:'查看遗痕', touchSeal:'取下铜印', openGate:'推开钟庭大门'
};
const K=window.nullRoomTextStorageKey?.('nullroom_bell_v1')??'nullroom_bell_v1';
const read=()=>{try{return JSON.parse(localStorage.getItem(K)||'null')||{}}catch{return {}}};
const keys=()=>({left:false,right:false,jump:false,dash:false,attack:false,interact:false});
let data=read(), bench=m.benches.some(b=>b.id===data.bench)?data.bench:null;
let seals=new Set((Array.isArray(data.seals)?data.seals:[]).filter(x=>m.seals.some(q=>q.id===x)));
let echoes=new Set((Array.isArray(data.echoes)?data.echoes:[]).filter(x=>m.echoes.some(q=>q.id===x)));
let wonBefore=!!data.complete, wardenDown=!!data.warden, phase='title', embedded=window.parent!==window;
let active=!embedded, time=0, noteUntil=0, bannerUntil=0, hints=null;
let held=keys(), tap=keys(), particles=[], foes=[], currentZone=0;
let p={}, cam={x:0,y:0}, pointers=new Map(), fxCool=0, ctx, output, hum, mute=false;
const now=()=>performance.now()*.001;
const cap=(v,a,b)=>Math.min(b,Math.max(a,v));
const ground=(x,y)=>m.platforms.find(a=>a.y===y&&x>=a.x&&x<=a.x+a.w);
const save=()=>{try{localStorage.setItem(K,JSON.stringify({bench,seals:[...seals],echoes:[...echoes],warden:wardenDown,complete:wonBefore}))}catch{}};
const post=(type,data={})=>{if(embedded)window.parent.postMessage({type,...data},location.origin)};
const safeText=(node,s)=>{if(node.textContent!==s)node.textContent=s};
function tone(f,len=.13,volume=.08,kind='triangle',to=f){
 if(mute||!active)return;
 try{
  if(!ctx){
   ctx=new AudioContext();output=ctx.createGain();output.gain.value=.55;output.connect(ctx.destination);
   const a=ctx.createOscillator(), b=ctx.createGain();a.type='sine';a.frequency.value=48;b.gain.value=.022;a.connect(b);b.connect(output);a.start();hum=b;
  }
  if(ctx.state==='suspended')ctx.resume().catch(()=>{});
  const o=ctx.createOscillator(), v=ctx.createGain(), t=ctx.currentTime;
  o.type=kind;o.frequency.setValueAtTime(f,t);o.frequency.exponentialRampToValueAtTime(Math.max(20,to),t+len);
  v.gain.setValueAtTime(.0001,t);v.gain.exponentialRampToValueAtTime(volume,t+.013);
  v.gain.exponentialRampToValueAtTime(.0001,t+len);o.connect(v);v.connect(output);o.start(t);o.stop(t+len+.02);
 }catch{}
}
function sound(){
 if(output){output.gain.setTargetAtTime(active&&!mute?.55:0,ctx.currentTime,.025);
   if(active&&!mute&&ctx.state==='suspended')ctx.resume().catch(()=>{});
 }
 $('sound').setAttribute('aria-pressed',String(mute));
 $('sound').textContent=mute?'♪̸':'♫';
}
try{mute=localStorage.getItem('nullroom_bell_mute')==='1'}catch{}
$('sound').onclick=()=>{mute=!mute;try{localStorage.setItem('nullroom_bell_mute',+mute)}catch{}sound();if(!mute)tone(298,.15,.08,'sine',235)};
sound();
function announce(s,d=3.1){safeText($('note'),s);noteUntil=time+d;$('note').hidden=false}
function stars(x,y,col,count=9){
 for(let i=0;i<count;i++){const a=Math.random()*Math.PI*2,v=24+Math.random()*176;
  particles.push({x,y,vx:Math.cos(a)*v,vy:Math.sin(a)*v-22,r:1+2*Math.random(),c:col,life:.24+Math.random()*.45})}
}
function zoneFor(x){
 let z=0;for(let i=1;i<m.zones.length;i++)if(x>=m.zones[i].x)z=i;return z;
}
function setZone(z, show=true){
 currentZone=z;const s=m.zones[z];safeText($('zone'),s.name);safeText($('tag'),s.tag);safeText($('bannerTitle'),s.name);
 if(show){bannerUntil=time+3.15;$('banner').hidden=false;announce(s.desc)}
 if(hum)hum.gain.setTargetAtTime([.022,.028,.035,.017,.027][z],ctx.currentTime,.5);
}
function lights(){
 $('hearts').innerHTML=Array.from({length:5},(_,i)=>i<p.hp?'<b></b>':'<b class="lost"></b>').join('');
 safeText($('seals'),'铜印 '+seals.size+' / 2　·　遗痕 '+echoes.size+' / 3');
}
function spawnPlayer(full=true){
 const start=m.benches.find(q=>q.id===bench)||m.spawn;
 const hp=full?5:Math.max(1,p.hp);
 p={x:start.x,y:start.y,vx:0,vy:0,on:true,ground:ground(start.x,start.y),face:1,hp,inv:1.05,lock:0,swing:0,attackCool:0,dash:0,dashCool:0,dashAvail:true,coyote:.1,buffer:0,hit:new Set()};
 cam={x:cap(p.x-W*.38,0,m.width-W),y:cap(p.y-H*.73,-130,310)};
 setZone(zoneFor(p.x),phase==='play');lights();
}
function resetFoes(){
 foes=m.enemies.map(e=>{
  const floor=ground(e.x,e.y), hp=e.kind==='warden'?10:e.kind==='sentry'?3:2;
  return {...e,base:e.x,baseY:e.y,floor,max:hp,hp:e.kind==='warden'&&wardenDown?0:hp,dir:-1,face:-1,vx:0,timer:0,state:'walk',flash:0,phase:e.x*.012};
 });
}
function showPanel(main,sub,label){
 safeText($('panelTitle'),main);safeText($('panelSub'),sub);
 $('start').replaceChildren(document.createTextNode(label+' '),Object.assign(document.createElement('span'),{textContent:'›'}));
 $('panel').hidden=false;
}
function showRun(on){
 $('hud').hidden=!on;document.querySelectorAll('.controls').forEach(n=>n.hidden=!on);
 if(!on){$('hint').hidden=true;$('banner').hidden=true;$('note').hidden=true}
}
function enter(){
 if(phase==='won'){
  if(embedded){post('nullroom-return-to-room');return}
  phase='title';showPanel(labels.title,'这次旅程已记录。可以从山门重新游玩。','重新探索');return;
 }
 if(phase==='title'&&wonBefore){
  bench=null;wardenDown=false;seals.clear();echoes.clear();save();
 }
 phase='play';held=keys();tap=keys();resetFoes();
 $('panel').hidden=true;showRun(true);spawnPlayer();
 tone(269,.33,.12,'sine',180);
 if(!bench)announce('右行探路。跳跃可短按或长按，冲刺能跨越更远的断口。',4.4);
}
$('start').onclick=enter;
function press(k,state){
 if(state&&!held[k])tap[k]=true;
 if(!state&&k==='jump'&&p.vy<-220)p.vy=-220;
 held[k]=state;
}
const kb={ArrowLeft:'left',KeyA:'left',ArrowRight:'right',KeyD:'right',Space:'jump',KeyW:'jump',KeyJ:'attack',KeyZ:'attack',KeyK:'dash',KeyX:'dash',KeyE:'interact',ArrowUp:'interact'};
document.addEventListener('keydown',e=>{
 if(e.code==='Enter'&&phase!=='play'&&document.activeElement!==$('start')){enter();return}
 const k=kb[e.code];if(k&&phase==='play'){e.preventDefault();press(k,true)}
});
document.addEventListener('keyup',e=>{if(kb[e.code])press(kb[e.code],false)});
for(const b of document.querySelectorAll('button[data-action]')){
 const k=b.dataset.action;
 b.addEventListener('pointerdown',e=>{e.preventDefault();pointers.set(e.pointerId,k);b.setPointerCapture(e.pointerId);b.classList.add('pressed');press(k,true)});
 for(const key of ['pointerup','pointercancel','lostpointercapture'])b.addEventListener(key,e=>{if(pointers.get(e.pointerId)!==k)return;pointers.delete(e.pointerId);if(![...pointers.values()].includes(k)){b.classList.remove('pressed');press(k,false)}});
}
if(navigator.maxTouchPoints>0)document.body.classList.add('touch');
if(embedded)document.body.classList.add('embedded');
const stick=$('stick'), thumb=$('thumb');
let stickId=null;
const setMoveMode=mode=>document.body.classList.toggle('joystick',mode==='joystick');
try{setMoveMode(localStorage.getItem('nullroom_move_mode'))}catch{}
function stickMove(e){
 if(stickId!==e.pointerId)return;
 const r=stick.getBoundingClientRect(),dx=cap((e.clientX-r.x-r.width/2)/(r.width*.36),-1,1);
 thumb.style.transform='translateX('+(dx*54)+'%)';
 press('left',dx<-.24);press('right',dx>.24);
}
stick.addEventListener('pointerdown',e=>{e.preventDefault();stickId=e.pointerId;stick.setPointerCapture(e.pointerId);stickMove(e)});
stick.addEventListener('pointermove',stickMove);
for(const k of ['pointerup','pointercancel','lostpointercapture'])stick.addEventListener(k,e=>{if(e.pointerId!==stickId)return;stickId=null;thumb.style.transform='';press('left',false);press('right',false)});
const release=()=>{held=keys();tap=keys();pointers.clear();stickId=null;thumb.style.transform='';document.querySelectorAll('.pressed').forEach(e=>e.classList.remove('pressed'))};
window.addEventListener('blur',release);
window.addEventListener('message',e=>{
 if(!embedded||e.source!==window.parent||e.origin!==location.origin||e.data?.type!=='nullroom-game-active')return;
 active=!!e.data.active;
 if(!active){
  release();
  if(phase==='won'){phase='title';showPanel(labels.title,'上一趟旅程已完成。','重新探索');}
 }else if(e.data.moveMode)setMoveMode(e.data.moveMode);
 sound();
});
function hurt(origin){
 if(p.inv>0||phase!=='play')return;
 p.hp--;p.inv=1.14;p.lock=.17;p.vy=-226;p.vx=p.x>=origin?230:-230;
 stars(p.x,p.y-24,'#f2a79e',15);tone(164,.24,.14,'triangle',51);lights();
 if(p.hp<=0)die();
}
function die(){
 phase='dead';release();showRun(false);showPanel(labels.died,'歇脚台会保留已拿到的铜印和遗痕。',labels.retry);
}
function attack(){
 if(p.attackCool>0)return;
 p.attackCool=.28;p.swing=.22;p.hit.clear();
 tone(238,.115,.075,'triangle',102);
}
function resolveSwing(){
 if(p.swing<=0)return;
 for(const e of foes){
  if(e.hp<=0||p.hit.has(e)||Math.abs(e.y-p.y)>52)continue;
  const dx=(e.x-p.x)*p.face;
  if(dx<-12||dx>(e.kind==='warden'?83:76))continue;
  p.hit.add(e);e.hp--;e.flash=.15;
  if(e.state==='tell'&&e.kind!=='warden'){e.state='stagger';e.timer=.24}
  stars(e.x,e.y-25,e.hp===0?'#e1b7a3':'#edcdaa',e.hp===0?19:8);
  tone(e.hp===0?278:101,.16,.10,'triangle',80);
  if(e.kind==='warden'&&e.hp<=0){wardenDown=true;save();announce('守门者倒下了。钟庭大门就在右侧。',4)}
 }
}
function enemies(dt){
 for(const e of foes){
  if(e.hp<=0||Math.abs(e.x-p.x)>740)continue;
  const dx=p.x-e.x, near=Math.abs(dx)<(e.kind==='warden'?350:170)&&Math.abs(p.y-e.y)<95;
  const min=e.floor.x+20,max=e.floor.x+e.floor.w-16, w=e.kind==='warden';
  e.flash=Math.max(0,e.flash-dt);e.timer-=dt;e.vx=0;
  if(e.state==='tell'&&e.timer<=0){
   e.state='rush';e.timer=w?.45:.27;tone(w?95:135,.25,.075,'triangle',40);
  }else if(e.state==='rush'&&e.timer<=0){e.state='recover';e.timer=w?.74:.38}
  else if((e.state==='recover'||e.state==='stagger')&&e.timer<=0)e.state='walk';
  if(e.state==='walk'){
   if(!near&&(e.x<=Math.max(min,e.base-96)+1||e.x>=Math.min(max,e.base+112)-1))e.dir=-e.dir;
   if(near)e.dir=Math.sign(dx)||e.dir;
   e.face=e.dir;e.vx=e.dir*(near?e.kind==='moth'?122:w?85:97:w?35:39);
   if(near&&Math.abs(dx)<(w?160:e.kind==='sentry'?105:53)){e.state='tell';e.timer=w?.56:.34;e.vx=0}
  }else if(e.state==='rush')e.vx=e.face*(w?372:e.kind==='moth'?290:235);
  e.x=cap(e.x+e.vx*dt,min,max);
  e.y=e.baseY-(e.kind==='moth'?24+Math.sin(time*4+e.phase)*19:0);
  if(Math.abs(p.x-e.x)<(w?43:24)&&Math.abs(p.y-e.y)<(w?65:40)&&e.state!=='stagger') hurt(e.x);
 }
}
function interaction(){
 let best=null, near=75;
 const items=[
  ...m.benches.map(o=>[o,'bench',labels.openBench]),...m.echoes.filter(o=>!echoes.has(o.id)).map(o=>[o,'echo',labels.readEcho]),
  ...m.seals.filter(o=>!seals.has(o.id)).map(o=>[o,'seal',labels.touchSeal]),[m.exit,'exit',labels.openGate]
 ];
 for(const [o,kind,label] of items) {
  if(Math.abs(p.y-o.y)>51) continue;
  const d=Math.abs(p.x-o.x);if(d<near){best={o,kind,label};near=d}
 }
 if(!best){hints=null;$('hint').hidden=true;document.querySelector('[data-action=interact]').classList.remove('near');return}
 if(hints!==best.kind||$('hint').textContent!==best.label){hints=best.kind;safeText($('hint'),best.label)}
 $('hint').hidden=false;document.querySelector('[data-action=interact]').classList.add('near');
 if(!tap.interact)return;
 const {o,kind}=best;
 if(kind==='bench'){bench=o.id;p.hp=5;lights();save();announce('已歇息。这里是下一次重试的起点。');tone(432,.32,.10,'sine',346);return}
 if(kind==='echo'){echoes.add(o.id);save();lights();announce(labels.echo[o.id],4.3);tone(576,.38,.10,'sine',378);return}
 if(kind==='seal'){seals.add(o.id);save();lights();announce('找到铜印 '+seals.size+' / 2');tone(595,.42,.13,'sine',470);return}
 if(seals.size<2){announce('门上还缺 '+(2-seals.size)+' 枚铜印。铸院的高台和铸院出口各有一枚。',4);return}
 if(!wardenDown){announce('钟下的守门者还没有倒下。');return}
 wonBefore=true;save();phase='won';release();showRun(false);tone(426,.43,.15,'sine',256);
 showPanel('蚀钟庭 · 完成',labels.ending,embedded?'回到房间':'返回封面');
 post('nullroom-bell-result',{result:'won',level:1});
}
function step(dt){
 time+=dt;
 if(phase!=='play'||!active)return;
 p.inv=Math.max(0,p.inv-dt);p.lock=Math.max(0,p.lock-dt);p.swing=Math.max(0,p.swing-dt);p.dashCool=Math.max(0,p.dashCool-dt);
 p.attackCool=Math.max(0,p.attackCool-dt);
 p.buffer=tap.jump?.12:Math.max(0,p.buffer-dt);
 p.coyote=p.on?.105:Math.max(0,p.coyote-dt);
 const d=+held.right-+held.left;
 if(d&&p.lock<=0&&p.dash<=0)p.face=d;
 if(tap.dash&&p.dashCool<=0&&p.dashAvail){
  p.dash=.158;p.dashCool=.46;p.dashAvail=false;p.inv=Math.max(p.inv,.15);stars(p.x,p.y-17,'#a9dcd2',11);tone(240,.20,.10,'triangle',68)
 }
 if(p.buffer>0&&p.coyote>0&&p.dash<=0){
  p.vy=held.jump?-530:-391;p.on=false;p.ground=null;p.coyote=0;p.buffer=0;
  stars(p.x,p.y-2,'#b1bcb7',6);tone(233,.15,.08,'sine',380)
 }
 if(tap.attack)attack();
 const old=p.y;let dash=p.dash>0;p.dash=Math.max(0,p.dash-dt);
 if(dash){p.vx=p.face*652;p.vy=13}
 else {if(p.lock<=0)p.vx+=(d*241-p.vx)*Math.min(dt*20,1);p.vy=Math.min(675,p.vy+1200*dt)}
 p.x=cap(p.x+p.vx*dt,10,m.width-22);p.y+=p.vy*dt;
 p.on=false;p.ground=null;
 let floor=null;
 if(p.vy>=0){
  for(const a of m.platforms)if(p.x+9>a.x&&p.x-9<a.x+a.w&&old<=a.y+.6&&p.y>=a.y&&(!floor||a.y<floor.y))floor=a;
 }
 if(floor){
  if(p.vy>210){stars(p.x,floor.y-1,'#abb2a7',6);tone(85,.09,.03,'triangle',42)}
  p.y=floor.y;p.vy=0;p.on=true;p.ground=floor;if(!dash)p.dashAvail=true;
 }
 if(p.y>1080){
  p.hp--;stars(p.x,p.y-15,'#e4af9c');tone(91,.33,.09,'triangle',36);
  if(p.hp<=0)die();else{spawnPlayer(false);announce('从最近的歇脚台回来。')};
 }
 if(phase!=='play')return;
 // A lifted upper seal is far above the normal corridor, and stays optional until the final gate.
 const z=zoneFor(p.x);if(z!==currentZone)setZone(z);
 enemies(dt);resolveSwing();if(phase==='play')interaction();
 if(p.on&&d&&fxCool<=0){stars(p.x,p.y-2,'#aaad9e',3);fxCool=.11}
 fxCool=Math.max(0,fxCool-dt);
 for(const o of particles){o.x+=o.vx*dt;o.y+=o.vy*dt;o.vy+=270*dt;o.life-=dt}
 particles=particles.filter(o=>o.life>0).slice(-140);
 cam.x+=(cap(p.x-W*.38,0,m.width-W)-cam.x)*Math.min(1,dt*6.1);
 cam.y+=(cap(p.y-H*.73,-130,310)-cam.y)*Math.min(1,dt*5.0);
 $('route').style.setProperty('--progress',(p.x/m.width*100).toFixed(1)+'%');
 $('note').hidden=time>noteUntil;$('banner').hidden=time>bannerUntil;
 tap=keys();
}
function render(){BellPaint({zone:m.zones[currentZone],cam,p,foes,marks:m,t:time,particles,bench,seals,echoes})}
resetFoes();spawnPlayer();showRun(false);
if(bench&&!wonBefore)showPanel(labels.title,'沿上次歇脚的地方继续走。','继续探索');
if(wonBefore)showPanel(labels.title,'上一趟旅程已完成。','重新探索');
let last=now(), acc=0,nextDraw=0,debug=false;
const mobile=navigator.maxTouchPoints>0;
function frame(){
 const t=now();acc+=Math.min(.12,Math.max(0,t-last));last=t;
 if(!debug){while(acc>=1/120){step(1/120);acc-=1/120}}
 else acc=0;
 if(t>=nextDraw){render();nextDraw=t+(mobile?.026:.014)}
 requestAnimationFrame(frame);
}
requestAnimationFrame(frame);
if(new URLSearchParams(location.search).get('autotest')==='1'){
 window.BellTest={
  pause(){debug=true},
  tick(n=1,draw=true){for(let i=0;i<n;i++)step(1/120);if(draw)render()},
  protect(){p.inv=120},
  to(x,y){Object.assign(p,{x,y,vy:0,vx:0,on:true,inv:40,ground:ground(x,y)});cam={x:cap(x-W*.38,0,m.width-W),y:cap(y-H*.73,-130,310)};setZone(zoneFor(x),false);render()},
  damage(n=1){for(let i=0;i<n;i++){p.inv=0;hurt(p.x-1)}},
  state(){return {phase,x:p.x,y:p.y,on:p.on,hp:p.hp,bench,active,seals:[...seals],echoes:[...echoes],warden:wardenDown,foes:foes.map(a=>({x:a.x,y:a.y,hp:a.hp,kind:a.kind,state:a.state})),zone:currentZone,hint:$('hint').hidden?'':$('hint').textContent}}
 };
}
})();
