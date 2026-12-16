# Reuse the title's actual panel, audio, fonts and saved controls. Its road
# scene, ambience and original menu are deliberately never started here.
extends "res://title_baseline.gd"

const NativeInterface := preload("res://native_ui_quality.gd")

const RoomInk := preload("res://room_hud.gd")
const PAUSE_SHADE := Color(0.026, 0.030, 0.038, 0.78)
const INK_PAPER := Color("#ece7dd")
const INK_TEXT := Color("#bdc1c5")
const INK_FAINT := Color("#aaa29a")
const INK_ACCENT := Color("#93635b")
const MENU_WIDTH := 270.0
const PAPER_ART := preload("res://assets/ui/pause/paper_ink.png")
const WIDE_PAPER_ART := preload("res://assets/ui/pause/paper_wide_ink.png")
const SLIDER_TRACK_ART := preload("res://assets/ui/pause/slider_track.svg")
const SLIDER_FILL_ART := preload("res://assets/ui/pause/slider_fill.svg")
const SLIDER_GRAB_ART := preload("res://assets/ui/pause/slider_grab.svg")
const CHECK_ON_ART := preload("res://assets/ui/pause/check_on.svg")
const CHECK_OFF_ART := preload("res://assets/ui/pause/check_off.svg")
const PAUSE_FOLEY_PATH := "res://Audio/BedroomFoley/painted/pause_ui.wav"
const BRUSH_ART := preload("res://assets/ui/pause/selection_ink.svg")
const EDGE := 20.0
const CARD_WIDTH := 422.0
var room: Node
var opened := false
var leaving := false
var _trigger: Button
var _shade: ColorRect
var _paper: TextureRect
var _confirm_paper: TextureRect
var _settings_paper: TextureRect
var _card: PanelContainer
var _resume: Button
var _settings: Button
var _return: Button
var _confirm: PanelContainer
var _cancel_exit: Button
var _accept_exit: Button
var _confirming := false
var _settings_scroll: ScrollContainer
var _page_tween: Tween
var _pause_cue: AudioStreamPlayer
var _mouse_before: Input.MouseMode
var _back_before := true
var _held_touch := -1
var _held_button: Button
var _paused_players: Array[AudioStreamPlayer] = []
var _hidden_layers: Array[CanvasLayer] = []

func _ready() -> void:
	_create_fonts()
	_setup_pause_cue()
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
	_shade.color = PAUSE_SHADE
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	_apply_pause_atmosphere()
	_build_paper_art()

	_card = _make_card("PauseShell")
	var bare := StyleBoxEmpty.new()
	_card.add_theme_stylebox_override("panel", bare)
	var flow := _make_stack(_card, 8)
	_add_heading(flow, "暂停", true)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	flow.add_child(actions)
	_resume = _action(actions, "Resume", "继续游戏", resume_game, true)
	_settings = _action(actions, "Settings", "设置", _open_settings)
	_return = _action(actions, "ReturnTitle", "返回标题", _show_exit_prompt)
	_connect_focus([_resume, _settings, _return])
	flow.add_child(_label("轻触选项" if room.mobile_controls_active else "Esc  /  返回", 12, INK_FAINT))

	_confirm_paper = _make_paper_art(_shade, WIDE_PAPER_ART, "PaintedReturnPaper")
	_confirm_paper.hide()
	_confirm = _make_card("ConfirmReturnTitle")
	_confirm.add_theme_stylebox_override("panel", _paper_inset(20.0, 16.0))
	var confirm_stack := _make_stack(_confirm, 12)
	_add_heading(confirm_stack, "返回标题？")
	var note := _label("进度以最近一次成功保存为准。", 15, INK_TEXT)
	note.name = "ConfirmReturnNote"
	confirm_stack.add_child(note)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	confirm_stack.add_child(choices)
	_cancel_exit = _action(choices, "CancelReturnTitle", "取消", _cancel_exit_prompt, true)
	_accept_exit = _action(choices, "ConfirmReturn", "返回标题", _return_to_title)
	_connect_focus([_cancel_exit, _accept_exit], true)
	_confirm.hide()
	_confirm_paper.hide()
	_shade.hide()
	get_viewport().size_changed.connect(_layout_overlays)
	_layout_overlays()
	_sync_trigger()


