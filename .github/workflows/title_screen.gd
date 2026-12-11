extends Control

signal continue_requested
signal new_game_requested
signal settings_requested
signal quit_requested
signal sound_enabled_changed(enabled: bool)

const MAIN_GAME_SCENE_PATH := "res://main_world.tscn"
const BACKGROUND_TEXTURE: Texture2D = preload("res://title-screen-rural-pixel-horror-clean.png")
const MENU_CLICK_SOUND: AudioStream = preload("res://Audio/BedroomFoley/title-menu-click.wav")
const TEXT_COLOR := Color("#b9c1d6")
const GOLD := Color("#f4c986")
const TITLE_COLOR := Color("#e9edf7")

var title_font: SystemFont
var menu_font: SystemFont
var menu_buttons: Array[Button] = []
var menu_dots: Array[Panel] = []
var selected_index := -1
var sound_enabled := true
var flicker_tween: Tween
var sound_button: Button
var menu_row: HBoxContainer
var settings_overlay: ColorRect
var master_volume_label: Label
var title_menu_locked := false


func _ready() -> void:
	# The browser version already has its own HTML title screen and SaveManager.
	# Load the original world here so the HTML host still receives world-ready.
	if OS.has_feature("web"):
		get_tree().call_deferred("change_scene_to_file", MAIN_GAME_SCENE_PATH)
		return

	_create_fonts()
	_build_background()
	_build_atmosphere()
	_build_title()
	_build_menu()
	_build_sound_toggle()
	continue_requested.connect(_launch_main_world)
	new_game_requested.connect(_launch_main_world)
	quit_requested.connect(_quit_game)
	sound_enabled_changed.connect(_set_master_audio_enabled)
	settings_requested.connect(_show_settings)
	_load_audio_settings()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func _create_fonts() -> void:
	title_font = SystemFont.new()
	title_font.font_names = PackedStringArray([
		"Cormorant Garamond",
		"Cormorant",
		"Georgia",
		"serif"
	])
	title_font.font_weight = 300
	title_font.allow_system_fallback = true

	menu_font = SystemFont.new()
	menu_font.font_names = PackedStringArray([
		"Noto Serif SC",
		"Noto Serif CJK SC",
		"Source Han Serif SC",
		"Songti SC",
		"serif"
	])
	menu_font.font_weight = 400
	menu_font.allow_system_fallback = true


func _build_background() -> void:
	var background := TextureRect.new()
	background.name = "NightRoadBackground"
	background.texture = BACKGROUND_TEXTURE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)


func _build_atmosphere() -> void:
	var tint := ColorRect.new()
	tint.name = "DarkTint"
	tint.color = Color(0.008, 0.012, 0.030, 0.22)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tint)

	var vignette := ColorRect.new()
	vignette.name = "VignetteAndBottomFade"
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vignette_shader := Shader.new()
	vignette_shader.code = """
shader_type canvas_item;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.08, 0.96);
	float vignette = smoothstep(0.20, 0.82, length(centered));
	float bottom_fade = smoothstep(0.49, 0.99, UV.y);
	float alpha = clamp(vignette * 0.40 + bottom_fade * 0.53, 0.0, 0.76);
	COLOR = vec4(vec3(0.003, 0.006, 0.018), alpha);
}
"""
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = vignette_shader
	vignette.material = vignette_material
	add_child(vignette)

	var scanlines := ColorRect.new()
	scanlines.name = "SubtleScanlines"
	scanlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scanlines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scan_shader := Shader.new()
	scan_shader.code = """
shader_type canvas_item;

void fragment() {
	float line_value = 0.5 + 0.5 * sin(UV.y * 720.0 * 3.14159265);
	float alpha = (1.0 - line_value) * 0.028;
	COLOR = vec4(vec3(0.0), alpha);
}
"""
	var scan_material := ShaderMaterial.new()
	scan_material.shader = scan_shader
	scanlines.material = scan_material
	add_child(scanlines)


func _build_title() -> void:
	var title := Label.new()
	title.name = "GameTitle"
	title.text = "N\u2009U\u2009L\u2009L\u2002R\u2009O\u2009O\u2009M"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", title_font)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.anchor_left = 0.04
	title.anchor_right = 0.96
	title.anchor_top = 0.125
	title.anchor_bottom = 0.315
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)

	var rule := ColorRect.new()
	rule.name = "TitleRule"
	rule.color = Color(0.73, 0.77, 0.88, 0.18)
	rule.anchor_left = 0.5
	rule.anchor_right = 0.5
	rule.anchor_top = 0.355
	rule.anchor_bottom = 0.355
	rule.offset_left = -280
	rule.offset_right = 280
	rule.offset_bottom = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)


