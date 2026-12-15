extends Control

const MenuArt = preload("res://title_menu_art.gd")
const Loading = preload("res://native_loading.gd")
const LookSettings = preload("res://look_settings.gd")
const NullRoomAuthorText = preload("res://nullroom_author_text.gd")

signal continue_requested
signal new_game_requested
signal settings_requested
signal quit_requested
signal sound_enabled_changed(enabled: bool)

const MAIN_GAME_SCENE_PATH: = "res://main_world.tscn"
const TitleExterior = preload("res://title_exterior.gd")
const RoadAudio = preload("res://title_road_audio.gd")
const MENU_CLICK_SOUND: AudioStream = preload("res://Audio/BedroomFoley/title-menu-click.wav")
const TEXT_COLOR: = Color("#c2cbd0")
const GOLD: = Color("#efc78d")
const TITLE_COLOR: = Color("#f0ede2")

var title_font: Font
var wordmark: Control
var sound_art: MenuArt
var menu_text: Font
var setting_panel: PanelContainer
var menu_font: Font
var menu_buttons: Array[Button] = []
var menu_dots: Array[Control] = []
var selected_index: = 0
var sound_enabled: = true
var flicker_tween: Tween
var sound_button: Button
var menu_row: VBoxContainer
var settings_overlay: ColorRect
var master_volume_label: Label
var title_menu_locked: = false
var road_audio: Node
var road_audio_suspended: = false
var road_audio_focused: = true


func _ready() -> void :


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
	new_game_requested.connect(_launch_main_world.bind(true))
	quit_requested.connect(_quit_game)
	sound_enabled_changed.connect(_set_master_audio_enabled)
	settings_requested.connect(_show_settings)
	_load_audio_settings()
	_build_road_audio()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func _build_road_audio() -> void :
	var traffic: = get_node_or_null("NightRoadBackground/TitleTraffic")
	if traffic == null:
		return
	road_audio = RoadAudio.new()
	road_audio.name = "TitleRoadAudio"
	add_child(road_audio)
	road_audio.call("setup", traffic)
	_sync_road_audio()


func _sync_road_audio() -> void :
	if is_instance_valid(road_audio):
		road_audio.call("set_enabled", sound_enabled and not road_audio_suspended and road_audio_focused)


func _suspend_road_audio(suspended: bool) -> void :
	road_audio_suspended = suspended
	_sync_road_audio()


func _notification(what: int) -> void :
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		road_audio_focused = false
		_sync_road_audio()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		road_audio_focused = true
		_sync_road_audio()


func _create_fonts() -> void :

	title_font = preload("res://minigames/dark_ruins/fonts/title.otf")
	menu_font = preload("res://assets/fonts/null_room_cjk_ui_subset.ttf")
	var tracking: = FontVariation.new()
	tracking.base_font = menu_font
	tracking.spacing_glyph = 5
	menu_text = tracking


func _build_background() -> void :
	var background: = TitleExterior.new()
	background.name = "NightRoadBackground"
	add_child(background)


func _build_atmosphere() -> void :
	var grade: = ColorRect.new()
	grade.name = "SideLightFalloff"
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader: = Shader.new()
	shader.code = "\nshader_type canvas_item;\nvoid fragment(){\n\tfloat left = 1.0-smoothstep(0.08,0.53,UV.x);\n\tfloat edge = smoothstep(0.32,0.74,length((UV-0.5)*vec2(1.0,0.87)));\n\tfloat base = smoothstep(0.86,1.0,UV.y);\n\tCOLOR = vec4(vec3(0.011,0.020,0.028),min(0.79,0.04+left*.67+edge*.11+base*.20));\n}\n"








	var look: = ShaderMaterial.new()
	look.shader = shader
	grade.material = look
	add_child(grade)


func _build_title() -> void :
	wordmark = MenuArt.new(MenuArt.Motif.WORDMARK, title_font)
	wordmark.name = "GameTitle"
	add_child(wordmark)


