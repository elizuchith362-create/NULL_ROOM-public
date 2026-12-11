const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
test('native interactions and mirror branch data are routed to the one world dialog on Web',()=>{
  const gd=fs.readFileSync('.github/workflows/main_world.gd','utf8');
  assert.match(gd,/func _show_interaction_text[\s\S]*?_open_host_dialogue\(/);
  assert.match(gd,/func _show_mirror_choice_dialogue[\s\S]*?_open_host_dialogue\(/);
  const page=fs.readFileSync('index.html','utf8');
  assert.equal((page.match(/id="dialogueOverlay"/g)||[]).length,1);
  assert.match(page,/NULLROOM_WORLD_DIALOGUE[\s\S]*?DialogueBox\.start/);
});
