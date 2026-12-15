# Both the title and the bedroom pause panel build this row through the
# original title script. Keep their font, existing options and callbacks.
extends "res://title_baseline.gd"

const NativeInterface := preload("res://native_ui_quality.gd")
const NativeStore := preload("res://native_persistence.gd")
const LoadingScreen := preload("res://native_loading.gd")
const CONTINUE_INDEX := 0
const NEW_GAME_INDEX := 1

var _resume_available := false
var _reset_layer: CanvasLayer
var _reset_message: Label
var _reset_busy := false
var _back_to_quit := true

func _ready() -> void:
	_resume_available = OS.has_feature("web") or NativeStore.has_resumable_progress()
	super._ready()
	if not _resume_available and menu_buttons.size() > NEW_GAME_INDEX and selected_index == CONTINUE_INDEX:
		_set_selected(NEW_GAME_INDEX)
	_refresh_continue_button()
	if not OS.has_feature("web"):
		_bind_native_new_game()

func _refresh_continue_button() -> void:
	if menu_buttons.size() <= CONTINUE_INDEX:
		return
	var button: Button = menu_buttons[CONTINUE_INDEX]
	button.disabled = title_menu_locked or not _resume_available
	button.add_theme_color_override("font_disabled_color", Color(TEXT_COLOR, 0.36))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _resume_available else Control.CURSOR_ARROW

func _set_title_menu_locked(locked: bool) -> void:
	super._set_title_menu_locked(locked)
	_refresh_continue_button()

func _set_selected(index: int) -> void:
	# The original title initially highlights Continue, even on a fresh install.
	super._set_selected(NEW_GAME_INDEX if index == CONTINUE_INDEX and not _resume_available else index)

func _unhandled_key_input(event: InputEvent) -> void:
	if not _resume_available and not menu_buttons.is_empty() and not title_menu_locked and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_RIGHT]:
			_move_selection(-1 if event.keycode == KEY_LEFT else 1)
			get_viewport().set_input_as_handled()
			return
	super._unhandled_key_input(event)
	_refresh_continue_button()

func _move_selection(direction: int) -> void:
	if _resume_available or menu_buttons.is_empty():
		super._move_selection(direction)
		return
	# Circle the still available actions without landing on Continue.
	var next := posmod(selected_index + direction, menu_buttons.size())
	if next == CONTINUE_INDEX:
		next = posmod(next + direction, menu_buttons.size())
	_set_selected(next)

func _close_settings() -> void:
	super._close_settings()
	_refresh_continue_button()

func _on_menu_pressed(index: int) -> void:
	if index == CONTINUE_INDEX and not _resume_available:
		return
	super._on_menu_pressed(index)

func _bind_native_new_game() -> void:
	# Keep the compiled title's existing lock, selection and loading effects.
	# Replace only its New Game dispatch; Continue keeps its original route.
	for connection: Dictionary in new_game_requested.get_connections():
		var callback: Callable = connection.callable
		if callback.get_object() == self and callback.get_method() == &"_launch_main_world":
			new_game_requested.disconnect(callback)
	new_game_requested.connect(_ask_new_campaign)

func _ask_new_campaign() -> void:
	if _reset_busy or is_instance_valid(_reset_layer):
		return
	if get_tree().root.has_node(LoadingScreen.NODE_NAME):
		_set_title_menu_locked(false)
		return
	if NativeStore.has_resumable_progress():
		_show_reset_prompt()
		return
	_begin_new_campaign()

func _show_reset_prompt() -> void:
	if is_instance_valid(_reset_layer):
		return
	_set_title_menu_locked(true)
	_back_to_quit = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	_reset_layer = CanvasLayer.new()
	_reset_layer.name = "NewCampaignConfirm"
	_reset_layer.layer = 180
	add_child(_reset_layer)
	var shade := ColorRect.new()
	shade.color = Color(.016,.024,.046,.73)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reset_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _menu_surface(Color(.032,.045,.062,.97), Color(GOLD,.40), 21.0))
	card.custom_minimum_size.x = 306.0
	center.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	card.add_child(stack)
	var heading := Label.new()
	heading.text = "覆盖当前存档？"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", menu_font)
	heading.add_theme_font_size_override("font_size", 23)
	heading.add_theme_color_override("font_color", TITLE_COLOR)
	stack.add_child(heading)
	_reset_message = Label.new()
	_reset_message.name = "NewCampaignMessage"
	_reset_message.text = "新游戏将从序章开始，替换当前进度。设置和触控布局不会改变。"
	_reset_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reset_message.add_theme_font_override("font", menu_font)
	_reset_message.add_theme_font_size_override("font_size", 15)
	_reset_message.add_theme_color_override("font_color", TEXT_COLOR)
	_reset_message.custom_minimum_size.x = 264.0
	stack.add_child(_reset_message)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	stack.add_child(buttons)
	var cancel := Button.new()
	cancel.name = "CancelNewCampaign"
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(104, 48)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_action(cancel, true)
	cancel.focus_mode = Control.FOCUS_ALL
	cancel.pressed.connect(_cancel_new_campaign)
	buttons.add_child(cancel)
	var confirm := Button.new()
	confirm.name = "ConfirmNewCampaign"
	confirm.text = "覆盖并开始"
	confirm.custom_minimum_size = Vector2(128, 48)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_action(confirm, false)
	confirm.focus_mode = Control.FOCUS_ALL
	confirm.pressed.connect(_begin_new_campaign)
	buttons.add_child(confirm)
	cancel.grab_focus.call_deferred()

func _dismiss_reset_prompt() -> void:
	if not is_instance_valid(_reset_layer):
		return
	get_tree().quit_on_go_back = _back_to_quit
	_reset_layer.visible = false
	_reset_layer.queue_free()
	_reset_layer = null
	_reset_message = null

func _cancel_new_campaign() -> void:
	if _reset_busy or not is_instance_valid(_reset_layer):
		return
	_play_title_menu_click()
	_dismiss_reset_prompt()
	_set_title_menu_locked(false)

func _begin_new_campaign() -> void:
	if _reset_busy or get_tree().root.has_node(LoadingScreen.NODE_NAME):
		return
	_reset_busy = true
	# The save switch is committed before a room can initialize or load progress.
	var err := NativeStore.prepare_new_campaign()
	if err != OK:
		_reset_busy = false
		_show_reset_prompt()
		_reset_message.text = "无法开启新存档，原有进度未更改。请重试或取消。"
		push_warning("New campaign could not be prepared (error %d)." % err)
		return
	_dismiss_reset_prompt()
	_resume_available = false
	_refresh_continue_button()
	_launch_main_world(true)
	_reset_busy = false

func _input(event: InputEvent) -> void:
	if is_instance_valid(_reset_layer) and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_cancel_new_campaign()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(_reset_layer):
		_cancel_new_campaign()
		return
	super._notification(what)

func _make_quality_settings() -> Control:
	return NativeInterface.extend_row(super._make_quality_settings(), GOLD, _play_title_menu_click)

func _save_audio_setting(setting_name: String, value: Variant) -> void:
	NativeStore.set_preference("audio", setting_name, value)