func _build_menu() -> void:
	var menu_host := CenterContainer.new()
	menu_host.name = "MenuCenter"
	menu_host.anchor_left = 0.025
	menu_host.anchor_right = 0.975
	menu_host.anchor_top = 0.805
	menu_host.anchor_bottom = 0.945
	add_child(menu_host)

	menu_row = HBoxContainer.new()
	menu_row.name = "MenuButtons"
	menu_row.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_host.add_child(menu_row)

	var labels := ["继续", "新游戏", "设置", "离开"]
	var names := ["ContinueButton", "NewGameButton", "SettingsButton", "QuitButton"]
	for index in range(labels.size()):
		var button := Button.new()
		button.name = names[index]
		button.text = _track_chinese(labels[index])
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", menu_font)
		button.add_theme_color_override("font_color", TEXT_COLOR)
		button.add_theme_color_override("font_hover_color", GOLD)
		button.add_theme_color_override("font_pressed_color", GOLD)
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.pressed.connect(_on_menu_pressed.bind(index))
		menu_row.add_child(button)
		menu_buttons.append(button)

		var dot := Panel.new()
		dot.name = "SelectionDot"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.anchor_left = 0.5
		dot.anchor_right = 0.5
		dot.anchor_top = 0.0
		dot.anchor_bottom = 0.0
		dot.offset_left = -3
		dot.offset_right = 3
		dot.offset_top = 4
		dot.offset_bottom = 10
		var dot_style := StyleBoxFlat.new()
		dot_style.bg_color = GOLD
		dot_style.set_corner_radius_all(3)
		dot_style.shadow_color = Color(0.96, 0.79, 0.53, 0.78)
		dot_style.shadow_size = 10
		dot_style.shadow_offset = Vector2.ZERO
		dot.add_theme_stylebox_override("panel", dot_style)
		dot.visible = false
		button.add_child(dot)
		menu_dots.append(dot)


func _build_sound_toggle() -> void:
	sound_button = Button.new()
	sound_button.name = "SoundToggle"
	sound_button.text = "声音"
	sound_button.tooltip_text = "声音：开"
	sound_button.flat = true
	sound_button.focus_mode = Control.FOCUS_NONE
	sound_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sound_button.add_theme_color_override("font_color", TEXT_COLOR)
	sound_button.add_theme_color_override("font_hover_color", GOLD)
	sound_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	sound_button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	sound_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	sound_button.anchor_left = 1.0
	sound_button.anchor_right = 1.0
	sound_button.anchor_top = 1.0
	sound_button.anchor_bottom = 1.0
	add_child(sound_button)
	sound_button.pressed.connect(_on_sound_toggle_pressed)


func _apply_responsive_layout() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var scale_factor := clampf(minf(viewport_size.x / 1280.0, viewport_size.y / 720.0), 0.45, 1.55)
	var title_size := clampi(roundi(94.0 * scale_factor), 38, 145)
	var menu_size := clampi(roundi(22.0 * scale_factor), 13, 34)

	var title := get_node_or_null("GameTitle") as Label
	if title:
		title.add_theme_font_size_override("font_size", title_size)

	menu_row.add_theme_constant_override("separation", roundi(50.0 * scale_factor))
	for button in menu_buttons:
		button.add_theme_font_size_override("font_size", menu_size)
		button.custom_minimum_size = Vector2(132.0 * scale_factor, maxf(44.0, 60.0 * scale_factor))

	sound_button.add_theme_font_size_override("font_size", roundi(18.0 * scale_factor))
	sound_button.custom_minimum_size = Vector2(52.0 * scale_factor, 52.0 * scale_factor)
	sound_button.offset_left = -76.0 * scale_factor
	sound_button.offset_right = -24.0 * scale_factor
	sound_button.offset_top = -72.0 * scale_factor
	sound_button.offset_bottom = -20.0 * scale_factor


func _track_chinese(value: String) -> String:
	var tracked := ""
	for index in range(value.length()):
		if index > 0:
			tracked += "\u2009\u2009"
		tracked += value.substr(index, 1)
	return tracked


