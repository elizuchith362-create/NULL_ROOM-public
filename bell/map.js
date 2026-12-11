(function(root){
 'use strict';
 const zones=[
  {x:0,name:'风蚀山门',tag:'01 / WEATHERED GATE',theme:'gate',colors:['#111727','#36435e','#86919e','#536c80','#2d4557','#172835','#dfc396'],desc:'从山门的断阶下到旧城。'},
  {x:1420,name:'沉钟下城',tag:'02 / DROWNED WARD',theme:'ward',colors:['#0c1921','#284a53','#8ba697','#47616b','#25454b','#122e32','#ceedd5'],desc:'水下的门已经封死，沿露出水面的石廊向前。'},
  {x:3280,name:'悬索铸院',tag:'03 / CHAIN FOUNDRY',theme:'forge',colors:['#21161d','#4a2b2d','#bc8a6a','#654042','#4d3536','#2a2129','#e6b88d'],desc:'角落里的铜印能解除钟庭的封锁。'},
  {x:5350,name:'白花井',tag:'04 / MOURNING WELL',theme:'well',colors:['#191728','#443d59','#aa9bb7','#62627f','#3a3955','#232235','#e4cde8'],desc:'拾阶上行，穿过井顶的白花。'},
  {x:7510,name:'蚀钟庭',tag:'05 / THE HOLLOW BELL',theme:'bell',colors:['#141b25','#404b54','#b4a798','#73736d','#474b52','#262c39','#eed9a6'],desc:'钟下的守门者挡住了最后一道门。'}
 ];
 const row=[
  [0,536,490],[550,518,240],[868,544,260],[1200,573,305],[1552,634,255],[1880,681,295],
  [2247,652,202],[2526,612,250],[2848,648,319],[3232,608,323],[3636,576,249],
  [3959,555,415],[4450,604,215],[4739,637,230],[5044,590,306],[5426,553,225],
  [5727,471,216],[6007,417,235],[6319,355,248],[6638,394,310],[7019,445,240],
  [7338,484,345],[7762,508,297],[8130,515,870]
 ];
 const side=[[668,444,168],[850,406,180],[2038,606,139],[2211,560,178],
 [3784,499,143],[3958,430,178],[4130,446,149],[5488,483,105],[5730,406,105],[5874,362,168],
 [6566,319,135],[6725,325,165],[7357,410,150]];
 const platforms=[...row.map(([x,y,w])=>({x,y,w,route:true})),...side.map(([x,y,w])=>({x,y,w,route:false}))];
 const rows=(data)=>data.map(([x,y,id])=>({x,y,id}));
 const benches=rows([[1606,634,'ward'],[3304,608,'forge'],[5491,553,'well'],[7823,508,'bell']]);
 const echoes=rows([[946,406,'gate'],[2290,560,'water'],[5945,362,'flower']]);
 const seals=rows([[4028,430,'upper'],[5130,590,'lower']]);
 const enemies=[
  [445,536,'mite'],[985,544,'mite'],[1395,573,'sentry'],[1695,634,'mite'],[2090,681,'sentry'],
  [2330,652,'mite'],[2711,612,'moth'],[3010,648,'sentry'],[3442,608,'mite'],[3783,576,'sentry'],
  [4300,555,'mite'],[4546,604,'sentry'],[4888,637,'mite'],[5268,590,'moth'],[5595,553,'mite'],
  [5846,471,'moth'],[6159,417,'sentry'],[6453,355,'mite'],[6829,394,'moth'],[7215,445,'sentry'],
  [7585,484,'mite'],[7965,508,'sentry'],[8544,515,'warden']
 ].map(([x,y,kind])=>({x,y,kind}));
 const level={zones,platforms,benches,echoes,seals,enemies,width:9000,spawn:{x:115,y:536},exit:{x:8916,y:515},progressVersion:1};
 if(typeof module==='object')module.exports=level;else root.BellMap=level;
})(globalThis);