func _menu_surface(fill: Color, border: Color, inset: float = 14.0) -> StyleBoxFlat:
	var box: = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.border_width_bottom = 1
	box.content_margin_left = inset
	box.content_margin_right = 12.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 3.0
	return box


func _style_action(button: Button, accent: bool = false) -> void :
	button.add_theme_font_override("font", menu_font)
	button.add_theme_color_override("font_color", GOLD if accent else TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", TITLE_COLOR)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_disabled_color", Color("#697779"))
	button.add_theme_color_override("font_focus_color", TITLE_COLOR)
	button.add_theme_stylebox_override("normal", _menu_surface(Color.TRANSPARENT, Color(0.7, 0.77, 0.81, 0.25)))
	button.add_theme_stylebox_override("hover", _menu_surface(Color(0.21, 0.22, 0.23, 0.42), GOLD))
	button.add_theme_stylebox_override("pressed", _menu_surface(Color(0.19, 0.2, 0.21, 0.46), GOLD))
	button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", _menu_surface(Color.TRANSPARENT, GOLD))


func _style_option(button: Button) -> void :
	button.add_theme_font_override("font", menu_text)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_pressed_color", TITLE_COLOR)
	button.add_theme_color_override("font_disabled_color", Color("#7d888c"))
	button.add_theme_color_override("font_outline_color", Color(0.012, 0.025, 0.028, 0.5))
	button.add_theme_constant_override("outline_size", 2)
	var clear: = StyleBoxEmpty.new()
	clear.content_margin_left = 31.0
	clear.content_margin_right = 4.0
	for state in ["normal", "focus", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, clear)


func _show_option(i: int, active: bool) -> void :
	var option: = menu_buttons[i]
	option.add_theme_color_override("font_color", GOLD if active else TEXT_COLOR)
	menu_dots[i].visible = active
	option.get_node("Underlight").visible = active


func _build_menu() -> void :
	menu_row = VBoxContainer.new()
	menu_row.name = "MenuButtons"
	add_child(menu_row)
	var labels: = [NullRoomAuthorText.lookup("room.godot.7c9691192f1b7340", "继续"), NullRoomAuthorText.lookup("room.godot.2ba8dfe936829531", "新游戏"), NullRoomAuthorText.lookup("room.godot.df3d58c7d84b85f2", "设置"), NullRoomAuthorText.lookup("room.godot.7345ed45ce936fff", "离开")]
	var names: = ["ContinueButton", "NewGameButton", "SettingsButton", "QuitButton"]
	for index in labels.size():
		var button: = Button.new()
		button.name = names[index]
		button.text = labels[index]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_option(button)
		button.pressed.connect(_on_menu_pressed.bind(index))
		button.mouse_entered.connect( func():
			if not title_menu_locked:
				_set_selected(index)
		)
		menu_row.add_child(button)
		menu_buttons.append(button)
		var marker: = MenuArt.new(MenuArt.Motif.THRESHOLD)
		marker.name = "SelectionMarker"
		marker.anchor_top = 0.5
		marker.anchor_bottom = 0.5
		marker.offset_top = -11.0
		marker.offset_bottom = 11.0
		marker.offset_right = 21.0
		button.add_child(marker)
		menu_dots.append(marker)
		var rule: = TextureRect.new()
		rule.name = "Underlight"
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rule.anchor_top = 0.5
		rule.anchor_bottom = 0.5
		rule.offset_top = 16.0
		rule.offset_bottom = 17.0
		rule.offset_left = 32.0
		rule.anchor_right = 0.98
		var wash: = GradientTexture1D.new()
		wash.width = 128
		wash.gradient = Gradient.new()
		wash.gradient.colors = PackedColorArray([Color(1.0, 0.81, 0.52, 0.62), Color(1.0, 0.78, 0.46, 0.0)])
		rule.texture = wash
		button.add_child(rule)
		_show_option(index, index == selected_index)


