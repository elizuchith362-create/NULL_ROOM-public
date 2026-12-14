extends RefCounted

const Preferences := preload("res://look_settings.gd")
const SECTION := "graphics"
const KEY := "native_ui"

# Old saves did not have this field; never treat a corrupt or absent value
# as consent to downsample the interface.
static func enabled() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(Preferences.FILE) != OK:
		return true
	var value: Variant = cfg.get_value(SECTION, KEY, true)
	return value if value is bool else true


static func save(value: bool) -> bool:
	var cfg := ConfigFile.new()
	var error := cfg.load(Preferences.FILE)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_warning("Could not read the current settings; preserving the file.")
		return false
	cfg.set_value(SECTION, KEY, value)
	if cfg.save(Preferences.FILE) != OK:
		push_warning("Could not save the interface resolution preference.")
		return false
	return true


# The existing selector supplies the same font and colour as the other
# title settings, even when opened inside the paused bedroom.
static func extend_row(graphics: Control, accent: Color, click: Callable) -> Control:
	var rows := VBoxContainer.new()
	rows.name = "QualityAndNativeUi"
	rows.add_theme_constant_override("separation", 4)
	rows.add_child(graphics)
	var caption := graphics.get_child(0) as Label
	var toggle := CheckButton.new()
	toggle.name = "NativeInterfaceResolution"
	toggle.text = "UI 与文字保持原分辨率"
	toggle.custom_minimum_size.y = 46
	toggle.button_pressed = enabled()
	toggle.add_theme_font_override("font", caption.get_theme_font("font"))
	toggle.add_theme_font_size_override("font_size", caption.get_theme_font_size("font_size"))
	toggle.add_theme_color_override("font_color", caption.get_theme_color("font_color"))
	toggle.add_theme_color_override("font_pressed_color", caption.get_theme_color("font_color"))
	toggle.add_theme_color_override("font_hover_pressed_color", accent)
	toggle.add_theme_color_override("font_hover_color", accent)
	toggle.add_theme_color_override("button_checked_color", accent)
	toggle.add_theme_color_override("button_unchecked_color", caption.get_theme_color("font_color"))
	var spacing := StyleBoxEmpty.new()
	spacing.content_margin_right = 4.0
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		toggle.add_theme_stylebox_override(state, spacing)
	toggle.toggled.connect(_change_native_interface.bind(toggle, click))
	rows.add_child(toggle)
	return rows


static func _change_native_interface(value: bool, toggle: CheckButton, click: Callable) -> void:
	if save(value):
		click.call()
	else:
		toggle.set_pressed_no_signal(not value)