func _play_title_menu_click() -> void:
	if not sound_enabled:
		return
	# A root-level one-shot can finish through the change to the bedroom scene.
	var cue := get_tree().root.get_node_or_null("TitleMenuClick") as AudioStreamPlayer
	if cue == null:
		cue = AudioStreamPlayer.new()
		cue.name = "TitleMenuClick"
		cue.stream = MENU_CLICK_SOUND
		cue.volume_db = -5.0
		get_tree().root.add_child(cue)
		cue.finished.connect(cue.queue_free, CONNECT_ONE_SHOT)
	cue.play()


func _set_title_menu_locked(locked: bool) -> void:
	title_menu_locked = locked
	for button in menu_buttons:
		button.disabled = locked
	sound_button.disabled = locked


func _on_menu_pressed(index: int) -> void:
	if title_menu_locked or index < 0 or index >= menu_buttons.size() or menu_buttons[index].disabled:
		return
	_set_title_menu_locked(true)
	_play_title_menu_click()
	_set_selected(index)
	match index:
		0:
			continue_requested.emit()
		1:
			new_game_requested.emit()
		2:
			settings_requested.emit()
		3:
			quit_requested.emit()


func _set_selected(index: int) -> void:
	selected_index = clampi(index, 0, menu_buttons.size() - 1)
	_stop_flicker()
	for item_index in range(menu_buttons.size()):
		var is_selected := item_index == selected_index
		menu_buttons[item_index].add_theme_color_override(
			"font_color",
			GOLD if is_selected else TEXT_COLOR
		)
		menu_dots[item_index].visible = is_selected
	if selected_index >= 0:
		_start_flicker()


func _start_flicker() -> void:
	if selected_index < 0 or selected_index >= menu_dots.size():
		return
	var dot := menu_dots[selected_index]
	dot.modulate.a = 1.0
	flicker_tween = create_tween().set_loops()
	flicker_tween.tween_interval(1.85)
	flicker_tween.tween_property(dot, "modulate:a", 0.34, 0.14)
	flicker_tween.tween_property(dot, "modulate:a", 1.0, 0.18)
	flicker_tween.tween_interval(2.83)


func _stop_flicker() -> void:
	if flicker_tween and flicker_tween.is_running():
		flicker_tween.kill()
	for dot in menu_dots:
		dot.modulate.a = 1.0


func _on_sound_toggle_pressed() -> void:
	if title_menu_locked:
		return
	sound_enabled = not sound_enabled
	sound_button.text = "声音" if sound_enabled else "静音"
	sound_button.tooltip_text = "声音：开" if sound_enabled else "声音：关"
	sound_enabled_changed.emit(sound_enabled)
	_play_title_menu_click()
	_save_audio_setting("enabled", sound_enabled)


func _set_master_audio_enabled(enabled: bool) -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_mute(master_bus, not enabled)


func _load_audio_settings() -> void:
	var settings := ConfigFile.new()
	var settings_loaded := settings.load("user://nullroom_settings.cfg") == OK
	if settings_loaded:
		sound_enabled = bool(settings.get_value("audio", "enabled", true))

	var master_bus := AudioServer.get_bus_index("Master")
	var volume_percent := 100.0
	if master_bus >= 0:
		volume_percent = clampf(db_to_linear(AudioServer.get_bus_volume_db(master_bus)) * 100.0, 0.0, 100.0)
	if settings_loaded:
		volume_percent = clampf(float(settings.get_value("audio", "master_volume_percent", volume_percent)), 0.0, 100.0)

	if master_bus >= 0:
		AudioServer.set_bus_mute(master_bus, not sound_enabled)
		AudioServer.set_bus_volume_db(master_bus, -80.0 if volume_percent <= 0.0 else linear_to_db(volume_percent / 100.0))

	if is_instance_valid(sound_button):
		sound_button.text = "声音" if sound_enabled else "静音"
		sound_button.tooltip_text = "声音：开" if sound_enabled else "声音：关"


func _save_audio_setting(setting_name: String, value: Variant) -> void:
	var settings := ConfigFile.new()
	settings.load("user://nullroom_settings.cfg")
	settings.set_value("audio", setting_name, value)
	var error := settings.save("user://nullroom_settings.cfg")
	if error != OK:
		push_warning("NULL ROOM could not save audio setting %s (error %d)." % [setting_name, error])