func _build_sound_toggle() -> void :
	sound_button = Button.new()
	sound_button.name = "SoundToggle"
	sound_button.text = NullRoomAuthorText.lookup("room.godot.473400815c0f687d", "声音")
	sound_button.tooltip_text = NullRoomAuthorText.lookup("room.godot.3dfef12808ea2de2", "声音：开")
	_style_option(sound_button)
	sound_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	sound_button.add_theme_font_override("font", menu_font)
	sound_button.add_theme_color_override("font_color", TEXT_COLOR)
	sound_art = MenuArt.new(MenuArt.Motif.SOUND)
	sound_art.name = "Waveform"
	sound_art.anchor_top = 0.5
	sound_art.anchor_bottom = 0.5
	sound_art.offset_top = -8.0
	sound_art.offset_bottom = 8.0
	sound_art.offset_left = 4.0
	sound_art.offset_right = 24.0
	sound_button.add_child(sound_art)
	sound_button.focus_mode = Control.FOCUS_NONE
	sound_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sound_button.anchor_left = 1.0
	sound_button.anchor_right = 1.0
	sound_button.anchor_top = 1.0
	sound_button.anchor_bottom = 1.0
	add_child(sound_button)
	sound_button.pressed.connect(_on_sound_toggle_pressed)


func _apply_responsive_layout() -> void :
	var viewport_size: = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var unit: = clampf(minf(viewport_size.x / 960.0, viewport_size.y / 540.0), 0.5, 1.7)
	var x: = maxf(28.0, viewport_size.x * 0.075)
	var row_height: = maxf(44.0, 48.0 * unit)
	var gap: = roundi(2.0 * unit)
	var menu_width: = clampf(182.0 * unit, 144.0, viewport_size.x * 0.34)
	var word_height: = 111.0 * unit
	var stack: = row_height * 4.0 + 3.0 * gap
	var space: = clampf(viewport_size.y * 0.093, 16.0, 61.0 * unit)
	var top: = maxf(12.0, (viewport_size.y - stack - space - word_height) * 0.46)
	wordmark.position = Vector2(x, top).round()
	wordmark.size = Vector2(229.0 * unit, word_height)
	menu_row.position = Vector2(x, minf(top + word_height + space, viewport_size.y - stack - 16.0)).round()
	menu_row.size = Vector2(menu_width, stack)
	menu_row.add_theme_constant_override("separation", gap)
	for button in menu_buttons:
		button.add_theme_font_size_override("font_size", maxi(16, roundi(18.0 * unit)))
		button.custom_minimum_size = Vector2(menu_width, row_height)
	var toggle_width: = maxf(80.0, 82.0 * unit)
	var toggle_height: = maxf(44.0, 46.0 * unit)
	sound_button.add_theme_font_size_override("font_size", maxi(14, roundi(14.0 * unit)))
	sound_button.custom_minimum_size = Vector2(toggle_width, toggle_height)
	var safe_right: = maxf(22.0, viewport_size.x * 0.032)
	sound_button.offset_left = - safe_right - toggle_width
	sound_button.offset_right = - safe_right
	sound_button.offset_bottom = - maxf(16.0, viewport_size.y * 0.035)
	sound_button.offset_top = sound_button.offset_bottom - toggle_height
	if is_instance_valid(setting_panel):
		_position_settings()


func _position_settings() -> void :
	var viewport_size: = get_viewport_rect().size
	var width: = minf(430.0, viewport_size.x - 48.0)
	setting_panel.position = Vector2(minf(viewport_size.x * 0.072, (viewport_size.x - width) * 0.5), maxf(8.0, (viewport_size.y - 326.0) * 0.48)).round()
	setting_panel.size = Vector2(width, 326.0)


func _set_menu_visibility(show_menu: bool) -> void :
	for node in [wordmark, menu_row, sound_button]:
		node.visible = show_menu


func _play_title_menu_click() -> void :
	if not sound_enabled:
		return

	var cue: = get_tree().root.get_node_or_null("TitleMenuClick") as AudioStreamPlayer
	if cue == null:
		cue = AudioStreamPlayer.new()
		cue.name = "TitleMenuClick"
		cue.stream = MENU_CLICK_SOUND
		cue.volume_db = -5.0
		get_tree().root.add_child(cue)
		cue.finished.connect(cue.queue_free, CONNECT_ONE_SHOT)
	cue.play()


