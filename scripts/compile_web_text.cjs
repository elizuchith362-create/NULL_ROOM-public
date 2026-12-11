/* Compile authored browser copy only. Do not wrap game state, coordinates, or IDs. */
'use strict';
const {parse} = require('acorn');
const fs = require('node:fs');
const [input, output, addFile, defaultsFile] = process.argv.slice(2);
const defaults = JSON.parse(fs.readFileSync(defaultsFile, 'utf8'));
const crypto = require('node:crypto');
const path = require('node:path');
const entries = new Map();
const cjk = /[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]/u;
const encode = value => JSON.stringify(value).replace(/</g, '\\u003c');
const html = value => value.replace(/[&<>"']/g, char => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'})[char]);
const titleKeys = new Set(['titleBrand','continueBtn','newGameBtn','settingsBtn','quitBtn','settingsHeading','settingsAudio','settingsMoveMode','resetSaveBtn','settingsClose','exitPanelTitle','exitReturnBtn','rotate']);
const roomData = new Set(['bedroomZones','hallwayZones','kitchenZones']);
const rooms = {startHallwayArrivalDialogue:'走廊',startKitchenFridgeEvent:'厨房与冰箱',startMirrorChapterEvent:'镜子',startPatchChapterEvent:'电脑与补丁',startFinalRoomEvent:'尾声',startClockChapterEvent:'时钟',startWardrobeChapterEvent:'衣柜',startComputerChapter4Event:'电脑与补丁',showHallwayUnlockEvent:'走廊',startPrologueDialogue:'序章',playOpeningStory:'序章'};
const functionName = new Set(['showMageLines','talkToMage','talkToMageLevel3','startBossPreFightDialogue','triggerGate','collectLevel7Secret','showEnd','start','updateBossTextOverlay','updateParkourUI','checkLandingInteractions','showMagicSelect','showLevel6ParkourSelect','updateMagicUI','finishMageDialogue','createLevel7Map']);
const storyConsts = new Set(['BOSS_PRE_FIGHT_DRAFT','IRON_OATH_TEXT','LEVEL7_MAP','LEVEL6_NARRATIVE','magicInfo','parkourInfo']);
const whitelistedCall = new Set(['showEventToast','setPanelText','showTitleLoading','showMageLines','showEnd','pixelText','setBossOverlayText','alert','confirm']);
const authoredProps = new Set(['hint','text','speaker','line','reply','choice','desc','label','action','newTarget','glitchTarget','afterText','message','title','sub','description','tagline','caption','oldTarget','prefix','meta']);
const add = (ns, group, label, text) => {
  const id = ns + '.' + crypto.createHash('sha256').update(text).digest('hex').slice(0,16);
  if (!entries.has(id)) entries.set(id,{id,group,label,text:defaults[id] ?? text});
  return id;
};
function inspect(ast, script, isRoom, isBridge, isExpansion=false) {
  const edits=[];
  function walk(node, stack) {
    const previous = stack.at(-1);
    const prop = propNode => propNode.key?.name ?? propNode.key?.value;
    const selected = element => element?.type === 'Literal' && typeof element.value === 'string';
    const simpleTemplate = node.type === 'TemplateLiteral' && node.expressions.length === 0;
    const text = selected(node) ? node.value : simpleTemplate ? node.quasis[0].value.cooked : null;
    if (text && node.end !== undefined) {
      if (selected(node) && /^nullroom_(?:(?:save|magic|level6|parkour|secondary|ch1|event_checkpoint|test_restore|move_mode))/.test(text) &&
          !(previous?.type === 'Property' && previous.key === node)) {
        edits.push([node.start,node.end,`globalThis.nullRoomTextStorageKey(${encode(text)})`]);
      } else {
        const pool = [node,...stack.slice().reverse()];
        const named = pool.find(x=>x.type==='FunctionDeclaration' && x.id)?.id?.name;
        const variable = pool.find(x=>x.type==='VariableDeclarator')?.id?.name;
        const validProperty = pool.some((x,i)=>x.type==='Property' && x.value === pool[i-1] && authoredProps.has(prop(x)));
        const innerProp = previous?.type==='Property' && previous.value===node ? prop(previous) : '';
        const inComparison = pool.some(x=>x.type==='SwitchCase' && x.test===node || x.type==='BinaryExpression' && ['===','!==','==','!=','in','instanceof'].includes(x.operator) && (x.left===node||x.right===node));
        const isKey = previous?.type==='Property' && previous.key===node;
        const isLogic = pool.some((x,i)=>x.type==='ConditionalExpression' && x.test===pool[i-1] || x.type==='CallExpression' && ['get','set','startsWith','endsWith','includes','getElementById','querySelector','log','warn','error','dispatchEvent','createElement'].includes(x.callee.property?.name));
        const sink = pool.find((x,i)=>x.type==='AssignmentExpression' && x.right===pool[i-1] && ['textContent','innerText','title','ariaLabel'].includes(x.left.property?.name));
        const sinkId = sink?.left.object?.arguments?.[0]?.value;
        const callSink = pool.find((x,i)=> x.type==='CallExpression' && whitelistedCall.has(x.callee.name) && x.arguments.includes(pool[i-1]));
        const inBranchCopy = pool.some(x => x.type === 'ArrayExpression') && ((isRoom && /^start.*(?:Event|Dialogue)$/.test(named||'')) || (!isRoom && /^talkToMage/.test(named||'')));
        const title = isRoom && (titleKeys.has(sinkId) || /^syncAudio|^syncMove|Title|Settings/.test(named||''));
        const isRoomCode = isRoom && !isBridge;
        const stageLabel = isRoomCode && named==='lateStageLaunchLabel';
        const lateMapCopy = isExpansion===true && variable==='stages';
        const bellCopy = isExpansion==='bell' && (['labels','zones'].includes(variable) || !!pool.find(x=>x.type==='CallExpression' && ['announce','showPanel','safeText'].includes(x.callee.name)));
        const safeEnglish = (lateMapCopy && innerProp==='title') || (bellCopy && innerProp==='tag') || ['speaker','meta'].includes(innerProp) || text==='NULL ROOM' || (text.startsWith('DARK RUINS / ') && !!sink);
        const isNumericLabel = /^\d+(?:[.:]\d+)*$/.test(text);
        const good = (cjk.test(text)||safeEnglish) && !isNumericLabel && !isKey && !inComparison && !isLogic &&
          (sink || callSink || validProperty || stageLabel || lateMapCopy || bellCopy || inBranchCopy || storyConsts.has(variable) || (isRoomCode && /^start.*(?:Prologue|Intro|Event|Dialogue)/.test(named||'') && !/[{}]/.test(text)) ||
          (isRoomCode && roomData.has(variable) && innerProp==='name') ||
          (!isRoom && functionName.has(named) && !/^(createLevel7Map|start)$/.test(named)) ||
          (!isRoom && /^(?:text|subtitle|banner|hint|tip|cue|stageLabel|levelName|status|heading)$/i.test(variable||'')));
        if (good) {
          let topic = isBridge ? '网页 · 卧室加载' : isRoom
            ? (title ? '网页 · 标题与设置' : '主世界 · ' + (rooms[named] || (roomData.has(variable) ? {bedroomZones:'卧室调查',hallwayZones:'走廊',kitchenZones:'厨房与冰箱'}[variable] : /Prologue|Intro/.test(named||'') ? '序章' : '事件与提示')))
            : 'DARK RUINS · '+(isExpansion==='bell' ? '重制第 1 关 · 蚀钟庭' : isExpansion ? '第 8 至 10 关' : /Level7|SECTION|LEVEL7/.test((named||'')+' '+(variable||'')) ? '第 7 关' : /Boss|BOSS|IRON/.test((named||'')+' '+(variable||'')) ? '首领' : /Mage|Gate/.test(named||'') || sinkId==='gatetext' ? '剧情与通关' : '界面与提示');
          let mode = '';
          // Map names and descriptions can also feed templated HTML. Keep those fields
          // uneditable unless all of their destinations are known plain-text sinks.
          if ((['magicInfo','parkourInfo'].includes(variable) && innerProp==='name')) mode='html';
          const id = add(isRoomCode ? 'room.web' : (isBridge ? 'room.loader' : 'ruins'),topic,String(sinkId||named||variable||innerProp||'画面文字'),text);
          const fallback = defaults[id] === undefined ? text :
            (mode === 'html' ? html(defaults[id]) : defaults[id]);
          edits.push([node.start,node.end,`globalThis.nullRoomText(${encode(id)},${encode(fallback)}${mode ? ','+encode(mode) : ''})`]);
        }
      }
    }
    if (node.type==='TemplateLiteral' && node.expressions.length) {
      const setter=stack.find(x=>x.type==='AssignmentExpression' &&
        ['textContent','innerText','title'].includes(x.left.property?.name));
      const isHTML=stack.some(x=>x.type==='AssignmentExpression' && x.left.property?.name==='innerHTML');
      if (setter || isHTML) for (const part of node.quasis) {
        const text=part.value.cooked;
        if (!text || !cjk.test(text) || (isHTML && /[<>]/.test(text))) continue;
        const in2d=!isRoom;
        const id=add(in2d?'ruins':isBridge?'room.loader':'room.web',
          in2d?'DARK RUINS · 界面与提示':'主世界 · 事件与提示','动态提示（固定部分）',text);
        const value=defaults[id]===undefined?text:isHTML?html(defaults[id]):defaults[id];
        edits.push([part.start,part.end,'${globalThis.nullRoomText('+encode(id)+','+encode(value)+(isHTML?',"html"':'')+')}']);
      }
    }
    const next=[...stack,node];
    for (const value of Object.values(node)) {
      if (Array.isArray(value)) {for (const child of value) if(child?.type) walk(child,next);}
      else if(value?.type) walk(value,next);
    }
  }
  walk(ast,[]);
  let result=script;
  for (const [a,b,replacement] of edits.sort((a,b)=>b[0]-a[0])) result=result.slice(0,a)+replacement+result.slice(b);
  parse(result,{ecmaVersion:'latest',sourceType:'script'});
  return result;
}
function replaceHTML(content, isRoom) {
  let inRaw = false, rawTag='', staticEdits=[];
  const texts = /<!--[^]*?-->|<([a-z][\w:-]*)\b(?:"[^"]*"|'[^']*'|[^'">])*>|<\/([a-z][\w:-]*)\s*>|[^<]+|</gi;
  const elements=[];
  let result = '';
  for (const token of content.matchAll(texts)) {
    let [str, opening, closing] = token;
    if (inRaw) {
      if(closing?.toLowerCase()===rawTag){inRaw=false;rawTag='';}
    } else if (opening) {
      opening=opening.toLowerCase();
      if (!['script','style'].includes(opening)) {
        str=str.replace(/\b(title|aria-label|alt|placeholder)="([^"&]+)"/g,(full,attribute,text)=>{
          if (!cjk.test(text)) return full;
          const id=add(isRoom?'room.web':'ruins',isRoom?'网页 · 辅助标签':'DARK RUINS · 辅助标签',attribute,text);
          return attribute+'="'+html(defaults[id]??text)+'" data-nr-'+attribute+'="'+id+'"';
        });
      }
      if (['script','style'].includes(opening)) {inRaw=true;rawTag=opening;}
      else if (!/^(?:area|base|br|col|embed|hr|img|input|link|meta|param|source|track|wbr)$/.test(opening)) {
        const idMatch = str.match(/\bid="([^"]+)"/);
        elements.push({tag:opening, id:idMatch?.[1]});
      }
    } else if (closing) {
      const position=elements.map(e=>e.tag).lastIndexOf(closing.toLowerCase());
      if(position>=0) elements.splice(position);
    } else if (/^[^<]/.test(str)) {
      const current=elements.at(-1);
      const stripped=str.trim();
      if (current && (cjk.test(stripped) || /^(?:DARK RUINS|NULL ROOM)(?:[ /—]|$)/.test(stripped)) &&
          !stripped.includes('&') && !['html','head','body','svg'].includes(current.tag)) {
        const ns=isRoom?'room.web':'ruins';
        const id = add(ns, isRoom ? (titleKeys.has(current.id)||current.tag==='title' ? '网页 · 标题与设置':'主世界 · 事件与提示') : 'DARK RUINS · 界面与提示',current.id||current.tag,stripped);
        const fallback = defaults[id] ?? stripped;
        const first=str.search(/\S/);
        const last=first+stripped.length;
        if (current.tag==='title') {
          staticEdits.push(`document.title=globalThis.nullRoomText(${encode(id)},document.title);`);
          str=str.slice(0,first)+html(fallback)+str.slice(last);
        } else {
          str=str.slice(0,first)+`<span data-nr-text="${id}">${html(fallback)}</span>`+str.slice(last);
        }
      }
    }
    result+=str;
  }
  return {result,staticEdits};
}
for (const page of ['index.html','dark_ruins_v4.html','dark_ruins_level7.html']) {
  const isRoom=page==='index.html';
  const source=fs.readFileSync(path.join(input,page),'utf8');
  let {result,staticEdits}=replaceHTML(source,isRoom);
  result = result.replace(/<script>([^]*?)<\/script>/g,(_,source)=>{
    const compiled=inspect(parse(source,{ecmaVersion:'latest',sourceType:'script'}),source,isRoom,false);
    return `<script>${compiled}</script>`;
  });
  const applyStatic = `<script>${staticEdits.join('')}
  for(const node of document.querySelectorAll('[data-nr-text]'))
    node.textContent=globalThis.nullRoomText(node.dataset.nrText,node.textContent);
  for(const attr of ['title','aria-label','alt','placeholder'])
    for(const node of document.querySelectorAll('[data-nr-'+attr+']'))
      node.setAttribute(attr,globalThis.nullRoomText(node.getAttribute('data-nr-'+attr),node.getAttribute(attr)));
  </script>`;
  if (!result.includes('<script>')) throw Error('missing game script ' + page);
  result = result.replace('<script>',applyStatic+'<script>');
  // Stage metadata is evaluated by an external script before the inline game runtime.
  result = result.replace(/<script\b/, '<script src="godot/nullroom_text_preview.js"></script><script');
  fs.writeFileSync(path.join(output,page),result);
}
const expansionFile = 'dark_ruins_late_levels.js';
if (fs.existsSync(path.join(input,expansionFile))) {
  const source=fs.readFileSync(path.join(input,expansionFile),'utf8');
  fs.writeFileSync(path.join(output,expansionFile),inspect(parse(source,{ecmaVersion:'latest',sourceType:'script'}),source,false,false,true));
}
const bellPage = 'bell/index.html';
if (fs.existsSync(path.join(input,bellPage))) {
  const {result,staticEdits} = replaceHTML(fs.readFileSync(path.join(input,bellPage),'utf8'),false);
  const staticScript = `<script>${staticEdits.join('')}
  for(const el of document.querySelectorAll('[data-nr-text]'))
    el.textContent=globalThis.nullRoomText(el.dataset.nrText,el.textContent);
  for(const attr of ['title','aria-label','alt','placeholder'])
    for(const el of document.querySelectorAll('[data-nr-'+attr+']'))
      el.setAttribute(attr,globalThis.nullRoomText(el.getAttribute('data-nr-'+attr),el.getAttribute(attr)));
  </script>`;
  fs.writeFileSync(path.join(output,bellPage),result.replace('</body>',staticScript+'</body>'));
  for (const file of ['bell/map.js','bell/play.js']) {
    const source=fs.readFileSync(path.join(input,file),'utf8');
    fs.writeFileSync(path.join(output,file),inspect(parse(source,{ecmaVersion:'latest',sourceType:'script'}),source,false,false,'bell'));
  }
}
const retroMap = 'bell/retro-map.js';
if (fs.existsSync(path.join(input,retroMap))) {
  const source=fs.readFileSync(path.join(input,retroMap),'utf8');
  fs.writeFileSync(path.join(output,retroMap),inspect(parse(source,{ecmaVersion:'latest',sourceType:'script'}),source,false,false,'bell'));
}
const outputJS = path.join(output,'godot/nullroom_godot_host.js');
const bridge=fs.readFileSync(outputJS,'utf8');
fs.writeFileSync(outputJS,inspect(parse(bridge,{ecmaVersion:'latest',sourceType:'script'}),bridge,true,true));
fs.writeFileSync(addFile,JSON.stringify([...entries.values()]));
