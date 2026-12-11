'use strict';

const DRAFT_KEY = 'nullroom.text.editor.draft.v1';
const PLAY_KEY = 'nullroom.text.overrides.v1';
const VERSION = 1;
const MAX_IMPORT_BYTES = 4 * 1024 * 1024;
const RESERVED_IDS = new Set(['__proto__', 'constructor', 'prototype']);
const $ = id => document.getElementById(id);
const newDraft = () => Object.create(null);
const asPayload = overrides => ({ version: VERSION, overrides });
const isRecord = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const saneString = value => typeof value === 'string' && value.trim().length > 0;
const own = (dict, key) => Object.hasOwn(dict, key);

let catalog = [];
let byId = new Map();
let draft = newDraft();
let selected = null;

function parseCatalog(value) {
  if (!isRecord(value) || value.version !== VERSION || !Array.isArray(value.entries) || value.entries.length === 0) {
    throw new Error('文本目录不可用或版本不匹配。');
  }
  const seen = new Set();
  for (const entry of value.entries) {
    if (!isRecord(entry) || !saneString(entry.id) || RESERVED_IDS.has(entry.id) || seen.has(entry.id)
        || !saneString(entry.group) || !saneString(entry.label) || typeof entry.text !== 'string') {
      throw new Error('文本目录里有重复编号或无效条目。');
    }
    seen.add(entry.id);
  }
  return value.entries;
}

function parseOverrides(value, { skipMissing = false } = {}) {
  if (!isRecord(value) || value.version !== VERSION || !isRecord(value.overrides)) {
    throw new Error('不是此编辑器支持的 JSON 草稿。');
  }
  const result = newDraft();
  const missing = [];
  for (const [id, text] of Object.entries(value.overrides)) {
    if (RESERVED_IDS.has(id) || typeof text !== 'string' || text.length > 8000) throw new Error('草稿含有无效条目。');
    const original = byId.get(id);
    if (!original) {
      if (!skipMissing) throw new Error('当前文本目录没有这个编号：' + id);
      missing.push(id);
      continue;
    }
    if (text !== original.text) result[id] = text;
  }
  return { result, missing };
}

function announce(message, error = false) {
  const target = $(error ? 'error' : 'notice');
  const other = $(error ? 'notice' : 'error');
  other.hidden = true;
  other.textContent = '';
  target.textContent = message;
  target.hidden = !message;
}

function persistDraft() {
  try {
    localStorage.setItem(DRAFT_KEY, JSON.stringify(asPayload(draft)));
    $('save-status').textContent = '草稿已保存在此浏览器';
  } catch {
    $('save-status').textContent = '浏览器无法保存，刷新前请先导出 JSON';
  }
}

function loadDraft() {
  let raw;
  try {
    raw = localStorage.getItem(DRAFT_KEY);
  } catch {
    $('save-status').textContent = '浏览器未允许保存；请用 JSON 备份';
    return;
  }
  if (raw === null) return;
  try {
    const { result, missing } = parseOverrides(JSON.parse(raw), { skipMissing: true });
    draft = result;
    $('save-status').textContent = '已载入此浏览器的草稿';
    if (missing.length) announce('旧草稿中的 ' + missing.length + ' 条文字不在当前目录中，未载入。');
  } catch {
    announce('无法读取此浏览器的旧草稿。你可以导入另一个 JSON 备份。', true);
  }
}

function activeText(entry) {
  return own(draft, entry.id) ? draft[entry.id] : entry.text;
}

function normalized(value) {
  return value.normalize('NFKC').toLowerCase();
}

function renderList() {
  const terms = normalized($('search').value.trim()).split(/\s+/u).filter(Boolean);
  const group = $('group').value;
  const changedOnly = $('changed-only').checked;
  const list = document.createDocumentFragment();
  let found = 0;
  for (const entry of catalog) {
    if ((group && entry.group !== group) || (changedOnly && !own(draft, entry.id))) continue;
    if (terms.length) {
      const haystack = normalized([entry.id, entry.group, entry.label, entry.text, activeText(entry)].join(' '));
      if (terms.some(term => !haystack.includes(term))) continue;
    }

    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'entry';
    button.dataset.id = entry.id;
    button.setAttribute('aria-pressed', String(entry === selected));
    const title = document.createElement('span');
    const context = document.createElement('small');
    title.textContent = entry.label;
    context.textContent = entry.group + (own(draft, entry.id) ? ' · 已修改' : '');
    button.append(title, context);
    list.append(button);
    found++;
  }
  $('entry-list').replaceChildren(list);
  $('match-count').textContent = found ? '找到 ' + found + ' 条' : '没有找到匹配文本，试试其他词或分组。';
}

function updateEditorStatus() {
  const changed = selected && own(draft, selected.id);
  const text = selected ? activeText(selected) : '';
  $('preview').textContent = text;
  $('entry-state').textContent = changed ? '已修改' : '默认';
  $('character-count').textContent = Array.from(text).length + ' 字符';
  $('reset-entry').disabled = !changed;
  const count = Object.keys(draft).length;
  $('total-changes').textContent = count + ' 条已修改';
  $('reset-all').disabled = !count;
}

function showEntry(entry) {
  selected = entry;
  $('entry-title').textContent = entry.label;
  $('entry-group').textContent = entry.group;
  $('entry-id').textContent = entry.id;
  $('text').value = activeText(entry);
  $('original').textContent = entry.text;
  $('selected').hidden = false;
  updateEditorStatus();
}