func _set_title_menu_locked(locked: bool) -> void :
	title_menu_locked = locked
	for button in menu_buttons:
		button.disabled = locked
	sound_button.disabled = locked


func _on_menu_pressed(index: int) -> void :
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


func _set_selected(index: int) -> void :
	selected_index = clampi(index, 0, menu_buttons.size() - 1)
	if flicker_tween and flicker_tween.is_running():
		flicker_tween.kill()
	for item_index in menu_buttons.size():
		var active: = item_index == selected_index
		_show_option(item_index, active)
		menu_dots[item_index].modulate.a = 1.0
	var bar: = menu_dots[selected_index]
	bar.modulate.a = 0.32
	flicker_tween = create_tween()
	flicker_tween.tween_property(bar, "modulate:a", 1.0, 0.15)


func _on_sound_toggle_pressed() -> void :
	if title_menu_locked:
		return
	sound_enabled = not sound_enabled
	sound_art.audible = sound_enabled
	sound_art.queue_redraw()
	sound_button.text = NullRoomAuthorText.lookup("room.godot.473400815c0f687d", "声音") if sound_enabled else NullRoomAuthorText.lookup("room.godot.7db2e189ecb01065", "静音")
	sound_button.tooltip_text = NullRoomAuthorText.lookup("room.godot.3dfef12808ea2de2", "声音：开") if sound_enabled else NullRoomAuthorText.lookup("room.godot.e6fe772b94a820f3", "声音：关")
	sound_enabled_changed.emit(sound_enabled)
	_play_title_menu_click()
	_save_audio_setting("enabled", sound_enabled)


func _set_master_audio_enabled(enabled: bool) -> void :
	var master_bus: = AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_mute(master_bus, not enabled)
	_sync_road_audio()


func _load_audio_settings() -> void :
	var settings: = ConfigFile.new()
	var settings_loaded: = settings.load("user://nullroom_settings.cfg") == OK
	if settings_loaded:
		sound_enabled = bool(settings.get_value("audio", "enabled", true))

	var master_bus: = AudioServer.get_bus_index("Master")
	var volume_percent: = 100.0
	if master_bus >= 0:
		volume_percent = clampf(db_to_linear(AudioServer.get_bus_volume_db(master_bus)) * 100.0, 0.0, 100.0)
	if settings_loaded:
		volume_percent = clampf(float(settings.get_value("audio", "master_volume_percent", volume_percent)), 0.0, 100.0)

	if master_bus >= 0:
		AudioServer.set_bus_mute(master_bus, not sound_enabled)
		AudioServer.set_bus_volume_db(master_bus, -80.0 if volume_percent <= 0.0 else linear_to_db(volume_percent / 100.0))

	if is_instance_valid(sound_button):
		sound_art.audible = sound_enabled
		sound_art.queue_redraw()
		sound_button.text = NullRoomAuthorText.lookup("room.godot.473400815c0f687d", "声音") if sound_enabled else NullRoomAuthorText.lookup("room.godot.7db2e189ecb01065", "静音")
		sound_button.tooltip_text = NullRoomAuthorText.lookup("room.godot.3dfef12808ea2de2", "声音：开") if sound_enabled else NullRoomAuthorText.lookup("room.godot.e6fe772b94a820f3", "声音：关")


func _save_audio_setting(setting_name: String, value: Variant) -> void :
	var settings: = ConfigFile.new()
	settings.load("user://nullroom_settings.cfg")
	settings.set_value("audio", setting_name, value)
	var error: = settings.save("user://nullroom_settings.cfg")
	if error != OK:
		push_warning("NULL ROOM could not save audio setting %s (error %d)." % [setting_name, error])


