const assert = require('node:assert/strict');
const fs = require('node:fs');
const test = require('node:test');
const vm = require('node:vm');
const host = fs.readFileSync('index.html','utf8');
const functions = host.slice(host.indexOf('function level7Available('),host.indexOf('function postGameActive('));
function boot(initial={}) {
  const data={...initial}, attrs={'data-src':'dark_ruins_v4.html'};
  const env={SaveManager:{data,get:key=>data[key],set:(key,value)=>data[key]=value,save:()=>{}},
    gameFrameEl:{getAttribute:key=>attrs[key],setAttribute:(key,value)=>attrs[key]=value},activeLateStage:null,useBellEdition:false};
  vm.createContext(env);
  vm.runInContext(functions,env);
  return {env,data,attrs};
}
test('existing Level 7 wins enter Level 8 without overwriting unrelated fields',()=>{
  const {env,data,attrs}=boot({dark_ruins_level7_complete:true,dark_ruins_level:7,other:'keep'});
  env.ensureGameFrameSource();
  assert.equal(attrs.src,'dark_ruins_level7.html?level=8');
  assert.equal(data.other,'keep');
  assert.equal(data.dark_ruins_level8_unlocked,true);
});
test('a cleared predecessor unlocks the next level, with terminal replay at 10',()=>{
  for(let level=7;level<=10;level++){
    const {env,attrs}=boot(level<10?{['dark_ruins_level'+level+'_complete']:true}:{dark_ruins_level10_complete:true});
    env.ensureGameFrameSource();
    assert.equal(attrs.src,'dark_ruins_level7.html?level='+Math.min(level+1,10));
  }
});
test('unsatisfied legacy saves still enter the original runtime',()=>{
  const {env,attrs}=boot({dark_ruins_level:6});
  env.ensureGameFrameSource();
  assert.equal(attrs.src,'dark_ruins_v4.html');
});
