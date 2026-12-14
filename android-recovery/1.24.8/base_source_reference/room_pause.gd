# Reuse the title's actual panel, audio, fonts and saved controls. Its road
# scene, ambience and original menu are deliberately never started here.
extends "res://title_baseline.gd"

const NativeInterface := preload("res://native_ui_quality.gd")

const RoomInk := preload("res://room_hud.gd")
var room: Node
var opened := false
var leaving := false
var _trigger: Button
var _shade: ColorRect
var _card: PanelContainer
var _resume: Button
var _settings: Button
var _return: Button
var _mouse_before: Input.MouseMode
var _back_before := true
var _held_touch := -1
var _held_button: Button
var _paused_players: Array[AudioStreamPlayer] = []
var _hidden_layers: Array[CanvasLayer] = []

func _ready() -> void:
	_create_fonts()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_before = get_tree().quit_on_go_back
	if OS.has_feature("android"):
		get_tree().quit_on_go_back = false
	_trigger = Button.new()
	_trigger.name = "RoomPauseButton"
	_trigger.focus_mode = Control.FOCUS_NONE
	_trigger.flat = true
	_trigger.accessibility_name = "暂停"
	_trigger.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_trigger.offset_left = -94.0
	_trigger.offset_right = -24.0
	_trigger.offset_top = 15.0
	_trigger.offset_bottom = 85.0
	_trigger.self_modulate.a = 0.0
	add_child(_trigger)
	var ink := RoomInk.new()
	ink.mount(_trigger, RoomInk.Part.PAUSE)
	_trigger.pressed.connect(open_menu)
	_shade = ColorRect.new()
	_shade.name = "PauseShade"
	_shade.color = Color(.016,.024,.046,.63)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var center := CenterContainer.new()
	center.name = "CenterMenu"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(center)
	_card = PanelContainer.new()
	_card.name = "PauseCard"
	_card.add_theme_stylebox_override("panel", _menu_surface(Color(.032,.045,.062,.87), Color(GOLD,.4), 21.0))
	_card.custom_minimum_size = Vector2(328,0)
	center.add_child(_card)
	var flow := VBoxContainer.new()
	flow.add_theme_constant_override("separation",10)
	_card.add_child(flow)
	var nameplate := Label.new()
	nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nameplate.text = "N U L L   R O O M"
	nameplate.add_theme_font_override("font",title_font)
	nameplate.add_theme_font_size_override("font_size",26)
	nameplate.add_theme_color_override("font_color",TITLE_COLOR)
	nameplate.custom_minimum_size.y = 42
	flow.add_child(nameplate)
	var line := ColorRect.new()
	line.color = Color(GOLD,.46)
	line.custom_minimum_size.y = 1
	flow.add_child(line)
	_resume = _action(flow,"Resume","继续",resume_game)
	_settings = _action(flow,"Settings","设置",_open_settings)
	_return = _action(flow,"ReturnTitle","返回标题",_return_to_title)
	_shade.hide()
	_sync_trigger()

func _action(parent: Control, id: String, caption: String, handler: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.custom_minimum_size = Vector2(274,56)
	_style_action(b,id=="Resume")
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

func _available() -> bool:
	return is_instance_valid(room) and room.is_inside_tree() and room.can_process() \
		and not opened and not leaving and not get_tree().paused \
		and not room._is_modal_open() and not room.computer_transition_active \
		and not room.player_is_seated_at_computer and not room.computer_chair_motion_active \
		and not room.computer_return_pending and not is_instance_valid(room.native_dark_ruins) \
		and not get_tree().root.has_node(Loading.NODE_NAME)

func _sync_trigger() -> void:
	_trigger.visible = (room.mobile_controls_active or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE) and _available()

func _process(_delta: float) -> void:
	if not opened:
		_sync_trigger()

func open_menu() -> bool:
	if not _available():
		return false
	opened = true
	_mouse_before = Input.mouse_mode
	_trigger.hide()
	_drop_touch()
	room._clear_mobile_touch_state()
	room._clear_physics_interaction_target()
	room._stop_footstep_clip()
	room._stop_room_sound("footsteps")
	for channel in room.room_audio_players.values():
		if is_instance_valid(channel) and channel.playing and not channel.stream_paused:
			channel.stream_paused = true
			_paused_players.append(channel)
	for hud in [room.get_node_or_null("InteractionUI"),room.room_caption_layer,room.mirror_objective]:
		if is_instance_valid(hud) and hud.visible:
			hud.hide()
			_hidden_layers.append(hud)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shade.show()
	_resume.grab_focus()
	_play_title_menu_click()
	return true

func resume_game() -> void:
	if not opened or leaving:
		return
	_play_title_menu_click()
	_drop_touch()
	_shade.hide()
	for hud in _hidden_layers:
		if is_instance_valid(hud):
			hud.show()
	_hidden_layers.clear()
	for channel in _paused_players:
		if is_instance_valid(channel):
			channel.stream_paused = false
	_paused_players.clear()
	room._clear_mobile_touch_state()
	room._clear_physics_interaction_target()
	opened = false
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_INHERIT
	Input.mouse_mode = _mouse_before
	_sync_trigger()

# Override only presentation hooks; the inherited settings callbacks are
# shared with the original title and retain the same ConfigFile keys.
func _set_menu_visibility(show_menu: bool) -> void:
	_shade.visible = show_menu

func _make_quality_settings() -> Control:
	return NativeInterface.extend_row(super._make_quality_settings(), GOLD, _play_title_menu_click)

func _uses_touch_look() -> bool:
	return room.mobile_controls_active

func _position_settings() -> void:
	if is_instance_valid(setting_panel):
		setting_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_MINSIZE)

