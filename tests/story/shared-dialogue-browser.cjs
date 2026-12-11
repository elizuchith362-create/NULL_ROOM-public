const {chromium,devices}=require('playwright');
const assert=require('node:assert/strict');
const base=process.env.NULLROOM_TEXT_TEST_URL||'http://127.0.0.1:8744';
(async()=>{
 const browser=await chromium.launch({args:['--no-sandbox']});
 try {
  const page=await browser.newPage({...devices['Pixel 7'],viewport:{width:844,height:390}});
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(base+'/index.html?title-test=1&autotest=1');
  await page.locator('#newGameBtn').tap();
  const overlay=page.locator('#dialogueOverlay'),box=page.locator('#dialogueBox');
  await box.waitFor({state:'visible'});
  const skin=()=>box.evaluate(el=>{
   const p=getComputedStyle(el,'::before'),s=getComputedStyle(el);
   return [p.maskImage,p.backgroundImage,s.getPropertyValue('--cue').trim(),s.boxShadow];
  });
  const opening=await skin();
  await page.evaluate(()=>{while(DialogueBox.isActive())DialogueBox.advance();});
  const show=(id,text,choices=[],seconds=0)=>page.evaluate(({id,text,choices,seconds})=>NULLROOM_WORLD_DIALOGUE.open(id,{speaker:'镜子',text,choices},seconds),{id,text,choices,seconds});
  const ticket=id=>page.evaluate(id=>JSON.parse(NULLROOM_WORLD_DIALOGUE.get(id)),id);
  assert.equal(await show(1,'先调查衣柜。'),true);
  assert.deepEqual(await skin(),opening);
  assert.equal(await page.locator('#dialogueOverlay').count(),1);
  assert.equal(await page.locator('#panel').isVisible(),false);
  assert.equal(await show(2,'另一页钟面。',[],0.2),true);
  assert.equal((await ticket(1)).open,false);
  await overlay.waitFor({state:'hidden'});
  assert.equal((await ticket(2)).open,false);
  const options=[{id:'question',text:'把手按上去',reply:'测试回复 [img] 只是文字'},{id:'deny',text:'看向灯',reply:'另一句'},{id:'avoid',text:'后退',reply:'回到原地'}];
  assert.equal(await show(3,'镜面里的灯。',options),true);
  await page.locator('#dialogueChoices button').first().waitFor({state:'visible',timeout:4000}).catch(async e=>{console.error(errors,await box.innerText());throw e;});
  assert.equal(await page.locator('#dialogueChoices button').count(),3);
  await page.locator('#dialogueSpeaker').tap();
  assert.equal(await overlay.isVisible(),true);
  await page.getByRole('button',{name:'把手按上去'}).tap();
  await page.waitForFunction(text=>document.querySelector('#dialogueContent').textContent===text,options[0].reply);
  assert.equal(await page.locator('#dialogueContent').innerText(),options[0].reply);
  assert.equal((await ticket(3)).choice,'question');
  assert.equal(await page.locator('#dialogueContent img').count(),0);
  await page.keyboard.press('Escape');
  assert.equal(await overlay.isVisible(),false);
  assert.equal((await ticket(3)).open,false);
  assert.deepEqual(errors,[]);
  console.log('Opening, prop inspection and mirror use exactly the same glass skin; choices, timer, close and sanitized reply verified.');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
