extends RefCounted

# Browser builds receive authored text via the same-origin parent. Native and
# direct engine launches use the packaged base copy, with no network or storage.
static var _resolved: Dictionary = {}
static var _preview_enabled: Variant = null

static func lookup(key: String, fallback: String) -> String:
	if not OS.has_feature("web"):
		return fallback
	if _preview_enabled == null:
		_preview_enabled = bool(JavaScriptBridge.eval("try { window.parent.nullRoomTextPreview === true } catch (_) { false }", true))
	if not _preview_enabled:
		return fallback
	if _resolved.has(key):
		return _resolved[key]
	var script := "(function(key,base){try{var p=window.parent;if(p&&typeof p.nullRoomText==='function')return p.nullRoomText(key,base);}catch(e){}return base;})("
	script += JSON.stringify(key) + "," + JSON.stringify(fallback) + ")"
	var value: Variant = JavaScriptBridge.eval(script, true)
	var result: String = value if value is String else fallback
	_resolved[key] = result
	return result