func _open_settings() -> void:
	if not opened or leaving:
		return
	_play_title_menu_click()
	if is_instance_valid(settings_overlay):
		_shade.hide()
		settings_overlay.show()
	else:
		_show_settings()
	_position_settings()
	var first := settings_overlay.find_child("MasterVolumeSlider",true,false) as HSlider
	if first != null:
		first.grab_focus()

func _close_settings() -> void:
	if not opened or leaving or not is_instance_valid(settings_overlay) or not settings_overlay.visible:
		return
	_drop_touch()
	_play_title_menu_click()
	settings_overlay.hide()
	room._apply_pause_preferences()
	_shade.show()
	_settings.grab_focus()

func _return_to_title() -> void:
	if not opened or leaving:
		return
	var tree := get_tree()
	var transition = Loading.begin(tree.root,"返回标题")
	if transition == null:
		return
	leaving = true
	_drop_touch()
	_play_title_menu_click()
	transition.process_mode = Node.PROCESS_MODE_ALWAYS
	await transition.call("present","")
	var target: PackedScene = await transition.call("load_scene","res://title_screen.tscn")
	if not is_inside_tree():
		return
	if target != null:
		var finish := Callable(transition,"finish")
		tree.scene_changed.connect(finish,CONNECT_ONE_SHOT)
		# Keep the original title's Continue and New Game semantics, including
		# mirror story, without creating or rewriting any game save.
		if tree.change_scene_to_packed(target) == OK:
			return
		if tree.scene_changed.is_connected(finish):
			tree.scene_changed.disconnect(finish)
	await transition.call("fail","标题加载失败，请重试。")
	leaving = false
	_return.grab_focus()

func _drop_touch() -> void:
	if is_instance_valid(_held_button):
		_held_button.modulate = Color.WHITE
	_held_button = null
	_held_touch = -1

func _route_touch(event: InputEventScreenTouch) -> bool:
	if event.index == _held_touch:
		if event.canceled or not event.pressed:
			var b := _held_button
			_drop_touch()
			if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
				b.pressed.emit()
		return true
	if not event.pressed or event.canceled or leaving:
		return false
	# Sliders and OptionButton/popup receive the original native GUI stream.
	var candidates: Array = [_trigger]
	if opened:
		if is_instance_valid(settings_overlay) and settings_overlay.visible:
			candidates = [settings_overlay.find_child("SettingsBackButton",true,false)]
		else:
			candidates = [_resume, _settings, _return]
	for b in candidates:
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(event.position):
			if _held_touch == -1:
				_held_touch = event.index
				_held_button = b
				b.modulate = Color(GOLD,1.0)
			return true
	return false

func _input(event: InputEvent) -> void:
	if leaving:
		get_viewport().set_input_as_handled()
		return
	if opened and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_back()
		return
	if event is InputEventScreenTouch and _route_touch(event):
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index==_held_touch:
		get_viewport().set_input_as_handled()

func _back() -> void:
	if leaving:
		return
	if opened and is_instance_valid(settings_overlay) and settings_overlay.visible:
		var selector := settings_overlay.find_child("GraphicsQualitySelector",true,false) as OptionButton
		if selector != null and selector.get_popup().visible:
			selector.get_popup().hide()
		else:
			_close_settings()
	elif opened:
		resume_game()
	else:
		open_menu()

func _unhandled_key_input(_event: InputEvent) -> void:
	# Never run the inherited full title's menu navigation on this partial UI.
	pass

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_drop_touch()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and is_instance_valid(_trigger):
		_back()

func _exit_tree() -> void:
	if opened:
		get_tree().paused = false
	if OS.has_feature("android"):
		get_tree().quit_on_go_back = _back_before
