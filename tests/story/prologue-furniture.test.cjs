const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
test('Web prologue opens the original furniture DialogueUI while Godot remains visible',()=>{
 const page=fs.readFileSync('index.html','utf8');
 const godot=fs.readFileSync('.github/workflows/main_world.gd','utf8');
 assert.match(page,/function playOpeningStory[\s\S]*?startRoomScene\('opening'/);
 assert.match(page,/__NULLROOM_FURNITURE_DIALOGUE_REQUEST/);
 assert.match(godot,/func _process_furniture_chapter_dialogue[\s\S]*?dialogue_ui\.start_dialogue/);
 assert.doesNotMatch(godot,/_open_host_dialogue\(/);
});