func _show_settings() -> void :
	if is_instance_valid(settings_overlay):
		return

	_set_menu_visibility(false)
	settings_overlay = ColorRect.new()
	settings_overlay.name = "SettingsOverlay"
	settings_overlay.color = Color(0.012, 0.021, 0.028, 0.21)
	settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(settings_overlay)

	setting_panel = PanelContainer.new()
	setting_panel.name = "SettingsPanel"
	var panel_style: = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.016, 0.027, 0.037, 0.75)
	panel_style.border_color = Color(0.77, 0.79, 0.77, 0.22)
	panel_style.border_width_top = 1
	panel_style.border_width_bottom = 1
	panel_style.content_margin_left = 21.0
	panel_style.content_margin_right = 21.0
	panel_style.content_margin_top = 17.0
	panel_style.content_margin_bottom = 17.0
	setting_panel.add_theme_stylebox_override("panel", panel_style)
	settings_overlay.add_child(setting_panel)
	_position_settings()
	var layout: = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 11)
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	setting_panel.add_child(layout)
	var head: = HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	layout.add_child(head)
	var threshold: = MenuArt.new(MenuArt.Motif.THRESHOLD)
	threshold.custom_minimum_size = Vector2(21.0, 23.0)
	threshold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(threshold)
	var heading: = Label.new()
	heading.text = NullRoomAuthorText.lookup("room.godot.df3d58c7d84b85f2", "设置")
	heading.add_theme_font_override("font", menu_text)
	heading.add_theme_font_size_override("font_size", 23)
	heading.add_theme_color_override("font_color", TITLE_COLOR)
	head.add_child(heading)
	var divider: = ColorRect.new()
	divider.color = Color(0.77, 0.79, 0.77, 0.24)
	divider.custom_minimum_size.y = 1.0
	layout.add_child(divider)

	var volume_row: = HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 12)
	layout.add_child(volume_row)

	var volume_title: = Label.new()
	volume_title.text = NullRoomAuthorText.lookup("room.godot.fd7ecb4b3597a769", "主音量")
	volume_title.custom_minimum_size.x = 92.0
	volume_title.add_theme_font_override("font", menu_font)
	volume_title.add_theme_color_override("font_color", TEXT_COLOR)
	volume_row.add_child(volume_title)

	var volume_slider: = HSlider.new()
	volume_slider.name = "MasterVolumeSlider"
	volume_slider.min_value = 0.0
	volume_slider.max_value = 100.0
	volume_slider.step = 1.0
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.custom_minimum_size = Vector2(80.0, 46.0)
	_style_slider(volume_slider)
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
	layout.add_child(_make_look_settings(_uses_touch_look()))
	layout.add_child(_make_quality_settings())

	var close_row: = HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(close_row)

	var close_button: = Button.new()
	close_button.name = "SettingsBackButton"
	close_button.text = NullRoomAuthorText.lookup("room.godot.572cf45ba43634b3", "返回")
	close_button.custom_minimum_size = Vector2(104.0, 46.0)
	_style_action(close_button, true)
	close_button.pressed.connect(_close_settings)
	close_row.add_child(close_button)
	volume_slider.grab_focus()


func _uses_touch_look() -> bool:
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()


func _make_look_settings(touch: bool) -> Control:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var caption: = Label.new()
	caption.name = "LookSensitivityTitle"
	caption.custom_minimum_size.x = 92.0
	caption.text = "滑屏灵敏度" if touch else "鼠标灵敏度"
	caption.add_theme_font_override("font", menu_font)
	caption.add_theme_color_override("font_color", TEXT_COLOR)
	row.add_child(caption)
	var slider: = HSlider.new()
	slider.name = "LookSensitivitySlider"
	slider.min_value = LookSettings.MINIMUM
	slider.max_value = LookSettings.MAXIMUM
	slider.step = 5.0
	slider.custom_minimum_size = Vector2(68, 46)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_slider(slider)
	slider.value = LookSettings.percent(touch)
	row.add_child(slider)
	var value_label: = Label.new()
	value_label.custom_minimum_size.x = 44.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color", GOLD)
	value_label.text = "%d%%" % roundi(slider.value)
	row.add_child(value_label)
	slider.value_changed.connect( func(value: float):
		value_label.text = "%d%%" % roundi(value)
		LookSettings.save_percent(touch, value)
	)
	return row


