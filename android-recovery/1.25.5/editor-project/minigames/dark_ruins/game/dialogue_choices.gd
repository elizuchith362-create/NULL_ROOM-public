extends RefCounted

const OVERRIDES: = {}

const FACES: = {}

const NEXT: = "继续"

static func apply_overrides(kind: String, pages: Array, opts: Dictionary = OVERRIDES, faces: Dictionary = FACES) -> Array:
	var result: = pages.duplicate(true)
	for idx in result.size():
		var key: = "%s:%d" % [kind, idx + 1]
		var page: Dictionary = result[idx]
		if faces.has(key): page.hero_expression = faces[key]
		if not opts.has(key): continue
		page.options = opts[key].duplicate()
		page.reply_echo = idx + 1 < result.size() and String(page.next) == String(result[idx + 1].text)
		if page.options.is_empty() and idx + 1 < result.size(): page.next = NEXT
	return result
