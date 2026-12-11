const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const test = require('node:test');

const runtime = () => fs.readFileSync('godot/nullroom_text_preview.js', 'utf8');
function load(stored, search = '') {
  const context = vm.createContext({
    location: {search}, URLSearchParams,
    localStorage: {getItem(key) { assert.equal(key, 'nullroom.text.overrides.v1'); return stored; }}
  });
  vm.runInContext(runtime(), context);
  return context.nullRoomText;
}
test('edits only take effect in an explicit preview', () => {
  const value = JSON.stringify({version:1,overrides:{'test.a':'新台词'}});
  assert.equal(load(value)('test.a','原文'), '原文');
  assert.equal(load(value,'?text-preview=1')('test.a','原文'), '新台词');
});
test('malformed input fails closed and strings remain plain or escaped as requested', () => {
  const string = '<img onclick="oops">[img]';
  const edit = load(JSON.stringify({version:1,overrides:{'test.a':string,'test.b':7,'test.c':''}}), '?text-preview=1');
  assert.equal(edit('test.a','原文'), string);
  assert.equal(edit('test.a','原文','html'), '&lt;img onclick=&quot;oops&quot;&gt;[img]');
  assert.equal(edit('test.a','原文','bbcode'), '<img onclick="oops">[lb]img[rb]');
  assert.equal(edit('test.b','原文'), '原文');
  assert.equal(edit('test.c','原文'), '');
  assert.equal(load('bad','?text-preview=1')('test.a','原文'), '原文');
});
