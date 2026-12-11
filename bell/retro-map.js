/* The classic DARK RUINS renderer and movement consume this new Chapter 1 map. */
(function(root){
'use strict';
const zones=[
 {id:'gate',x:0,name:'风蚀山门',palette:['#0b0d16','#191c2a','#252632','#322b3b','#62515a']},
 {id:'ward',x:555,name:'沉钟下城',palette:['#0a1119','#17242e','#223341','#2f3e49','#50616b']},
 {id:'forge',x:1106,name:'悬索铸院',palette:['#150e18','#271b27','#382638','#473043','#6d5053']},
 {id:'well',x:1741,name:'白花井',palette:['#100e1a','#201b30','#312943','#41374d','#645775']},
 {id:'bell',x:2318,name:'蚀钟庭',palette:['#100e18','#221c29','#342a35','#493943','#715957']}
];
const groundRows=[[0,296],[318,220],[555,205],[784,298],[1106,344],[1473,245],[1741,252],[2015,280],[2318,247],[2588,292]];
const ledges=[
 [128,132,44],[192,116,57],[248,134,57],[366,131,64],[443,115,59],
 [622,130,60],[722,120,73],[821,130,58],[890,109,51],[948,96,55],[1008,127,56],
 [1204,130,68],[1271,110,50],[1338,92,66],[1409,112,60],[1510,131,59],[1581,116,64],[1651,134,68],
 [1810,131,66],[1872,112,55],[1941,95,65],[2023,119,58],[2080,101,59],[2142,81,54],[2210,105,71],
 [2403,128,70],[2486,111,60],[2547,135,60],[2647,128,64],[2733,116,58]
];
const platforms=[...groundRows.map(([x,w])=>({x,y:151,w,h:40,ground:true})),...ledges.map(([x,y,w])=>({x,y,w,h:7,ground:false}))];
const pits=groundRows.slice(1).map(([x],i)=>({x:groundRows[i][0]+groundRows[i][1],w:x-groundRows[i][0]-groundRows[i][1]}));
const hazards=[254,466,731,1027,1214,1417,1678,1951,2150,2458,2624,2751].map(x=>({x,w:14}));
const enemies=[
 [155,132,2],[397,131,2],[580,151,2],[664,130,2],[903,109,2],[974,151,3],[1173,151,2],
 [1300,110,3],[1370,151,2],[1545,131,2],[1627,151,2],[1855,151,3],[1972,95,2],
 [2102,101,2],[2240,151,3],[2399,151,2],[2500,111,2],[2607,151,2],[2695,128,3],[2767,151,3]
].map(([x,y,hp],i)=>{
 const platformIndex=platforms.findIndex(p=>p.y===y&&x>=p.x&&x+13<=p.x+p.w), floor=platforms[platformIndex];
 const range=Math.max(0,Math.min(12,x-floor.x,floor.x+floor.w-x-13));
 return {x,y:y-17,w:12,h:17,hp,dir:i%2?1:-1,base:x,range,platformIndex,vy:0,alive:true,hit:0,stunTimer:0};
});
const benches=[{id:'ward',x:812,y:151},{id:'forge',x:1494,y:151},{id:'well',x:1770,y:151},{id:'bell',x:2340,y:151}];
const echoes=[
 {id:'gate',x:216,y:116,text:'断墙背面留着一道刮痕，刚好能伸手摸到。'},
 {id:'water',x:969,y:96,text:'这枚旧铃半埋在石缝里。摇起来，里面只有水声。'},
 {id:'flower',x:2172,y:81,text:'石阶上的白花朝着井底开。'}
];
const map={width:2880,zones,platforms,pits,hazards,enemies,benches,echoes,exit:{x:2824,y:111,w:18,h:40}};
const zoneAt=x=>zones.reduce((a,z)=>x>=z.x?z:a,zones[0]);
const mod=(x,n)=>(x%n+n)%n;
const rnd=n=>{const a=Math.sin(n*95.73+.91)*4389.31;return a-Math.floor(a)};
function paintBg(ctx,cam,tick,zone,rect){
 const [bg,far,stone,edge,glow]=zone.palette, W=320,H=180;
 rect(0,0,W,H,bg);
 for(let j=0;j<8;j++){const y=57+j*13;ctx.globalAlpha=(j+1)*.018;rect(0,y,W,14,glow)}ctx.globalAlpha=1;
 const moon=246-mod(cam*.042,160);
 const dustPhase=zone.id==='forge'?1.2:.28;
 if(zone.id==='gate'||zone.id==='bell'){
  for(let dy=-13;dy<=13;dy++){const w=Math.floor(Math.sqrt(169-dy*dy));rect(moon-w,39+dy,2*w+1,1,edge)}
  for(let dy=-13;dy<=11;dy++){const w=Math.floor(Math.sqrt(Math.max(0,144-dy*dy)));rect(moon+7-w,36+dy,2*w+1,1,bg)}
 }
 for(let layer=0;layer<2;layer++){
  const f=layer?stone:far, accent=layer?edge:stone, s=layer?59:46, o=cam*(layer?.33:.13);
  for(let i=Math.floor(o/s)-1;i<Math.ceil((o+W)/s)+1;i++){
   const x=Math.round(i*s-o),st=63+Math.round(rnd(i+layer*47)*28);
   if(zone.id==='ward'){
    rect(x,st+23,s+2,93,f);
    rect(x+6,st+40,s-12,70,bg);rect(x+10,st+34,s-20,6,bg);rect(x+15,st+30,s-30,4,bg);
    rect(x+3,st+23,s-3,2,accent);rect(x+6,st+41,2,57,accent);
    if(i%3===0){rect(x+7,st-8,18,31,f);rect(x+9,st+2,8,2,accent)}
   }else if(zone.id==='forge'){
    rect(x+4,st+15,29,73,f);rect(x+8,st-16,7,31,f);rect(x+7,st-18,9,3,accent);
    rect(x+17,st+11,8,4,f);rect(x+25,st+6,8,9,f);
    if(layer){rect(x+16,st+33,13,9,accent);rect(x+18,st+36,9,5,'#725052')}
   }else if(zone.id==='well'){
    for(let j=0;j<11;j++){const k=Math.floor(Math.sin(j*.32+i)*5);rect(x+k,st-11+j*9,11+(j%3),10,f);}
    if(layer){rect(x+26,st+39,8,63,f);rect(x+24,st+37,13,4,accent);rect(x+33,st+68,11,2,accent);}
   }else{
    rect(x,st+6,26,109,f);
    for(let j=0;j<9;j++){const bevel=Math.floor((8-j)*1.35);rect(x+bevel,st-12+j*2,26-bevel*2,2,f);}
    if(layer){rect(x+9,st+24,3,12,accent);rect(x+12,st+22,2,14,accent);rect(x+2,st+15,24,2,accent)}
   }
  }
 }
 if(zone.id==='ward'){
  ctx.globalAlpha=.68;rect(0,143,W,37,stone);ctx.globalAlpha=1;
  for(let i=0;i<19;i++)rect(mod(i*29-cam*.26+tick*.08,380)-19,148+i%7*4,7+i%4*4,1,edge);
 }
 for(let i=0;i<15;i++)rect(mod(i*43-cam*.43+tick*dustPhase*.26,352)-14,75+Math.floor(rnd(i+846)*69),i%4===0?2:1,1,i%4===0?glow:stone);
}
function paintProps(ctx,cam,tick,zone,rect){
 const [bg,far,stone,edge,glow]=zone.palette;
 for(let i=Math.floor((cam-24)/89);i<Math.ceil((cam+342)/89);i++){
  const x=i*89+15, top=104+Math.floor(rnd(i)*18), floor=151;
  if(zone.id==='forge'||zone.id==='bell'){
   const up=i%3*7;
   for(let j=0;j<9;j++)rect(x+(j%2),j*7+up,2,6,edge);
   for(let j=0;j<10;j++)rect(x-1-Math.floor(j*.66),59+up+j*2,4+2*Math.floor(j*.66),2,stone);
   rect(x-8,79+up,17,2,edge);rect(x-1,81+up,3,3,glow);
  }else{
   rect(x,top,3,floor-top,stone);rect(x-2,top-2,8,3,edge);
   if(zone.id==='well')for(let j=0;j<4;j++){
    const k=Math.floor(Math.sin(i+j)*8);
    rect(x+k,141-j*4,1,9,edge);rect(x+k-2,140-j*4,5,2,glow);
   }
  }
 }
}
function paintForeground(ctx,cam,zone,rect){
 const k=cam*1.15;const step=76, ink=zone.palette[0];
 for(let i=Math.floor(k/step)-1;i<Math.ceil((k+320)/step)+1;i++){
  const x=i*step-k;ctx.globalAlpha=.78;
  for(let j=0;j<15;j++){
   const xx=x+Math.round(Math.sin(j*.17+i)*6), y=180-j*2;
   rect(xx,y,2,3,ink);if(j%4===2)rect(xx+(j%2?-5:-1),y,7,1,ink);
  }
  ctx.globalAlpha=1;
 }
}
const api={map,zoneAt,paintBg,paintProps,paintForeground};
if(typeof module==='object')module.exports=api;
else root.BellRetro=api;
})(globalThis);