func _show_settings() -> void:
	if is_instance_valid(settings_overlay):
		return

	settings_overlay = ColorRect.new()
	settings_overlay.name = "SettingsOverlay"
	settings_overlay.color = Color(0.0, 0.0, 0.0, 0.78)
	settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(settings_overlay)

	var panel := PanelContainer.new()
	panel.name = "SettingsPanel"
	var viewport_size := get_viewport_rect().size
	var panel_width := minf(440.0, maxf(220.0, viewport_size.x - 32.0))
	var panel_height := minf(220.0, maxf(176.0, viewport_size.y - 32.0))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -panel_width * 0.5
	panel.offset_right = panel_width * 0.5
	panel.offset_top = -panel_height * 0.5
	panel.offset_bottom = panel_height * 0.5

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#10151e")
	panel_style.border_color = Color("#7f8998")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(5)
	panel_style.content_margin_left = 22.0
	panel_style.content_margin_right = 22.0
	panel_style.content_margin_top = 20.0
	panel_style.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", panel_style)
	settings_overlay.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	panel.add_child(layout)

	var heading := Label.new()
	heading.text = "设置"
	heading.add_theme_font_override("font", menu_font)
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", TITLE_COLOR)
	layout.add_child(heading)

	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 12)
	layout.add_child(volume_row)

	var volume_title := Label.new()
	volume_title.text = "主音量"
	volume_title.custom_minimum_size.x = 72.0
	volume_title.add_theme_font_override("font", menu_font)
	volume_title.add_theme_color_override("font_color", TEXT_COLOR)
	volume_row.add_child(volume_title)

	var volume_slider := HSlider.new()
	volume_slider.name = "MasterVolumeSlider"
	volume_slider.min_value = 0.0
	volume_slider.max_value = 100.0
	volume_slider.step = 1.0
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.custom_minimum_size = Vector2(100.0, 30.0)
	volume_slider.value = _get_master_volume_percent()
	volume_row.add_child(volume_slider)

	master_volume_label = Label.new()
	master_volume_label.name = "MasterVolumeValue"
	master_volume_label.text = "%d%%" % roundi(volume_slider.value)
	master_volume_label.custom_minimum_size.x = 44.0
	master_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	master_volume_label.add_theme_color_override("font_color", GOLD)
	volume_row.add_child(master_volume_label)
	volume_slider.value_changed.connect(_on_master_volume_changed)

	var close_row := HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(close_row)

	var close_button := Button.new()
	close_button.name = "SettingsBackButton"
	close_button.text = "返回"
	close_button.custom_minimum_size = Vector2(104.0, 42.0)
	close_button.add_theme_font_override("font", menu_font)
	close_button.pressed.connect(_close_settings)
	close_row.add_child(close_button)


func _get_master_volume_percent() -> float:
	var settings := ConfigFile.new()
	if settings.load("user://nullroom_settings.cfg") == OK:
		return clampf(float(settings.get_value("audio", "master_volume_percent", 100.0)), 0.0, 100.0)

	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		return clampf(db_to_linear(AudioServer.get_bus_volume_db(master_bus)) * 100.0, 0.0, 100.0)
	return 100.0


func _on_master_volume_changed(value: float) -> void:
	if is_instance_valid(master_volume_label):
		master_volume_label.text = "%d%%" % roundi(value)

	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, -80.0 if value <= 0.0 else linear_to_db(value / 100.0))

	_save_audio_setting("master_volume_percent", value)


func _close_settings() -> void:
	if is_instance_valid(settings_overlay):
		_play_title_menu_click()
		settings_overlay.hide()
		settings_overlay.queue_free()
		_set_title_menu_locked(false)
	settings_overlay = null
	master_volume_label = null


func _launch_main_world() -> void:
	var error := get_tree().change_scene_to_file(MAIN_GAME_SCENE_PATH)
	if error != OK:
		_set_title_menu_locked(false)
		push_error("NULL ROOM could not load %s (error %d)" % [MAIN_GAME_SCENE_PATH, error])


func _quit_game() -> void:
	var cue := get_tree().root.get_node_or_null("TitleMenuClick") as AudioStreamPlayer
	if sound_enabled and cue != null and cue.playing:
		await cue.finished
	get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_ESCAPE and is_instance_valid(settings_overlay):
		_close_settings()
		get_viewport().set_input_as_handled()
		return
	if title_menu_locked:
		return

	match key_event.keycode:
		KEY_LEFT:
			_move_selection(-1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT:
			_move_selection(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			var target_index := selected_index if selected_index >= 0 else 0
			_on_menu_pressed(target_index)
			get_viewport().set_input_as_handled()


func _move_selection(direction: int) -> void:
	var next_index := 0
	if selected_index >= 0:
		next_index = posmod(selected_index + direction, menu_buttons.size())
	elif direction < 0:
		next_index = menu_buttons.size() - 1
	_set_selected(next_index)
