const test=require('node:test'), assert=require('node:assert/strict');
const m=require('../../bell/map.js');
test('first chapter replaces the short original route with five distinct spaces',()=>{
 assert.equal(m.zones.length,5); assert.ok(m.width/960>2*(1100/320));
 assert.equal(new Set(m.zones.map(z=>z.theme)).size,5);
 assert.equal(m.benches.length,4); assert.equal(m.echoes.length,3);
});
test('main route and optional height changes fit a normal jump, and props have solid feet',()=>{
 const p=m.platforms.filter(p=>p.route);
 for(let i=1;i<p.length;i++){
  const a=p[i-1], b=p[i], gap=b.x-(a.x+a.w), dy=a.y-b.y;
  assert.ok(dy<=105 && gap<=Math.min(125,(525+Math.sqrt(525**2-2*1200*dy))/1200*240-38),JSON.stringify({a,b,gap,dy}));
 }
 for(const o of [...m.benches,...m.echoes,...m.enemies,...m.seals,m.exit]){
  assert.ok(m.platforms.some(p=>o.x>=p.x+12 && o.x<=p.x+p.w-12 && p.y===o.y),JSON.stringify(o));
 }
});
