/* Run against assembled site: NODE_PATH=/path/to/npm/node_modules node tests/text/browser-check.cjs */
const { chromium, devices }=require('playwright');
const assert=require('node:assert/strict');
const base=process.env.NULLROOM_TEXT_TEST_URL || 'http://127.0.0.1:8744';
(async()=>{
  const browser=await chromium.launch({
    ...(process.env.CHROMIUM_PATH ? {executablePath:process.env.CHROMIUM_PATH}:{}),
    args:['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']
  });
  try {
    const context=await browser.newContext({...devices['Pixel 7'], viewport:{width:844,height:390}});
    const page=await context.newPage();
    const errors=[];
    page.on('pageerror',e=>errors.push(e.message));
    const response=await context.request.get(base+'/tools/text-editor/catalog.json');
    assert.equal(response.status(),200);
    const {entries}=await response.json();
    const lookup = copy => entries.find(x=>x.text===copy);
    const intro=lookup('你记住了台灯开关上的缺口。它扎了一下手，是真的。');
    const ruins=lookup('踏入遗迹');
    const clock=lookup('十一点十分。秒针前面的玻璃有一道浅痕，宽度刚好够容下一根秒针。');
    const wardrobe=entries.find(x=>x.text.startsWith('照片背朝外，夹在空衣架中间。'));
    const room=entries.find(x=>x.text.startsWith('你在玻璃上找到一条很浅的斜线。') && x.id.startsWith('room.godot.'));
    assert.ok(intro&&ruins&&clock&&wardrobe&&room);
    await page.goto(base+'/tools/text-editor/');
    await page.locator('#search').fill(intro.text);
    await page.locator('#entry-list button').first().click();
    const changed='改稿生效：<b>纯文本</b>';
    await page.locator('#text').fill(changed);
    await page.locator('#apply').click();
    let local=await page.evaluate(()=>JSON.parse(localStorage.getItem('nullroom.text.overrides.v1')));
    assert.deepEqual(local,{version:1,overrides:{[intro.id]:changed}});
    await page.evaluate(({intro,ruins,room,value})=>{
      localStorage.setItem('nullroom_save_v1','{"original":1,"save_exists":true}');
      localStorage.setItem('nullroom.text.overrides.v1',JSON.stringify({version:1,overrides:{
        [intro]:value, [ruins]:'测试遗迹', [room]:'新窗户文字 [不会作为代码执行]'
      }}));
    },{intro:intro.id,ruins:ruins.id,room:room.id,value:changed});
    await page.goto(base+'/index.html?text-preview=1&title-test=1&autotest=1');
    await page.click('#newGameBtn');
    for (let i=0;i<6;i++){
      if(await page.locator('#dialogueContent').innerText()===changed) break;
      if(!await page.locator('#dialogueBox').isVisible()) break;
      await page.locator('#dialogueBox').tap();
    }
    assert.equal(await page.locator('#dialogueContent').innerText(),changed);
    assert.equal(await page.locator('#dialogueContent b').count(),0);
    assert.equal(await page.evaluate(()=>localStorage.getItem('nullroom_save_v1')),'{"original":1,"save_exists":true}');
    await page.evaluate(()=>{
      while(DialogueBox.isActive()) DialogueBox.advance();
      const api=window.__NULLROOM_TEST__;
      api.setSave({dark_ruins_level2_complete:true,dark_ruins_level3_complete:true});
      window.NULLROOM_LEGACY_STORY.startWardrobeChapterEvent();
    });
    assert.equal(await page.locator('#dialogueOverlay').getAttribute('data-scene'),'wardrobe');
    await page.locator('#dialogueBox').tap();
    assert.equal(await page.locator('#dialogueContent').innerText(),wardrobe.text);
    assert.equal(await page.locator('#panel').isVisible(),false);
    await page.goto(base+'/dark_ruins_v4.html?text-preview=1&autotest=1');
    assert.equal((await page.locator('#startbtn').innerText()).trim(),'测试遗迹');
    await page.goto(base+'/dark_ruins_v4.html?autotest=1');
    assert.equal((await page.locator('#startbtn').innerText()).trim(),ruins.text);
    assert.deepEqual(errors,[]);
    console.log('Real catalog, mobile editor, isolated draft, prologue text, wardrobe event and 2D edition verified');
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});