# One inexpensive canvas pass; no screen texture, blur, captured room image
# or extra viewport. The real paused camera remains visible on the right.
func _apply_pause_atmosphere() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float left = 1.0 - smoothstep(0.12, 0.70, UV.x);
	float edge = smoothstep(0.30, 0.78, length((UV - 0.5) * vec2(1.0, 0.85)));
	float grain = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	float alpha = clamp(0.20 + left * 0.66 + edge * 0.075 + (grain - 0.5) * 0.022, 0.0, 0.94);
	COLOR = vec4(vec3(0.025, 0.028, 0.033), alpha);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	_shade.material = material


# Painted surface is an independent game texture, not a screenshot.
# Black outside the torn page becomes transparent. No framebuffer read.
func _build_paper_art() -> void:
	_paper = _make_paper_art(_shade, PAPER_ART, "PaintedPausePaper")


func _make_paper_art(parent: Control, art: Texture2D, node_name: String) -> TextureRect:
	var paper := TextureRect.new()
	paper.name = node_name
	paper.texture = art
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float ink = max(tex.r, max(tex.g, tex.b));
	float mask = smoothstep(0.012, 0.075, ink);
	COLOR = vec4(tex.rgb * vec3(0.93, 0.96, 1.0), COLOR.a * mask * 0.96);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	paper.material = material
	parent.add_child(paper)
	return paper


func _paper_inset(horizontal: float, vertical: float) -> StyleBoxEmpty:
	var style := StyleBoxEmpty.new()
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style


func _layout_paper_around(paper: TextureRect, target: Rect2, bounds: Rect2, padding: Vector2) -> void:
	var desired := target.size + padding
	# Preserve the wide art aspect ratio instead of compressing the torn edges.
	desired.y = maxf(desired.y, desired.x * (722.0 / 896.0))
	var available := bounds.size + Vector2(8.0, 8.0)
	var fit := minf(1.0, minf(available.x / desired.x, available.y / desired.y))
	paper.size = desired * fit
	paper.position = (target.get_center() - paper.size * 0.5).round()


