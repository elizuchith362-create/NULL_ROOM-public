const assert=require('node:assert/strict'),test=require('node:test');
const {map}=require('../../bell/retro-map.js');
test('new route is longer than the original, with a safe floor path and optional upper routes',()=>{
 assert.ok(map.width>=2600);
 assert.equal(map.zones.length,5);assert.equal(map.benches.length,4);assert.equal(map.echoes.length,3);
 const floor=map.platforms.filter(p=>p.ground);
 assert.ok(floor.length>=8);
 for(let i=1;i<floor.length;i++){
  const p=floor[i-1],n=floor[i],gap=n.x-p.x-p.w;
  assert.equal(n.y,p.y);assert.ok(gap>=0&&gap<=26,'reachable gap '+gap);
 }
 for(const p of [...map.benches,...map.echoes])assert.ok(map.platforms.some(f=>f.y===p.y&&p.x>=f.x+8&&p.x<=f.x+f.w-8));
 for(const h of map.hazards)assert.ok(!map.benches.some(p=>p.x>=h.x-19&&p.x<=h.x+h.w+19));
 assert.ok(!map.enemies.some(e=>map.benches.some(p=>Math.abs(e.x-p.x)<e.range+38)));
});