func _make_quality_settings() -> Control:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var caption: = Label.new()
	caption.text = "画质"
	caption.custom_minimum_size.x = 92.0
	caption.add_theme_font_override("font", menu_font)
	caption.add_theme_color_override("font_color", TEXT_COLOR)
	row.add_child(caption)
	var selector: = OptionButton.new()
	selector.name = "GraphicsQualitySelector"
	selector.custom_minimum_size.y = 46.0
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_action(selector)
	selector.get_popup().add_theme_stylebox_override("panel", _menu_surface(Color("#122128"), Color("#638183")))
	selector.get_popup().add_theme_color_override("font_color", TITLE_COLOR)
	selector.get_popup().add_theme_constant_override("v_separation", 23)
	for item in ["低 · 流畅", "中 · 当前画质", "高 · 原生画质"]:
		selector.add_item(item)
	selector.get_popup().add_theme_font_override("font", menu_font)
	selector.select(LookSettings.graphics_quality())
	selector.item_selected.connect(LookSettings.save_graphics_quality)
	row.add_child(selector)
	return row


func _style_slider(slider: HSlider) -> void :
	for key in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track: = StyleBoxFlat.new()
		track.bg_color = Color("#263b44") if key == "slider" else GOLD
		track.content_margin_top = 1.0
		track.content_margin_bottom = 1.0
		slider.add_theme_stylebox_override(key, track)


func _get_master_volume_percent() -> float:
	var settings: = ConfigFile.new()
	if settings.load("user://nullroom_settings.cfg") == OK:
		return clampf(float(settings.get_value("audio", "master_volume_percent", 100.0)), 0.0, 100.0)

	var master_bus: = AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		return clampf(db_to_linear(AudioServer.get_bus_volume_db(master_bus)) * 100.0, 0.0, 100.0)
	return 100.0


func _on_master_volume_changed(value: float) -> void :
	if is_instance_valid(master_volume_label):
		master_volume_label.text = "%d%%" % roundi(value)

	var master_bus: = AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, -80.0 if value <= 0.0 else linear_to_db(value / 100.0))

	_save_audio_setting("master_volume_percent", value)


func _close_settings() -> void :
	if is_instance_valid(settings_overlay):
		_play_title_menu_click()
		settings_overlay.hide()
		settings_overlay.queue_free()
		_set_title_menu_locked(false)
	settings_overlay = null
	setting_panel = null
	master_volume_label = null
	_set_menu_visibility(true)


func _launch_main_world(new_game: bool = false) -> void :
	var tree: = get_tree()
	var transition = Loading.begin(tree.root, "进入房间", new_game)
	if transition == null:
		return
	_suspend_road_audio(true)
	await transition.present("读取房间资源")
	var scene: PackedScene = await transition.load_scene(MAIN_GAME_SCENE_PATH)
	if scene == null or tree.change_scene_to_packed(scene) != OK:
		await transition.fail("房间加载失败，请重试。")
		_suspend_road_audio(false)
		_set_title_menu_locked(false)
		push_error("NULL ROOM could not load %s" % MAIN_GAME_SCENE_PATH)


func _quit_game() -> void :
	_suspend_road_audio(true)
	var cue: = get_tree().root.get_node_or_null("TitleMenuClick") as AudioStreamPlayer
	if sound_enabled and cue != null and cue.playing:
		await cue.finished
	get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void :
	if not event is InputEventKey:
		return
	var key_event: = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_ESCAPE and is_instance_valid(settings_overlay):
		_close_settings()
		get_viewport().set_input_as_handled()
		return
	if title_menu_locked:
		return

	match key_event.keycode:
		KEY_LEFT, KEY_UP:
			_move_selection(-1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_DOWN:
			_move_selection(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			var target_index: = selected_index if selected_index >= 0 else 0
			_on_menu_pressed(target_index)
			get_viewport().set_input_as_handled()


func _move_selection(direction: int) -> void :
	var next_index: = 0
	if selected_index >= 0:
		next_index = posmod(selected_index + direction, menu_buttons.size())
	elif direction < 0:
		next_index = menu_buttons.size() - 1
	_set_selected(next_index)
