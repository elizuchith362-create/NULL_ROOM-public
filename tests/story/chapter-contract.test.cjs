const assert=require('node:assert/strict');
const fs=require('node:fs');
const test=require('node:test');
const host=fs.readFileSync('index.html','utf8');
const gd=fs.readFileSync('.github/workflows/main_world.gd','utf8');
test('3D door reaches the chapter-four side rooms, but only after unlock',()=>{
  assert.match(gd,/_legacy_story_flag\("hallway_unlocked"\) and _call_legacy_story\("enterHallway"\)/);
  assert.match(host,/enterHallway\(\) \{[\s\S]*?hallway_unlocked[\s\S]*?switchScene\('hallway'\)/);
});
test('chapter-only wardrobe and terminal beats use the shared story renderer',()=>{
  for(const name of ['startWardrobeChapterEvent','startComputerChapter4Event','startMirrorChapterEvent','startPatchChapterEvent','startFinalRoomEvent']){
    assert.match(host,new RegExp('function '+name+'\\(\\)[\\s\\S]*?startRoomScene\\('),name);
  }
  assert.match(host,/章节事件只使用新版对话框/);
});
