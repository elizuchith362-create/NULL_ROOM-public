const {chromium,devices}=require('playwright');
const assert=require('node:assert/strict');
const m=require('../../bell/map.js');
const root='http://127.0.0.1:4173';
(async()=>{
 const browser=await chromium.launch({args:['--no-sandbox']});
 try {
  const page=await browser.newPage({...devices['Pixel 7'],viewport:{width:844,height:475}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto(root+'/bell/index.html?autotest=1');
  const state=()=>page.evaluate(()=>BellTest.state());
  await page.locator('#start').tap();
  await page.waitForFunction(()=>BellTest.state().phase==='play');
  const pad=page.locator('[data-action=right]'), box=await pad.boundingBox();
  const cdp=await page.context().newCDPSession(page);
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:box.x+box.width/2,y:box.y+box.height/2}]});
  await page.waitForFunction(()=>BellTest.state().x>164);
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  await page.evaluate(()=>BellTest.pause());
  const x=(await state()).x;
  await page.keyboard.down('Space');await page.evaluate(()=>BellTest.tick(25));await page.keyboard.up('Space');
  assert.ok((await state()).y<500,'Jump clears the starting floor');
  await page.keyboard.press('KeyK');await page.evaluate(()=>BellTest.tick(22));
  assert.ok((await state()).x>x+80,'Dash actually moves the player');
  const move=async(o)=>page.evaluate(p=>{BellTest.to(p.x,p.y);BellTest.tick(2)},o);
  if(process.env.BELL_CAPTURE){
   for(const [i,x] of [323,1950,4095,6500,8459].entries()){
    const floor=m.platforms.find(p=>p.route&&x>=p.x&&x<p.x+p.w);
    await move({x,y:floor.y});await page.screenshot({path:'/tmp/bell-look-'+i+'.jpg',type:'jpeg',quality:85});
   }
  }
  const interact=async()=>{await page.locator('[data-action=interact]').tap();await page.evaluate(()=>BellTest.tick(2))};
  await move(m.benches[0]);await interact();
  assert.equal((await state()).bench,m.benches[0].id);
  await move(m.echoes[0]);await interact();
  assert.deepEqual((await state()).echoes,['gate']);
  await page.evaluate(()=>BellTest.damage(5));
  assert.equal((await state()).phase,'dead');
  await page.locator('#start').tap();await page.evaluate(()=>BellTest.tick(3));
  assert.ok(Math.abs((await state()).x-m.benches[0].x)<8);
  assert.deepEqual((await state()).echoes,['gate']);
  await move(m.exit);await interact();assert.match(await page.locator('#note').textContent(),/缺 2/);
  for(const o of m.seals){await move(o);await interact()}
  assert.equal((await state()).seals.length,2);
  const slash=page.locator('[data-action=attack]');
  for(let i=0;i<10;i++){
   const boss=(await state()).foes.find(x=>x.kind==='warden');
   assert.equal(boss.hp,10-i);
   await move({x:boss.x-37,y:boss.y});
   await slash.tap();await page.evaluate(()=>BellTest.tick(41));
  }
  assert.equal((await state()).warden,true);
  await move(m.exit);await interact();
  assert.equal((await state()).phase,'won');
  assert.equal(await page.evaluate(()=>JSON.parse(localStorage.getItem('nullroom_bell_v1')).complete),true);
  const route=await browser.newPage();
  await route.goto(root+'/bell/index.html?autotest=1');
  await route.locator('#start').click();
  const walked=await route.evaluate(nodes=>{
   BellTest.pause();BellTest.protect();
   const key=(down,code)=>document.dispatchEvent(new KeyboardEvent(down?'keydown':'keyup',{code,bubbles:true}));
   let count=0;
   for(let i=1;i<nodes.length;i++){
    const a=nodes[i-1],b=nodes[i], edge=a.x+a.w-28;let n=0;
    key(true,'KeyD');
    while(BellTest.state().x<edge&&n++<520)BellTest.tick(3,false);
    if(n>=520)throw Error('could not walk to takeoff '+i);
    if(!BellTest.state().on){
     key(false,'KeyD');let settle=0;
     while(!BellTest.state().on&&settle++<60)BellTest.tick(3,false);
     if(!BellTest.state().on||BellTest.state().x<a.x)throw Error('no safe takeoff after ledge '+i);
     key(true,'KeyD');
    }
    key(true,'Space');n=0;
    while(BellTest.state().x<b.x+34&&n++<100)BellTest.tick(3,false);
    key(false,'KeyD');n=0;
    while(!BellTest.state().on&&n++<85)BellTest.tick(3,false);
    key(false,'Space');
    const s=BellTest.state();
    if(s.x<b.x||s.y>b.y+1||s.x>b.x+b.w||!s.on)throw Error('missed landing '+i+': '+JSON.stringify({x:s.x,y:s.y,b}));
    count++;
   }
   return count;
  },m.platforms.filter(p=>p.route));
  assert.equal(walked,23);
  await route.close();
  const host=await browser.newPage();
  await host.addInitScript(()=>{if(location.pathname==='/index.html')localStorage.setItem('nullroom_save_v1',JSON.stringify({save_exists:true,dark_ruins_level10_complete:true,previous:'keep'}))});
  await host.goto(root+'/index.html?title-test=1');
  assert.equal(await host.evaluate(()=>NULLROOM_LEGACY_ROOM.openGame()),true);
  assert.equal(await host.locator('#gameFrame').getAttribute('src'),'dark_ruins_v4.html?edition=bell-classic');
  await host.frameLocator('#gameFrame').locator('#startbtn').click();
  await host.frameLocator('#gameFrame').locator('body').evaluate(()=>parent.postMessage({type:'nullroom-bell-result',result:'won',level:1},location.origin));
  await host.waitForFunction(()=>JSON.parse(localStorage.getItem('nullroom_save_v1')).dark_ruins_bell_complete);
  assert.equal(await host.evaluate(()=>JSON.parse(localStorage.getItem('nullroom_save_v1')).previous),'keep');
  await host.locator('#returnRoom').click();
  await host.locator('#gameFrame').waitFor({state:'hidden'});
  assert.deepEqual(errors,[]);
  console.log('Passed real touch input, all 23 normal-jump crossings, bench/retry, two seals, warden, exit and old host save.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
