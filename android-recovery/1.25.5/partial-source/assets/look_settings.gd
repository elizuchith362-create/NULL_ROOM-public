extends RefCounted
## Keep the shipped reader and its defaults. Only replace its in-place CFG writers.
const Original := preload("res://look_reader.gd")
const Store := preload("res://native_persistence.gd")
const FILE = Original.FILE
const SECTION = Original.SECTION
const MINIMUM = Original.MINIMUM
const MAXIMUM = Original.MAXIMUM
const DEFAULT = Original.DEFAULT

static func key(touch: bool) -> String:
	return Original.key(touch)

static func percent(touch: bool) -> float:
	return Original.percent(touch)

static func graphics_quality() -> int:
	return Original.graphics_quality()

static func save_percent(touch: bool, value: float) -> void:
	Store.set_preference(SECTION, key(touch), clampf(value, MINIMUM, MAXIMUM))

static func save_graphics_quality(value: int) -> void:
	Store.set_preference("graphics", "quality", clampi(value, 0, 2))
