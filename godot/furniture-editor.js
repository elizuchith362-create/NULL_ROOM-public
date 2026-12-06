/* NULL ROOM in-page furniture editor. Enabled only with ?editor=1. */
(() => {
  'use strict';
  const params = new URLSearchParams(location.search);
  if (params.get('editor') !== '1') return;
  const style = document.createElement('style');
  style.textContent = `
    #nr-editor{position:fixed;z-index:30;right:10px;top:10px;width:min(360px,calc(100vw - 20px));max-height:calc(100dvh - 20px);overflow:auto;background:rgba(12,15,19,.96);border:1px solid #8b9299;color:#e7e9e8;padding:12px;font:13px/1.45 Arial,sans-serif;box-shadow:0 12px 40px #000b;backdrop-filter:blur(12px);touch-action:pan-y}
    #nr-editor h3{font-size:15px;font-weight:500;letter-spacing:.12em;margin:0 0 8px}#nr-editor .row{display:flex;gap:5px;flex-wrap:wrap;margin:7px 0}#nr-editor button,#nr-editor select{background:#252c32;color:#eee;border:1px solid #66717a;padding:8px 9px;font:12px Arial,sans-serif;min-height:36px}#nr-editor button.active{border-color:#d9b77a;color:#f2d5a1}#nr-editor label{display:grid;grid-template-columns:62px 1fr 54px;gap:7px;align-items:center;margin:7px 0}#nr-editor input[type=range]{width:100%;accent-color:#d7b77d}#nr-editor output{text-align:right;font-variant-numeric:tabular-nums;color:#d7c6a7}#nr-editor .muted{color:#9ca5aa;font-size:11px}#nr-editor .actions{display:grid;grid-template-columns:1fr 1fr;gap:6px}#nr-editor .actions button{width:100%}
  `;
  document.head.appendChild(style);
  const panel=document.createElement('section'); panel.id='nr-editor';
  panel.innerHTML=`
    <h3>NULL ROOM · 家具调试器</h3>
    <div class="muted" id="nr-status">正在连接 3D 场景…</div>
    <div class="row" id="nr-views"><button data-view="front">正面</button><button data-view="side">侧面</button><button data-view="threequarter">45°</button><button data-view="back">背面</button><button data-view="restore_view">返回玩家视角</button></div>
    <div class="row"><select id="nr-target"><option value="cabinet">整个衣柜</option><option value="body">柜体</option><option value="left">左柜门</option><option value="right">右柜门</option></select></div>
    <div id="nr-controls"></div>
    <div class="actions"><button id="nr-reset">重置当前部件</button><button id="nr-save">保存本机参数</button><button id="nr-export">复制参数 JSON</button><button id="nr-close">关闭调试器</button></div>
    <p class="muted">提示：位置单位为米；旋转单位为度；缩放为相对原始比例。调试结果先保存在本机，不会直接改写仓库模型。</p>
  `;
  document.body.appendChild(panel);
  const targetEl=panel.querySelector('#nr-target'), controls=panel.querySelector('#nr-controls'), status=panel.querySelector('#nr-status');
  const names=['X','Y','Z']; const state={target:'left',position:[0,0,0],rotation:[0,0,0],scale:[1,1,1]};
  const storedKey='nullroom_furniture_editor_wardrobe_v1';
  const frame=()=>window.NULLROOM_GODOT_HOST?.getWorldFrame?.();
  const send=cmd=>{const f=frame();if(!f?.contentWindow)return false;f.contentWindow.__NULLROOM_EDITOR_COMMAND=cmd;return true;};
  const ranges=[
    {key:'position',title:'位置偏移',min:-0.5,max:0.5,step:0.005,fmt:v=>v.toFixed(3)+' m'},
    {key:'rotation',title:'旋转',min:-180,max:180,step:1,fmt:v=>v.toFixed(0)+'°'},
    {key:'scale',title:'缩放比例',min:0.5,max:1.5,step:0.01,fmt:v=>v.toFixed(2)+'×'}
  ];
  function buildControls(){
    controls.innerHTML='';
    for(const group of ranges){
      const heading=document.createElement('div');heading.className='muted';heading.textContent=group.title;controls.appendChild(heading);
      group.key==='scale' ? null : null;
      names.forEach((axis,i)=>{
        const label=document.createElement('label');
        label.innerHTML='<span>'+axis+'</span><input type="range"><output></output>';
        const input=label.querySelector('input'), output=label.querySelector('output');
        input.min=group.min;input.max=group.max;input.step=group.step;input.value=state[group.key][i];
        output.textContent=group.fmt(state[group.key][i]);
        input.addEventListener('input',()=>{state[group.key][i]=Number(input.value);output.textContent=group.fmt(state[group.key][i]);apply();});
        controls.appendChild(label);
      });
    }
  }
  function apply(){send({action:'apply',target:state.target,position:state.position,rotation:state.rotation,scale:state.scale});}
  function selectTarget(){
    state.target=targetEl.value;
    const saved=JSON.parse(localStorage.getItem(storedKey)||'{}');
    const v=saved[state.target]||{};
    state.position=v.position||[0,0,0];state.rotation=v.rotation||[0,0,0];state.scale=v.scale||[1,1,1];
    buildControls();apply();
  }
  targetEl.addEventListener('change',selectTarget);
  panel.querySelectorAll('[data-view]').forEach(b=>b.addEventListener('click',()=>{panel.querySelectorAll('[data-view]').forEach(x=>x.classList.toggle('active',x===b));send({action:'view',view:b.dataset.view});}));
  panel.querySelector('[data-view="restore_view"]').addEventListener('click',()=>send({action:'restore_view'}));
  panel.querySelector('#nr-reset').addEventListener('click',()=>{state.position=[0,0,0];state.rotation=[0,0,0];state.scale=[1,1,1];buildControls();send({action:'reset',target:state.target});});
  panel.querySelector('#nr-save').addEventListener('click',()=>{const saved=JSON.parse(localStorage.getItem(storedKey)||'{}');saved[state.target]={position:state.position,rotation:state.rotation,scale:state.scale};localStorage.setItem(storedKey,JSON.stringify(saved));status.textContent='已保存到本机浏览器';});
  panel.querySelector('#nr-export').addEventListener('click',async()=>{const saved=JSON.parse(localStorage.getItem(storedKey)||'{}');saved[state.target]={position:state.position,rotation:state.rotation,scale:state.scale};try{await navigator.clipboard.writeText(JSON.stringify(saved,null,2));status.textContent='参数 JSON 已复制，可以发给开发助手';}catch(e){status.textContent=JSON.stringify(saved);}});
  panel.querySelector('#nr-close').addEventListener('click',()=>{panel.remove();style.remove();});
  buildControls();
  const poll=()=>{const f=frame();if(!f?.contentWindow){status.textContent='等待 3D 场景启动…';return;}const w=f.contentWindow;if(w.__NULLROOM_EDITOR_READY){status.textContent='已连接 · 衣柜调试模式';const saved=JSON.parse(localStorage.getItem(storedKey)||'{}');if(saved.left||saved.right||saved.body||saved.cabinet){const item=saved[state.target];if(item){state.position=item.position||[0,0,0];state.rotation=item.rotation||[0,0,0];state.scale=item.scale||[1,1,1];buildControls();apply();}}clearInterval(timer);}else status.textContent='3D 场景已加载，正在准备模型…';};
  const timer=setInterval(poll,500);poll();
})();
