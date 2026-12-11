/* Content preview is opt-in and local to this browser. */
(() => {
  'use strict';
  const isPreview = w => new URLSearchParams(w.location.search).get('text-preview') === '1';
  let changes;
  let preview = false;
  try {
    if (isPreview(globalThis) || (globalThis.parent && isPreview(globalThis.parent))) {
      preview = true;
      const payload = JSON.parse(localStorage.getItem('nullroom.text.overrides.v1') || 'null');
      if (payload?.version === 1 && payload.overrides && typeof payload.overrides === 'object' && !Array.isArray(payload.overrides)) {
        changes = payload.overrides;
      }
    }
  } catch { /* disabled storage or third-party embedding */ }
  globalThis.nullRoomTextPreview = preview;
  globalThis.nullRoomTextStorageKey = key => preview ? 'draft-preview:' + key : key;
  const htmlEntities = {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'};
  globalThis.nullRoomText = (id, original, mode) => {
    const value = changes && Object.hasOwn(changes, id) ? changes[id] : null;
    if (typeof value !== 'string' || value.length > 8000 || value === original) return original;
    if (mode === 'html') return value.replace(/[&<>"']/g, char => htmlEntities[char]);
    if (mode === 'bbcode') return value.replace(/[\[\]]/g, char => char === '[' ? '[lb]' : '[rb]');
    return value;
  };
})();