func _make_card(id: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = id
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _panel_style())
	_shade.add_child(card)
	return card


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.048, 0.055, 0.067, 0.95)
	style.border_color = Color(0.51, 0.46, 0.43, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(0)
	style.shadow_color = Color(0.01, 0.012, 0.018, 0.48)
	style.shadow_size = 11
	style.shadow_offset = Vector2(0.0, 6.0)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 17.0
	style.content_margin_bottom = 18.0
	return style


func _make_stack(parent: Control, gap: int) -> VBoxContainer:
	var flow := VBoxContainer.new()
	flow.add_theme_constant_override("separation", gap)
	parent.add_child(flow)
	return flow


func _label(text_value: String, px: int, tint: Color, serif: bool = false) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_override("font", title_font if serif else menu_font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", Color(0.025, 0.025, 0.03, 0.88))
	label.add_theme_constant_override("outline_size", 2)
	return label


func _add_heading(parent: Control, caption: String, main_page: bool = false) -> void:
	parent.add_child(_label("N U L L   R O O M", 15, INK_FAINT, true))
	var heading := _label(caption, 42 if main_page else 28, INK_PAPER)
	heading.add_theme_font_override("font", menu_text)
	heading.name = "PausePageHeading"
	parent.add_child(heading)
	if main_page:
		parent.add_child(_label("P A U S E", 12, INK_FAINT, true))
	var line := ColorRect.new()
	line.color = Color(0.50, 0.40, 0.37, 0.64)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = 1
	parent.add_child(line)


func _pause_row(fill: Color, edge: Color, marked := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.border_width_left = 3 if marked else 1
	style.border_width_top = 0
	style.border_width_bottom = 1
	style.border_width_right = 0
	style.set_corner_radius_all(0)
	style.content_margin_left = 20
	style.content_margin_right = 12
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _painted_selection(tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = BRUSH_ART
	style.modulate_color = tint
	style.content_margin_left = 22.0
	style.content_margin_right = 12.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _style_pause_row(button: Button, primary: bool = false) -> void:
	button.add_theme_font_override("font", menu_font)
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", INK_PAPER if primary else INK_TEXT)
	button.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.025, 0.92))
	button.add_theme_constant_override("outline_size", 2)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, INK_PAPER)
	var idle := StyleBoxEmpty.new()
	idle.content_margin_left = 22.0
	idle.content_margin_right = 12.0
	idle.content_margin_top = 2.0
	idle.content_margin_bottom = 2.0
	button.add_theme_stylebox_override("normal", idle)
	button.add_theme_stylebox_override("hover", _painted_selection())
	button.add_theme_stylebox_override("pressed", _painted_selection(Color(1.0, 0.77, 0.69, 1.0)))
	button.add_theme_stylebox_override("focus", _painted_selection())


func _action(parent: Control, id: String, caption: String, handler: Callable, primary := false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.custom_minimum_size = Vector2(0.0, 58.0 if parent is VBoxContainer else 50.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if parent is VBoxContainer else HORIZONTAL_ALIGNMENT_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_pause_row(b, primary)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b


func _connect_focus(buttons: Array[Button], horizontal: bool = false) -> void:
	for i in buttons.size():
		var entry := buttons[i]
		var previous := entry.get_path_to(buttons[posmod(i - 1, buttons.size())])
		var next := entry.get_path_to(buttons[(i + 1) % buttons.size()])
		entry.focus_neighbor_top = previous
		entry.focus_neighbor_bottom = next
		if horizontal:
			entry.focus_neighbor_left = previous
			entry.focus_neighbor_right = next
		entry.focus_previous = previous
		entry.focus_next = next


func _safe_bounds() -> Rect2:
	var viewport := get_viewport()
	var bounds := viewport.get_visible_rect()
	if OS.has_feature("android"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var transform := viewport.get_screen_transform()
		if safe.has_area() and not is_zero_approx(transform.determinant()):
			var inside := bounds.intersection(transform.affine_inverse() * safe)
			if inside.has_area():
				return inside
	return bounds


func _page_center(bounds: Rect2) -> Vector2:
	# On broad displays leave more of the bedroom visible to the right,
	# without pushing the touch targets toward a notched edge.
	var wide_offset := clampf((bounds.size.x - bounds.size.y * (16.0 / 9.0)) * 0.23, 0.0, 58.0)
	return bounds.get_center() - Vector2(wide_offset, 0.0)


func _layout_centered(card: PanelContainer, bounds: Rect2) -> void:
	var minimum := card.get_combined_minimum_size()
	var width := maxf(minimum.x, minf(CARD_WIDTH, bounds.size.x - EDGE * 2.0))
	card.size = Vector2(width, minimum.y)
	card.position = (_page_center(bounds) - card.size * 0.5).round()


func _layout_main_menu(bounds: Rect2) -> void:
	var minimum := _card.get_combined_minimum_size()
	var width := maxf(minimum.x, minf(MENU_WIDTH, bounds.size.x - EDGE * 2.0))
	_card.size = Vector2(width, minimum.y)
	var inset := clampf(bounds.size.x * 0.077, 24.0, 90.0)
	var x := bounds.position.x + inset
	if bounds.size.x < 600.0:
		x = bounds.get_center().x - width * 0.5
	x = clampf(x, bounds.position.x + EDGE, maxf(bounds.position.x + EDGE, bounds.end.x - width - EDGE))
	_card.position = Vector2(x, bounds.get_center().y - _card.size.y * 0.5).round()
	# Oversize the paper around the interactive area; keep it inside the viewport.
	var art_height := maxf(_card.size.y + 100.0, minf(bounds.size.y + 30.0, 570.0))
	var art_width := maxf(_card.size.x + 88.0, art_height * (516.0 / 768.0))
	_paper.size = Vector2(art_width, art_height)
	_paper.position = Vector2(_card.get_rect().get_center().x - art_width * 0.5, bounds.get_center().y - art_height * 0.5).round()


func _layout_overlays() -> void:
	if not is_instance_valid(_card):
		return
	var bounds := _safe_bounds()
	# The trigger already belongs to the top-right HUD. Shift it only for
	# hardware/system insets, not by a second fixed margin.
	var viewport := get_viewport().get_visible_rect()
	var inset_right := maxf(0.0, viewport.end.x - bounds.end.x)
	_trigger.offset_left = -94.0 - inset_right
	_trigger.offset_right = -24.0 - inset_right
	_trigger.offset_top = bounds.position.y + 15.0
	_trigger.offset_bottom = bounds.position.y + 85.0
	_layout_main_menu(bounds)
	_layout_centered(_confirm, bounds)
	_layout_paper_around(_confirm_paper, _confirm.get_rect(), bounds, Vector2(104.0, 124.0))
	_position_settings()


func _setup_pause_cue() -> void:
	# The title keeps its original sound. Pause owns a different player
	# which can play while SceneTree.paused, and dies with the bedroom.
	_pause_cue = AudioStreamPlayer.new()
	_pause_cue.name = "PaintedPauseCue"
	_pause_cue.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_cue.bus = "Master"
	_pause_cue.volume_db = -8.0
	if ResourceLoader.exists(PAUSE_FOLEY_PATH):
		_pause_cue.stream = load(PAUSE_FOLEY_PATH) as AudioStream
	if _pause_cue.stream == null:
		_pause_cue.stream = MENU_CLICK_SOUND
	add_child(_pause_cue)


func _play_title_menu_click() -> void:
	if not sound_enabled or not is_instance_valid(_pause_cue) or _pause_cue.stream == null:
		return
	var master := AudioServer.get_bus_index("Master")
	if master >= 0 and AudioServer.is_bus_mute(master):
		return
	_pause_cue.play()


func _release_page_tween() -> void:
	if is_instance_valid(_page_tween):
		_page_tween.kill()
	_page_tween = null


func _show_page(page: Control) -> void:
	_release_page_tween()
	for candidate: Control in [_card, _confirm, settings_overlay]:
		if is_instance_valid(candidate):
			candidate.visible = candidate == page
			candidate.modulate.a = 1.0
	_paper.visible = page == _card
	_confirm_paper.visible = page == _confirm
	var active_art: TextureRect = _paper if page == _card else (_confirm_paper if page == _confirm else null)
	if is_instance_valid(active_art):
		active_art.modulate.a = 0.0
	page.modulate.a = 0.0
	_page_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(page, "modulate:a", 1.0, 0.22)
	if is_instance_valid(active_art):
		_page_tween.parallel().tween_property(active_art, "modulate:a", 1.0, 0.22)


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
	_confirming = false
	_shade.show()
	_layout_overlays()
	_show_page(_card)
	_resume.grab_focus()
	_play_title_menu_click()
	return true

func resume_game() -> void:
	if not opened or leaving or _confirming:
		return
	_play_title_menu_click()
	_drop_touch()
	_release_page_tween()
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
	if not is_instance_valid(_settings_scroll) or not is_instance_valid(setting_panel):
		return
	var bounds := _safe_bounds()
	var minimum := setting_panel.get_combined_minimum_size()
	var width := maxf(minimum.x, minf(484.0, bounds.size.x - EDGE * 2.0))
	var height := maxf(minimum.y, minf(388.0, bounds.size.y - EDGE * 2.0))
	setting_panel.size = Vector2(width, height)
	setting_panel.position = (_page_center(bounds) - setting_panel.size * 0.5).round()
	_layout_paper_around(_settings_paper, setting_panel.get_rect(), bounds, Vector2(116.0, 104.0))


func _ink_track(texture: Texture2D) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	return style


func _style_painted_slider(slider: HSlider) -> void:
	slider.add_theme_stylebox_override("slider", _ink_track(SLIDER_TRACK_ART))
	slider.add_theme_stylebox_override("grabber_area", _ink_track(SLIDER_FILL_ART))
	slider.add_theme_stylebox_override("grabber_area_highlight", _ink_track(SLIDER_FILL_ART))
	slider.add_theme_icon_override("grabber", SLIDER_GRAB_ART)
	slider.add_theme_icon_override("grabber_highlight", SLIDER_GRAB_ART)
	slider.add_theme_icon_override("grabber_disabled", SLIDER_GRAB_ART)
	slider.custom_minimum_size.y = 46.0


func _style_painted_quality(selector: OptionButton) -> void:
	_style_pause_row(selector)
	selector.add_theme_font_size_override("font_size", 18)
	selector.custom_minimum_size.y = 46.0
	var popup := selector.get_popup()
	var paper := StyleBoxTexture.new()
	paper.texture = WIDE_PAPER_ART
	paper.region_rect = Rect2(125, 105, 615, 470)
	paper.modulate_color = Color(0.68, 0.68, 0.72, 1.0)
	paper.content_margin_left = 14.0
	paper.content_margin_right = 14.0
	paper.content_margin_top = 10.0
	paper.content_margin_bottom = 10.0
	var field := paper.duplicate() as StyleBoxTexture
	field.modulate_color = Color(0.57, 0.57, 0.60, 1.0)
	field.content_margin_top = 3.0
	field.content_margin_bottom = 3.0
	selector.add_theme_stylebox_override("normal", field)
	popup.add_theme_stylebox_override("panel", paper)
	popup.add_theme_stylebox_override("hover", _painted_selection())
	popup.add_theme_font_override("font", menu_font)
	popup.add_theme_font_size_override("font_size", 18)
	popup.add_theme_color_override("font_color", INK_PAPER)
	popup.add_theme_color_override("font_hover_color", INK_PAPER)
	popup.add_theme_constant_override("v_separation", 24)


func _style_settings_content(node: Node) -> void:
	if node is Label:
		var label := node as Label
		label.add_theme_font_override("font", menu_font)
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", INK_PAPER if label.horizontal_alignment != HORIZONTAL_ALIGNMENT_RIGHT else Color("#d7ad9e"))
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.025, 0.9))
		label.add_theme_constant_override("outline_size", 1)
		if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			label.custom_minimum_size.x = 55.0
		else:
			label.custom_minimum_size.x = 106.0
	elif node is HSlider:
		_style_painted_slider(node)
	elif node is OptionButton:
		_style_painted_quality(node)
	elif node is CheckButton:
		var toggle := node as CheckButton
		toggle.add_theme_font_override("font", menu_font)
		toggle.add_theme_font_size_override("font_size", 17)
		toggle.add_theme_color_override("font_color", INK_PAPER)
		toggle.add_theme_color_override("font_pressed_color", INK_PAPER)
		toggle.add_theme_color_override("font_hover_color", INK_PAPER)
		toggle.add_theme_color_override("font_hover_pressed_color", INK_PAPER)
		toggle.add_theme_color_override("button_checked_color", Color.WHITE)
		toggle.add_theme_color_override("button_unchecked_color", Color.WHITE)
		toggle.add_theme_icon_override("checked", CHECK_ON_ART)
		toggle.add_theme_icon_override("unchecked", CHECK_OFF_ART)
		toggle.add_theme_icon_override("checked_mirrored", CHECK_ON_ART)
		toggle.add_theme_icon_override("unchecked_mirrored", CHECK_OFF_ART)
		toggle.custom_minimum_size.y = 46.0
	for child in node.get_children():
		_style_settings_content(child)


func _frame_settings() -> void:
	# Retain the title's controls and signals; only reparent the settings
	# rows into a scrollable body. The header and back button stay fixed.
	settings_overlay.color = PAUSE_SHADE
	settings_overlay.material = _shade.material
	_settings_paper = _make_paper_art(settings_overlay, WIDE_PAPER_ART, "PaintedSettingsPaper")
	settings_overlay.move_child(_settings_paper, 0)
	setting_panel.add_theme_stylebox_override("panel", _paper_inset(20.0, 12.0))
	var layout := setting_panel.get_child(0) as VBoxContainer
	var original := layout.get_children()
	# Original title layout: heading, divider, volume, look, graphics/UI, back.
	if original.size() != 6:
		push_error("Painted pause: unexpected inherited settings layout")
		return
	var old_head := original[0] as HBoxContainer
	var old_heading := old_head.get_child(1) as Label
	var caption := old_heading.text
	for obsolete in [original[0], original[1]]:
		layout.remove_child(obsolete)
		obsolete.queue_free()
	var header := VBoxContainer.new()
	header.name = "PaintedSettingsHeader"
	header.add_theme_constant_override("separation", 4)
	layout.add_child(header)
	layout.move_child(header, 0)
	_add_heading(header, caption)
	layout.alignment = BoxContainer.ALIGNMENT_BEGIN
	layout.add_theme_constant_override("separation", 10)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_scroll = ScrollContainer.new()
	_settings_scroll.name = "PauseSettingsFrame"
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_scroll.follow_focus = true
	_settings_scroll.custom_minimum_size.y = 56.0
	_settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(_settings_scroll)
	layout.move_child(_settings_scroll, 1)
	var body := VBoxContainer.new()
	body.name = "PaintedSettingsBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 5)
	_settings_scroll.add_child(body)
	for index in [2, 3, 4]:
		original[index].reparent(body, false)
	_style_settings_content(body)
	var bar := _settings_scroll.get_v_scroll_bar()
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color(0.12, 0.12, 0.13, 0.65)
	rail.content_margin_left = 4.0
	rail.content_margin_right = 4.0
	var thumb := rail.duplicate() as StyleBoxFlat
	thumb.bg_color = Color("#93635b")
	bar.add_theme_stylebox_override("scroll", rail)
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(key, thumb)
	var back := settings_overlay.find_child("SettingsBackButton", true, false) as Button
	if back != null:
		back.custom_minimum_size = Vector2(154.0, 48.0)
		_style_pause_row(back, true)


func _open_settings() -> void:
	if not opened or leaving or _confirming:
		return
	_play_title_menu_click()
	if not is_instance_valid(settings_overlay):
		_show_settings()
		_frame_settings()
	_shade.hide()
	_show_page(settings_overlay)
	_position_settings()
	var first := settings_overlay.find_child("MasterVolumeSlider",true,false) as HSlider
	if first != null:
		first.grab_focus()


func _close_settings() -> void:
	if not opened or leaving or not is_instance_valid(settings_overlay) or not settings_overlay.visible:
		return
	_drop_touch()
	_play_title_menu_click()
	room._apply_pause_preferences()
	_shade.show()
	_show_page(_card)
	_settings.grab_focus()


func _show_exit_prompt() -> void:
	if not opened or leaving or _confirming or not _card.is_visible_in_tree():
		return
	_drop_touch()
	_play_title_menu_click()
	_confirming = true
	_layout_overlays()
	_show_page(_confirm)
	_cancel_exit.grab_focus()


func _cancel_exit_prompt() -> void:
	if not _confirming or leaving:
		return
	_drop_touch()
	_play_title_menu_click()
	_confirming = false
	_show_page(_card)
	_return.grab_focus()


func _return_to_title() -> void:
	if not opened or leaving or not _confirming:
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
	_cancel_exit.grab_focus()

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
		elif _confirming:
			candidates = [_cancel_exit, _accept_exit]
		else:
			candidates = [_resume, _settings, _return]
	for b in candidates:
		if is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
			if _held_touch == -1:
				_held_touch = event.index
				_held_button = b
				if b != _trigger:
					b.grab_focus()
				b.modulate = Color(0.87, 0.74, 0.70, 1.0)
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
	elif _confirming:
		_cancel_exit_prompt()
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
	_release_page_tween()
	_drop_touch()
	_paused_players.clear()
	_hidden_layers.clear()
	if is_instance_valid(_pause_cue):
		_pause_cue.stop()
		_pause_cue.stream = null
	_pause_cue = null
	if opened:
		get_tree().paused = false
	if OS.has_feature("android"):
		get_tree().quit_on_go_back = _back_before

func _save_audio_setting(setting_name: String, value: Variant) -> void:
	preload("res://native_persistence.gd").set_preference("audio", setting_name, value)