function updateChanged(entry, value) {
  if (value === entry.text) delete draft[entry.id];
  else draft[entry.id] = value;
  persistDraft();
  updateEditorStatus();
}

function exportDraft() {
  const text = JSON.stringify(asPayload(draft), null, 2) + '\n';
  const url = URL.createObjectURL(new Blob([text], { type: 'application/json;charset=utf-8' }));
  const link = document.createElement('a');
  link.href = url;
  link.download = 'NULL_ROOM-文本草稿.json';
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
  announce('已生成 JSON 下载。可留作备份或交给项目负责人合入。');
}

function ask(title, copy, action) {
  const dialog = $('confirm');
  if (typeof dialog.showModal !== 'function') return Promise.resolve(window.confirm(title + '\n' + copy));
  $('confirm-title').textContent = title;
  $('confirm-copy').textContent = copy;
  $('confirm-choice').textContent = action;
  return new Promise(resolve => {
    $('cancel').onclick = () => dialog.close('cancel');
    $('confirm-choice').onclick = () => dialog.close('confirm');
    dialog.addEventListener('close', () => resolve(dialog.returnValue === 'confirm'), { once: true });
    dialog.returnValue = '';
    dialog.showModal();
  });
}

async function importDraft(file) {
  if (!file) return;
  try {
    if (file.size > MAX_IMPORT_BYTES) throw new Error('文件超过 4 MB。');
    let value;
    try {
      value = JSON.parse((await file.text()).replace(/^\uFEFF/, ''));
    } catch {
      throw new Error('文件不是有效的 JSON。');
    }
    const { result } = parseOverrides(value);
    if (Object.keys(draft).length && !(await ask('替换当前草稿？', '导入会替换当前编辑草稿，不会更改已应用的试玩文本。你可以先导出再导入。', '确认导入'))) return;
    draft = result;
    persistDraft();
    showEntry(selected);
    renderList();
    announce('已导入 ' + Object.keys(result).length + ' 条修改。点击「应用到本机试玩」后才能在游戏中看到。');
  } catch (error) {
    announce('导入失败：' + (error instanceof Error ? error.message : '无法读取文件。'), true);
  }
}

function applyPreview() {
  try {
    if (Object.keys(draft).length) {
      localStorage.setItem(PLAY_KEY, JSON.stringify(asPayload(draft)));
      announce('试玩文本已更新。打开游戏，或刷新已打开的试玩页。公开版没有修改。');
    } else {
      localStorage.removeItem(PLAY_KEY);
      announce('本机试玩已恢复默认文本。若已打开游戏，请刷新。');
    }
  } catch {
    announce('浏览器不允许保存试玩文本。草稿仍可通过 JSON 导出。', true);
  }
}

function bind() {
  $('search').addEventListener('input', renderList);
  $('group').addEventListener('change', renderList);
  $('changed-only').addEventListener('change', renderList);
  $('entry-list').addEventListener('click', event => {
    const target = event.target.closest('button[data-id]');
    if (!target) return;
    const entry = byId.get(target.dataset.id);
    if (!entry) return;
    $('entry-list').querySelector('[aria-pressed="true"]')?.setAttribute('aria-pressed', 'false');
    target.setAttribute('aria-pressed', 'true');
    showEntry(entry);
    if (matchMedia('(max-width: 48rem)').matches) {
      $('entry-title').focus({ preventScroll: true });
      $('entry-title').scrollIntoView({ block: 'start' });
    }
  });
  $('text').addEventListener('input', () => {
    const wasChanged = own(draft, selected.id);
    updateChanged(selected, $('text').value);
    if (wasChanged !== own(draft, selected.id) || $('search').value.trim()) renderList();
  });
  $('apply').addEventListener('click', applyPreview);
  $('export').addEventListener('click', exportDraft);
  $('import-button').addEventListener('click', () => $('import').click());
  $('import').addEventListener('change', () => {
    const file = $('import').files[0];
    $('import').value = '';
    void importDraft(file);
  });
  $('reset-entry').addEventListener('click', () => {
    updateChanged(selected, selected.text);
    showEntry(selected);
    renderList();
    announce('已恢复这条草稿的默认文本。试玩需重新应用。');
  });
  $('reset-all').addEventListener('click', async () => {
    if (!(await ask('恢复全部默认文本？', '这会清除当前浏览器的编辑草稿。公开版不变，已应用的本机试玩文本需重新应用才会重置。', '确认恢复'))) return;
    draft = newDraft();
    persistDraft();
    renderList();
    showEntry(selected);
    announce('草稿已全部恢复默认。点击「应用到本机试玩」也可恢复试玩文本。');
  });
}

async function start() {
  try {
    const response = await fetch('./catalog.json', { credentials: 'omit', cache: 'no-cache' });
    if (!response.ok) throw new Error('无法加载文本目录（HTTP ' + response.status + '）。');
    catalog = parseCatalog(await response.json());
    byId = new Map(catalog.map(entry => [entry.id, entry]));
    for (const group of new Set(catalog.map(entry => entry.group))) {
      const option = document.createElement('option');
      option.value = group;
      option.textContent = group;
      $('group').append(option);
    }
    $('catalog-total').textContent = catalog.length + ' 条';
    loadDraft();
    showEntry(catalog[0]);
    renderList();
    bind();
    $('load-status').hidden = true;
    $('workspace').hidden = false;
    $('backup').hidden = false;
    $('import-button').disabled = false;
    $('export').disabled = false;
  } catch (error) {
    $('load-status').textContent = '文本目录读取失败。请刷新或稍后重试。' + (error instanceof Error ? ' ' + error.message : '');
  }
}

void start();
