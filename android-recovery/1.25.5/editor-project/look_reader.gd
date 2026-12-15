extends RefCounted

const FILE: = "user://nullroom_settings.cfg"
const SECTION: = "controls"
const MINIMUM: = 50.0
const MAXIMUM: = 200.0
const DEFAULT: = 100.0

static func key(touch: bool) -> String:
	return "touch_look_percent" if touch else "mouse_look_percent"

static func percent(touch: bool) -> float:
	var cfg: = ConfigFile.new()
	if cfg.load(FILE) != OK:
		return DEFAULT
	var value: Variant = cfg.get_value(SECTION, key(touch), DEFAULT)
	if not (value is float or value is int) or not is_finite(float(value)):
		return DEFAULT
	return clampf(float(value), MINIMUM, MAXIMUM)

static func save_percent(touch: bool, value: float) -> void :
	var cfg: = ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value(SECTION, key(touch), clampf(value, MINIMUM, MAXIMUM))
	if cfg.save(FILE) != OK:
		push_warning("NULL ROOM could not store look sensitivity.")

static func graphics_quality() -> int:
	var cfg: = ConfigFile.new()
	if cfg.load(FILE) != OK:
		return 1
	var value: Variant = cfg.get_value("graphics", "quality", 1)
	return clampi(value, 0, 2) if value is int else 1

static func save_graphics_quality(value: int) -> void :
	var cfg: = ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("graphics", "quality", clampi(value, 0, 2))
	if cfg.save(FILE) != OK:
		push_warning("NULL ROOM could not store graphic quality.")
