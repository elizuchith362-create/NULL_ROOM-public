const {chromium,devices}=require('playwright');
const assert=require('node:assert/strict');
const {map}=require('../../bell/retro-map.js');
const base='http://127.0.0.1:4173', variant='/dark_ruins_v4.html?edition=bell-classic';
(async()=>{
 const browser=await chromium.launch({args:['--no-sandbox']});
 try {
  const mk=()=>browser.newPage({...devices['Pixel 7'],viewport:{width:844,height:475}});
  const page=await mk(), classic=await mk(), issues=[];
  for(const p of [page,classic])p.on('pageerror',e=>issues.push(e.message));
  await page.goto(base+variant+'&autotest=1');
  await classic.goto(base+'/dark_ruins_v4.html?autotest=1');
  for(const p of [page,classic])await p.locator('#startbtn').tap();
  const snap=()=>page.evaluate(()=>__NULLROOM_TEST__.getFullState());
  assert.equal((await snap()).worldWidth,2880);
  assert.equal((await snap()).retroEdition,true);
  assert.equal(await classic.evaluate(()=>__NULLROOM_TEST__.getFullState().worldWidth),1100);
  for(const p of [page,classic])assert.deepEqual(await p.locator('#game').evaluate(c=>[c.width,c.height,getComputedStyle(c).imageRendering]),[320,180,'pixelated']);
  const motion=[];
  for(const p of [page,classic]){
   motion.push(await p.evaluate(()=>{
    const a=__NULLROOM_TEST__, out=[];
    const key=(k,v)=>window.dispatchEvent(new KeyboardEvent(v?'keydown':'keyup',{code:k,bubbles:true}));
    key('KeyD',true);a.step(14);key('KeyD',false);out.push(a.getFullState().player);
    key('Space',true);a.step(21);key('Space',false);out.push(a.getFullState().player);
    key('KeyJ',true);a.step(1);key('KeyJ',false);out.push(a.getFullState().player);
    return out.map(({x,y,vx,vy,on,jumpsRemaining})=>[x,y,vx,vy,on,jumpsRemaining]);
   }));
  }
  assert.deepEqual(motion[0],motion[1],'same original run/jump/attack simulation');
  await page.evaluate(()=>__NULLROOM_TEST__.placePlayerOnPlatform(0,24));
  const right=await page.locator('[data-key=right]').boundingBox();
  const cdp=await page.context().newCDPSession(page);
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:right.x+right.width/2,y:right.y+right.height/2}]});
  await page.evaluate(()=>__NULLROOM_TEST__.step(12));
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  assert.ok((await snap()).player.x>35,'touch uses the original pad');
  const proof=await page.evaluate(rows=>{
   const a=__NULLROOM_TEST__, report=[];
   const key=(k,v)=>window.dispatchEvent(new KeyboardEvent(v?'keydown':'keyup',{code:k,bubbles:true}));
   for(let i=1;i<rows.length;i++){
    const from=rows[i-1],to=rows[i];
    a.placePlayerOnPlatform(i-1,from.x+from.w-23);a.setPlayer({inv:999});
    key('KeyD',true);a.step(4);key('Space',true);
    let s=a.getFullState().player,frames=0;
    while((s.x<to.x+4||!s.on||s.y<90)&&frames++<85){a.step(1);s=a.getFullState().player;}
    key('KeyD',false);key('Space',false);
    if(s.x<to.x+4||s.x>to.x+to.w||!s.on||s.y>133)throw Error('pit '+i+' '+JSON.stringify(s));
    report.push(i);
   }
   return report;
  },map.platforms.filter(p=>p.ground));
  assert.equal(proof.length,9);
  const activate=async o=>{
   await page.evaluate((o)=>{const a=__NULLROOM_TEST__;const x=o.x-5;const i=a.getFullState().platformGeometry.findIndex(p=>p.y===o.y&&x>=p.x&&x<p.x+p.w);a.placePlayerOnPlatform(i,x);a.step(2)},o);
   await page.locator('#interact').tap();await page.evaluate(()=>__NULLROOM_TEST__.step(2));
  };
  await activate(map.benches[2]);assert.equal((await snap()).retroBench,'well');
  await activate(map.echoes[2]);assert.deepEqual((await snap()).retroEchoes,['flower']);
  if(process.env.RETRO_CAPTURE==='1'){
   for(const [n,x] of [185,923,1250,2130,2762].entries()){
    await page.evaluate(x=>{const a=__NULLROOM_TEST__;const i=a.getFullState().platformGeometry.findIndex(p=>p.ground&&x>=p.x&&x<p.x+p.w);a.placePlayerOnPlatform(i,x);a.step(3)},x);
    await page.screenshot({path:'/tmp/dark-ruins-retro-'+n+'.jpg',type:'jpeg',scale:'css'});
   }
  }
  await page.evaluate(()=>{const a=__NULLROOM_TEST__;a.setPlayer({hp:0});a.step(2)});
  assert.match(await page.locator('#restart').textContent(),/歇脚台/);
  await page.locator('#restart').tap();
  assert.equal((await snap()).player.x,map.benches[2].x-5);
  await activate({x:map.exit.x+7,y:151});
  await page.locator('#gatecontinue').tap();
  assert.equal((await snap()).state,'won');
  const host=await browser.newPage();
  await host.addInitScript(()=>{if(location.pathname==='/index.html')localStorage.setItem('nullroom_save_v1',JSON.stringify({save_exists:true,dark_ruins_level10_complete:true,dark_ruins_level:10,keep:'previous'}))});
  await host.goto(base+'/index.html?title-test=1');
  assert.equal(await host.evaluate(()=>NULLROOM_LEGACY_ROOM.openGame()),true);
  assert.equal(await host.locator('#gameFrame').getAttribute('src'),variant.slice(1));
  const frame=host.frameLocator('#gameFrame');
  assert.match(await frame.locator('#startbtn').textContent(),/蚀钟庭/);
  await frame.locator('#startbtn').click();
  await frame.locator('body').evaluate(()=>parent.postMessage({type:'nullroom-bell-result',result:'won',level:1},location.origin));
  await host.waitForFunction(()=>JSON.parse(localStorage.getItem('nullroom_save_v1')).dark_ruins_bell_complete===true);
  assert.equal(await host.evaluate(()=>JSON.parse(localStorage.getItem('nullroom_save_v1')).keep),'previous');
  await host.locator('#returnRoom').click();
  await host.locator('#gameFrame').waitFor({state:'hidden'});
  assert.deepEqual(issues,[]);
  console.log('320×180 original sprites and movement, matching original jump/attack trajectory, working touch pad, all 9 crossings, bench retry, echo, exit and host save verified.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
