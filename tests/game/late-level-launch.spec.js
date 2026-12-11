const { test, expect } = require('@playwright/test');
const ROOT = 'http://127.0.0.1:4173/index.html?title-test=1&classic=1';
const SEED = {save_exists: true, opening_story_seen: true, room_epilogue_seen: true,
  dark_ruins_level6_complete: true, dark_ruins_level7_unlocked: true, dark_ruins_level: 7,
  priorStoryFlag: 'keep'};
async function seedGame(page, seed) {
  await page.addInitScript(data => {
    if (location.pathname.endsWith('/index.html') && !localStorage.getItem('nullroom_save_v1')) {
      localStorage.setItem('nullroom_save_v1', JSON.stringify(data));
    }
  }, seed);
  await page.goto(ROOT);
}
function frame(page) { return page.locator('#gameFrame'); }
function save(page) { return page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1'))); }
async function launch(page, level) {
  expect(await page.evaluate(() => window.NULLROOM_LEGACY_ROOM.openGame())).toBe(true);
  await expect(frame(page)).toHaveAttribute('src', 'dark_ruins_level7.html'+(level===7?'':'?level='+level));
  await expect(page.frameLocator('#gameFrame').locator('#startbtn')).toBeVisible();
}
async function result(page, level, result='won') {
  await page.frameLocator('#gameFrame').locator('body').evaluate((el, data) => {
    parent.postMessage({ type:'dark-ruins-result', ...data }, location.origin);
  }, { level, result });
}
async function back(page) {
  await page.locator('#returnRoom').evaluate(el => el.click());
  await expect(frame(page)).toBeHidden();
}
test('winning 7–10 unlocks exactly one next stage and keeps the earlier save', async ({page}) => {
  await seedGame(page, SEED);
  for (let level = 7; level <= 10; level++) {
    await launch(page, level);
    await result(page, level);
    await expect.poll(() => save(page)).toMatchObject({
      ...SEED, dark_ruins_level: Math.min(level+1, 10),
      ['dark_ruins_level'+level+'_complete']: true,
      ['dark_ruins_level'+Math.min(level+1,10)+'_unlocked']: true
    });
    await back(page);
    if (level===8) await page.reload();
  }
  expect((await save(page)).dark_ruins_level11_unlocked).toBeUndefined();
  await launch(page, 10);
});
test('an existing Level 7 win migrates; wrong-stage wins and deaths never advance', async ({page}) => {
  await seedGame(page, {...SEED,dark_ruins_level7_complete:true});
  await launch(page, 8);
  await expect.poll(() => save(page)).toMatchObject({dark_ruins_level8_unlocked:true,dark_ruins_level:8});
  // From the game frame, send a skipped-level result, a mismatched level 6 result, and death.
  await result(page, 10);
  await result(page, 6);
  await result(page, 8, 'dead');
  // Parent-sent message has the right origin but the wrong source.
  await page.evaluate(() => window.postMessage({type:'dark-ruins-result',result:'won',level:8}, location.origin));
  await back(page);
  await launch(page, 8);
  expect(await save(page)).toMatchObject({dark_ruins_level:8,dark_ruins_level7_complete:true});
  expect((await save(page)).dark_ruins_level8_complete).toBeUndefined();
  expect((await save(page)).dark_ruins_level10_complete).toBeUndefined();
});
test('the unlocked-room handoff and actual kitchen hotspot play the same recorded keys', async ({browser}) => {
  const page = await browser.newPage({hasTouch:true,isMobile:true,viewport:{width:844,height:390}});
  try {
    await page.addInitScript(()=>{
      window.playedDoorSounds=[];
      const realPlay=HTMLMediaElement.prototype.play;
      HTMLMediaElement.prototype.play=function(){
        const result=realPlay.call(this);
        if(this.src.endsWith('/godot/door-keys.wav')){
          result.then(()=>window.playedDoorSounds.push({url:this.src,seconds:this.duration}),()=>{});
        }
        return result;
      };
    });
    await seedGame(page,{...SEED,hallway_unlocked:true,hallway_arrival_dialogue_seen:true});
    await page.locator('#continueBtn').tap();
    await page.evaluate(()=>{
      // The 3D door's successful Godot callback invokes this same bridge.
      const button=document.createElement('button');
      button.id='openHallFromGodot';button.textContent='测试房门';
      button.style='position:fixed;top:0;left:0;z-index:10000';
      button.onclick=()=>{window.NULLROOM_LEGACY_STORY.enterHallway();button.remove();};
      document.body.append(button);
    });
    await page.locator('#openHallFromGodot').tap();
    const played=()=>page.evaluate(()=>window.playedDoorSounds);
    await expect.poll(played).toHaveLength(1);
    expect((await played())[0].seconds).toBeCloseTo(.9,1);
    const canvas=await page.locator('#c').boundingBox();
    await page.touchscreen.tap(canvas.x+canvas.width*.88,canvas.y+canvas.height*.50);
    await expect.poll(played).toHaveLength(2);
    expect((await played())[0].url).toBe((await played())[1].url);
  } finally {
    await page.close();
  }
});
