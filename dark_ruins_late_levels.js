/* DARK RUINS VIII–X. [x within section, surface y, width, optional platform kind]. */
(() => {
'use strict';
const stages = {
 8:{name:'沉没水渠',roman:'VIII',title:'DROWNED AQUEDUCT',kind:'water',top:-240,bottom:490,width:9740,
 intro:'水口冒出白泡时即将喷发，水流退去再通过。蓝色灯标下可以歇脚。',
 finish:'第八关完成：已穿过沉没水渠。', palette:['#0c2530','#153c46','#25494e','#42696a','#98d4ca','#9ce6cf','#12262c'],
 sections:[
  ['sluice','泄水入口',0,[[0,138,255,'g'],[273,154,110],[404,181,114],[532,215,170,'g'],[721,231,119],[857,208,105],[985,195,155,'g'],[1162,182,94],[1280,174,87]]],
  ['pier','沉桥涵洞',1380,[[0,172,151,'g'],[175,191,109],[313,209,108,'x'],[453,233,96],[570,261,279,'g'],[865,288,135],[1022,304,135],[1180,274,103],[1304,250,156,'g']]],
  ['cistern','压力蓄水池',2860,[[0,250,204,'g'],[220,266,95],[346,280,145],[515,264,108,'y'],[642,242,208,'g'],[877,226,95],[998,206,107],[1132,185,95],[1250,166,115]]],
  ['drain','排水井',4250,[[0,160,176,'g'],[199,182,106],[334,213,132],[485,254,193,'g'],[699,257,104],[831,222,97],[947,186,97,'y'],[1071,151,106],[1200,116,148,'g']]],
  ['terrace','长堤回廊',5620,[[0,116,198,'g'],[224,94,112],[360,74,180,'g'],[564,95,100],[690,129,112],[826,163,270,'g'],[1120,145,110],[1252,119,100,'x'],[1373,98,110]]],
  ['wheel','双轮水房',7130,[[0,95,158,'g'],[186,118,87],[298,153,97],[416,183,124],[559,211,208,'g'],[789,186,97,'x'],[920,154,100],[1042,122,103],[1167,101,137,'g']]],
  ['dry-gate','枯渠闸门',8460,[[0,100,155,'g'],[180,75,100],[307,47,110],[435,24,100],[560,1,220,'g'],[804,32,96],[924,64,100],[1045,80,235,'g']]]
 ],
 vents:[[0,3,80],[0,6,82],[1,4,78],[1,4,201],[2,0,134],[2,2,76],[2,4,125],[3,3,94],[4,5,78],[4,5,204],[5,4,88],[6,4,114]],
 caches:[[1,4,'沉桥检修龛','health',-1],[4,5,'堤岸浮箱','magic',1]],
 foes:[[0,3,'normal'],[0,5,'stormflyer'],[0,6,'hunter'],[1,3,'stormflyer'],[1,4,'hunter'],[1,6,'normal'],[1,8,'jailerArcher'],[2,2,'stormflyer'],[2,4,'normal'],[2,6,'jailerArcher'],[2,8,'hunter'],[3,2,'normal'],[3,3,'stormflyer'],[3,5,'hunter'],[3,8,'jailerArcher'],[4,2,'jailerSword'],[4,4,'stormflyer'],[4,5,'normal',220],[4,8,'hunter'],[5,3,'stormflyer'],[5,4,'jailerSword',154],[5,8,'jailerArcher'],[6,2,'hunter'],[6,4,'stormflyer'],[6,5,'jailerArcher'],[6,7,'jailerSword',142]],
 spikes:[[1,5,72],[2,4,61],[3,4,55],[4,5,229],[5,3,64],[6,2,72],[6,6,61]],
 arrows:[[2,5],[3,6],[5,6],[6,5]]
 },
 9:{name:'余烬铸造厂',roman:'IX',title:'EMBER FOUNDRY',kind:'ember',top:-345,bottom:420,width:10020,
 intro:'转动上层、下层的两只阀轮，放下铸门；检查点会保留已转动的阀轮。',
 finish:'第九关完成：铸造厂的双阀已开启。',palette:['#251517','#4d241e','#6a3123','#773f2e','#efb57a','#ffd183','#301f22'],
 sections:[
  ['coal','煤卸平台',0,[[0,151,290,'g'],[315,121,108],[449,90,99],[580,62,162,'g'],[760,33,105],[894,10,111],[1036,0,149,'g'],[1210,24,135]]],
  ['belt','铸件传送廊',1370,[[0,36,183,'g'],[212,17,100,'x'],[348,1,122],[500,-23,106],[640,-49,157,'g'],[824,-24,122],[981,8,164,'g'],[1175,40,116],[1320,72,114]]],
  ['upper','上阀检修口',2830,[[0,68,260,'g'],[268,68,124],[416,51,176,'g'],[622,21,111],[757,-15,106],[886,-49,117],[1026,-79,125],[1182,-64,174,'g'],[1377,-34,112]]],
  ['lower','下阀冷却井',4340,[[0,-30,153,'g'],[178,-3,105],[310,35,100],[438,74,120],[592,112,137,'g'],[755,148,101],[885,171,115],[1025,193,183,'g'],[1230,164,105],[1365,132,107]]],
  ['forge-gate','双阀铸门',5845,[[0,130,174,'g'],[204,95,105],[340,61,107],[478,24,122],[627,-10,262,'g'],[910,-29,108],[1047,-52,136,'g'],[1207,-62,104,'x'],[1343,-79,112]]],
  ['crane','吊炉栈桥',7325,[[0,-73,149,'g'],[178,-38,115],[320,-7,102,'y'],[450,-14,132],[613,-46,105],[749,-79,163,'g'],[936,-48,110],[1072,-21,112],[1212,12,101],[1338,47,105]]],
  ['quench','淬火出口',8800,[[0,51,153,'g'],[177,79,117],[312,108,94],[435,135,109,'x'],[573,117,150,'g'],[752,89,95],[872,63,129],[1028,38,192,'g']]]
 ],
 valves:[[2,7,77,'上阀'],[3,7,100,'下阀']],gate:[4,4,136],
 caches:[[1,6,'模具侧室','health',1],[5,5,'吊车检修柜','magic',-1]],
 foes:[[0,2,'normal'],[0,3,'hunter'],[0,5,'jailerArcher'],[0,6,'normal'],[1,2,'stormflyer'],[1,4,'jailerSword'],[1,6,'hunter'],[1,7,'jailerArcher'],[2,2,'normal'],[2,4,'jailerArcher'],[2,6,'jailerSword'],[2,8,'stormflyer'],[3,2,'hunter'],[3,4,'jailerArcher'],[3,6,'normal'],[3,8,'jailerSword'],[4,1,'normal'],[4,3,'hunter'],[4,4,'jailerSword',205],[4,6,'jailerArcher'],[5,2,'stormflyer'],[5,3,'jailerArcher'],[5,5,'jailerSword',118],[5,8,'hunter'],[6,1,'normal'],[6,3,'stormflyer'],[6,4,'jailerSword'],[6,6,'jailerArcher'],[6,7,'hunter',95]],
 spikes:[[0,4,58],[1,3,66],[1,6,100],[2,2,111],[2,3,70],[3,4,86],[3,5,51],[4,5,65],[5,4,47],[5,7,62],[6,2,56],[6,4,91],[6,6,81]],
 arrows:[[0,4],[1,3],[2,3],[3,5],[4,3],[5,4],[5,7],[6,5]]
 },
 10:{name:'星仪观测站',roman:'X',title:'STELLAR OBSERVATORY',kind:'star',top:-450,bottom:350,width:10160,
 intro:'星桥轮流亮起：亮时能踩，轮廓闪动表示快切换。站稳的桥会等你离开；也可走低处固定踏台。',
 finish:'第十关完成：已抵达星仪观测站的终点。',palette:['#171429','#2c2246','#3c315c','#474573','#c1b5fa','#a8dffa','#24213e'],
 sections:[
  ['ring','外环长廊',0,[[0,155,282,'g'],[310,121,105],[442,87,122],[587,61,148,'g'],[765,19,102],[895,-17,94],[1016,-43,168,'g'],[1215,-23,120]]],
  ['lens','透镜栈道',1360,[[0,-18,164,'g'],[189,-45,111],[324,-79,117],[464,-104,104],[600,-138,147,'g'],[771,-111,108],[904,-75,120],[1051,-44,117],[1200,-17,139,'g']]],
  ['orbits','双相星桥',2725,[[0,-15,172,'g'],[200,9,103],[327,33,108],[462,56,105],[595,76,154,'g'],[781,75,109],[916,50,120],[1062,13,101],[1190,-24,140,'g']]],
  ['meridian','子午井',4090,[[0,-20,153,'g'],[177,11,115],[319,44,114],[460,79,100],[585,113,203,'g'],[818,76,106],[949,38,106],[1080,0,103],[1209,-36,143,'g'],[1376,-66,110]]],
  ['upper-lens','主镜陡阶',5605,[[0,-68,165,'g'],[193,-103,96],[317,-142,98],[443,-181,97],[564,-214,156,'g'],[744,-250,109],[880,-285,100],[1006,-310,208,'g'],[1240,-276,99],[1365,-240,106]]],
  ['eclipse','交相长桥',7100,[[0,-234,163,'g'],[191,-205,104],[323,-174,104],[448,-141,118],[588,-113,152,'g'],[767,-131,102],[895,-158,121],[1041,-193,112],[1177,-222,141,'g'],[1342,-244,118]]],
  ['crown','星仪终台',8585,[[0,-245,146,'g'],[177,-277,105],[306,-307,95],[425,-335,100],[548,-353,220,'g'],[793,-324,104],[922,-296,107],[1051,-258,103],[1176,-224,141,'g'],[1340,-252,103],[1467,-279,108,'g']]]
 ],
 // Upper lanes are narrower and faster; each has a fixed low route and a safe rejoin.
 phases:[[1,1,90,-41,'sun'],[1,2,85,-47,'moon'],[1,3,83,-47,'sun'],
 [2,1,76,-51,'sun'],[2,2,72,-49,'moon'],[2,3,71,-50,'sun'],[2,4,84,-50,'moon'],[2,5,74,-48,'sun'],
 [3,2,77,-47,'moon'],[3,3,76,-44,'sun'],[3,4,87,-50,'moon'],
 [5,1,80,-44,'moon'],[5,2,80,-48,'sun'],[5,3,80,-54,'moon'],[5,4,84,-51,'sun'],[5,5,82,-47,'moon'],
 [6,5,84,-46,'sun'],[6,6,79,-48,'moon']],
 caches:[[2,4,'星桥检修壁龛','health',1],[4,7,'镜背观测格','magic',-1]],
 foes:[[0,2,'normal'],[0,3,'stormflyer'],[0,5,'hunter'],[0,6,'jailerArcher'],[1,2,'stormflyer'],[1,3,'normal'],[1,5,'jailerArcher'],[1,8,'hunter'],[2,2,'normal'],[2,4,'jailerSword'],[2,6,'stormflyer'],[2,8,'jailerArcher'],[3,2,'hunter'],[3,4,'jailerSword',132],[3,6,'stormflyer'],[3,9,'jailerArcher'],[4,2,'normal'],[4,4,'stormflyer'],[4,6,'hunter'],[4,7,'jailerSword',132],[4,9,'jailerArcher'],[5,2,'normal'],[5,4,'jailerSword'],[5,6,'stormflyer'],[5,8,'jailerArcher'],[6,2,'hunter'],[6,4,'jailerSword',128],[6,6,'stormflyer'],[6,8,'jailerArcher'],[6,9,'normal']],
 spikes:[[0,4,53],[1,3,55],[1,6,74],[2,2,60],[2,3,72],[2,5,63],[3,3,62],[3,4,155],[4,3,54],[4,5,62],[5,2,67],[5,3,70],[5,5,70],[6,3,52],[6,4,162],[6,7,65]],
 arrows:[[1,4],[2,7],[3,5],[4,5],[5,7],[6,6]]
 }
};

function makeMap(number){
 const data=stages[number];
 const platforms=[],sections=[],checkpoints=[],pits=[],decorations=[],secretRooms=[];
 const ids=data.sections.map(([id,label,fromX,rows],sector)=>{
  sections.push({id,label,fromX});
  return rows.map(([offset,y,w,kind],i)=>{
   const x=fromX+offset,idx=platforms.length;
   const platform={x,y,w,h:kind==='g'?35:8,ground:kind==='g'};
   if(kind==='x'||kind==='y')Object.assign(platform,{moving:true,moveAxis:kind,range:15,rangeY:18,baseX:x,baseY:y,phase:i*19+sector*13,prevX:x,prevY:y});
   platforms.push(platform);
   if(i===0&&sector>0)checkpoints.push({id,label,x:x+45,y,platformIndex:idx});
   if(i%2===1||i===0)decorations.push({x:x+Math.min(49,w*.42),y:y-46-(i%3)*8,w:84,h:74,variant:(sector+i)%4});
   return idx;
  });
 });
 const spot=([sector,i,offset])=>{
  const index=ids[sector][i],floor=platforms[index];
  return {x:floor.x+(typeof offset==='number'?offset:Math.floor(floor.w*.58)),y:floor.y,floor,index};
 };
 const hazards=data.spikes.map(row=>{const {x,y}=spot(row);return {x,y:y-9,w:22,h:9};});
 const arrowTraps=data.arrows.map((row,i)=>{const {x,y}=spot(row);return {x,y:y-26,timer:48+i%4*12,period:120+i%3*14,hp:2,maxHp:2,alive:true,hit:0,axis:i%3===0?'y':'x',dir:i%3===0?1:(i%2===1?-1:1),range:130};});
 const enemies=data.foes.map(([sector,pad,type,offset],i)=>{
  const {x,y,index,floor}=spot([sector,pad,offset]);
  const [w,h]=type==='stormflyer'?[18,14]:(type==='hunter'?[15,18]:type==='normal'?[13,17]:[18,22]);
  const spawnY=y-(type==='stormflyer'?45:h),hp=type==='jailerSword'?11:type==='jailerArcher'?8:type==='normal'?6:7;
  return {type,x:Math.min(x,floor.x+floor.w-w-9),y:spawnY,w,h,hp,maxHp:hp,dir:i%2?1:-1,base:Math.min(x,floor.x+floor.w-w-9),baseY:spawnY,range:Math.min(32,Math.floor(floor.w/4)),platformIndex:index,vy:0,alive:true,hit:0,aggro:false,stunTimer:0,phase:i*.67,leapCd:51,state:'patrol',stateTimer:0,attackCooldown:68,shootCooldown:88,attackHit:false};
 });
 data.caches.forEach(([sector,pad,label,reward,side],i)=>{
  const source=spot([sector,pad]).floor;
  const x=source.x+(side===1?source.w-17:-22),y=source.y-37;
  platforms.push({x,y,w:96,h:8,role:'late-cache-step'});
  const chestPlatform={x:x+(side===1?56:-57),y:y-39,w:107,h:8,role:'late-cache-floor'};
  const pi=platforms.push(chestPlatform)-1;
  const chest={x:chestPlatform.x+(side===1?70:19),y:chestPlatform.y-23,w:24,h:20};
  secretRooms.push({id:'late-cache-'+i,label,reward,chest,platformIndex:pi});
 });
 const vents=(data.vents||[]).map((row,i)=>{
  const {x,y}=spot(row);return {x:x-11,y:y-53,w:22,h:53,offset:i*31+(i%4)*9,period:200+i%3*15};
 });
 const valves=(data.valves||[]).map(([sector,pad,offset,label],i)=>{
  const {x,y}=spot([sector,pad,offset]);return {id:'forge-valve-'+i,x,y,label};
 });
 let gateIndex=-1;
 if(data.gate){
  const {x,y}=spot(data.gate);
  // Side collision starts above all normal and airborne approaches.
  gateIndex=platforms.push({x,y:data.top-80,w:14,h:y-data.top+80,role:'climb-wall',foundryGate:true})-1;
 }
 const phaseIndices=(data.phases||[]).map(([sector,pad,width,delta,phase])=>{
  const {floor}=spot([sector,pad]);return platforms.push({x:floor.x+17,y:floor.y+delta,w:width,h:7,role:'observatory-phase',phaseKind:phase})-1;
 });
 const end=platforms[ids.at(-1).at(-1)];
 const start={x:24,y:platforms[0].y-18};
 const exit={x:data.width-79,y:end.y-40,w:18,h:40};
 return {...data,worldWidth:data.width,worldHeight:data.bottom-data.top,start,exit,platforms,routeIndices:ids.flat(),sections,checkpoints,decorations,pits,secretRooms,enemies,hazards,arrowTraps,vents,valves,gateIndex,phaseIndices};
}
const maps=Object.fromEntries([8,9,10].map(number=>[number,makeMap(number)]));
const tau=Math.PI*2;
const repeat=(x,n)=>(x%n+n)%n;
function paintBack(map,ctx,W,H,cam,camY,tick){
 const [dark,haze,far,mid,bright]=map.palette;
 const fill=(x,y,w,h,c)=>{ctx.fillStyle=c;ctx.fillRect(Math.round(x),Math.round(y),w,h);};
 const curve=(x,y,rx,ry,angle,c)=>{
  ctx.strokeStyle=c;ctx.beginPath();ctx.ellipse(x,y,rx,ry,angle,0,tau);ctx.stroke();
 };
 const gradient=ctx.createLinearGradient(0,0,0,H);
 gradient.addColorStop(0,dark);gradient.addColorStop(.72,haze);gradient.addColorStop(1,dark);
 ctx.fillStyle=gradient;ctx.fillRect(0,0,W,H);
 if(map.kind==='water'){
  // Heavy stone arches, stacked waterlines and falling overflow in silhouette.
  for(let i=-1;i<6;i++){
   const x=i*84-repeat(cam*.11,84),y=30+(i%3)*11-camY*.045;
   ctx.fillStyle=far;ctx.beginPath();ctx.moveTo(x,H);ctx.lineTo(x,y+31);
   ctx.quadraticCurveTo(x+36,y-32,x+72,y+31);ctx.lineTo(x+72,H);ctx.fill();
   ctx.fillStyle=dark;ctx.beginPath();ctx.moveTo(x+7,H);ctx.lineTo(x+7,y+32);
   ctx.quadraticCurveTo(x+36,y-20,x+65,y+32);ctx.lineTo(x+65,H);ctx.fill();
   fill(x+72,y+22,12,H,mid);
   for(let j=0;j<4;j++)fill(x+72-j%2,y+28+j*18,11,1,far);
  }
  const waterline=H*.67-camY*.075;
  ctx.globalAlpha=.34;fill(0,waterline,W,H,mid);ctx.globalAlpha=1;
  for(let i=0;i<20;i++){
   const x=repeat(i*57-cam*.24+tick*.35,360)-25,y=waterline+(i*19)%61;
   ctx.globalAlpha=.16+(i%4)*.047;fill(x,y,10+(i*7)%23,1,bright);
  }
  ctx.globalAlpha=1;
 }else if(map.kind==='ember'){
  // Furnace silhouettes and suspended machinery, with rising embers.
  for(let i=-1;i<6;i++){
   const x=i*86-repeat(cam*.13,86),y=48+repeat(i*19,42)-camY*.07;
   fill(x,y,52,H,far);fill(x+9,y-25,9,25,mid);fill(x+31,y-39,10,39,dark);
   fill(x+9,y+11,34,26,dark);fill(x+13,y+19,26,19,mid);
   fill(x+19,y+28,13,8,bright);fill(x-7,y-6,65,3,mid);
   fill(x+23,0,1,Math.max(0,y-17),dark);
  }
  for(let i=0;i<23;i++){
   const x=repeat(i*67-cam*.16+tick*.13,341)-10,y=H-repeat(i*37+tick*(1+i%3*.45),H);
   ctx.globalAlpha=.24+(i%4)*.12;fill(x,y,i%3===0?2:1,1,bright);
  }
  ctx.globalAlpha=1;
 }else{
  // Bright stellar trails and the outline of an actual ring instrument.
  for(let i=0;i<57;i++){
   ctx.globalAlpha=.20+(i%5)*.16;
   fill(repeat(i*191-cam*(.045+i%3*.017),329),repeat(i*73-camY*.06,146),i%13?1:2,1,bright);
  }
  ctx.globalAlpha=.78;
  const x=235-repeat(cam*.043,165),y=61-(camY*.045);
  curve(x,y,47,20,-.53,mid);curve(x,y,48,20,.51,far);curve(x,y,34,33,0,mid);
  fill(x-3,y-3,7,7,bright);fill(x-1,y-1,3,3,'#f9eaff');
  ctx.globalAlpha=1;
  for(let i=-1;i<6;i++){
   const xx=i*83-repeat(cam*.19,83),yy=H-9-i%3*13;
   fill(xx,yy-11,52,25,far);fill(xx+3,yy-15,45,4,mid);fill(xx+15,yy-25,3,13,far);
  }
 }
}
function paintPlatform(map,rect,p,cam,W,tick){
 const [, ,fill,detail,edge,shine,shadow]=map.palette;
 if(p.foundryGate){
  const from=Math.max(-500,p.y),to=p.y+p.h;
  rect(p.x,from,p.w,Math.max(1,to-from),shadow);
  const lo=Math.max(from,to-115);
  rect(p.x+1,lo,2,to-lo,edge);
  for(let yy=lo+4;yy<to;yy+=12)rect(p.x+2,yy,10,3,detail);
  return;
 }
 if(p.phaseKind){
  const phase=p.phaseKind==='sun'?'#ffe4a6':'#9baefe';
  rect(p.x,p.y,p.w,1,phase);rect(p.x+2,p.y+1,p.w-4,5,p.phaseWarning&&tick%10<5?shadow:phase);
  for(let xx=p.x+5;xx<p.x+p.w-4;xx+=8)rect(xx,p.y+2,2,4,shadow);
  rect(p.x+6,p.y+6,p.w-12,1,'#4e4169');
  return;
 }
 rect(p.x,p.y,p.w,p.h,fill);rect(p.x,p.y,p.w,2,p.moving?shine:edge);
 const start=p.x+Math.max(0,Math.floor((cam-p.x-24)/16))*16;
 const end=Math.min(p.x+p.w-3,cam+W+24);
 for(let xx=start;xx<end;xx+=16){
  if(map.kind==='water'){
   rect(xx+2,p.y+4,9,1,detail);
   if(p.ground){rect(xx+9,p.y+11,2,12,detail);rect(xx+4,p.y+23,10,2,shadow);}
  }else if(map.kind==='ember'){
   rect(xx+3,p.y+3,3,3,detail);rect(xx+8,p.y+5,6,2,shadow);
   if(p.ground)rect(xx+6,p.y+18,2,8,detail);
  }else{
   if(xx+7<=end)rect(xx+6,p.y+4,3,1,shine);
   if(p.ground)rect(xx+7,p.y+12,1,8,detail);
  }
 }
}
function paintScenery(map,ctx,rect,inView,tick){
 const [, , ,detail,edge,shine,shadow]=map.palette;
 for(const d of map.decorations){
  const {x,y,w,h,variant}=d;
  if(!inView(x,y,w,h))continue;
  if(map.kind==='water'){
   const height=48+(variant%2)*12;
   rect(x+3,y,26,6,detail);rect(x+3,y+5,6,height,shadow);rect(x+23,y+4,5,height,shadow);rect(x+7,y+height-1,18,4,detail);
   for(let i=0;i<4;i++)rect(x+11+i*3,y+7+tick%6,1,height-9,i===1?'#609999':'#326267');
   rect(x+4,y+height+3,24,1,edge);
  }else if(map.kind==='ember'){
   const radius=13+(variant%2)*5,cx=x+radius,cy=y+radius;
   ctx.strokeStyle=detail;ctx.beginPath();ctx.arc(cx,cy,radius,0,tau);ctx.stroke();
   ctx.beginPath();ctx.arc(cx,cy,radius-4,0,tau);ctx.stroke();
   for(let i=0;i<8;i++){
    const a=tick*.013+i*tau/8;
    rect(cx+Math.cos(a)*radius-2,cy+Math.sin(a)*radius-2,4,4,detail);
   }
   rect(cx-2,cy-1,4,3,edge);
   rect(x+34,y-28,3,60,shadow);rect(x+31,y+31,9,8,detail);
  }else{
   const cx=x+21,cy=y+12;
   rect(cx-2,cy+11,5,29,shadow);
   ctx.strokeStyle=detail;ctx.beginPath();ctx.ellipse(cx,cy,18,8,-.75+variant*.17,0,tau);ctx.stroke();
   rect(cx-1,cy-1,3,3,shine);rect(cx-7,cy+36,15,2,edge);
  }
 }
}
globalThis.NullRoomLateStages=maps;
globalThis.NullRoomLateArt={paintBack,paintPlatform,paintScenery};
})();
