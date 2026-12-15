class_name DialogueUI
extends CanvasLayer
## Compact, translucent, horror-atmospheric Dialogue UI for NULL_ROOM (Godot 4.7.2).

signal dialogue_opened(dialogue_id: String)
signal dialogue_closed(dialogue_id: String)
signal line_started(node_id: String, speaker_id: String)
signal line_completed(node_id: String)
signal choice_chosen(choice_index: int, choice_data: Dictionary)
signal dialogue_event(event_name: String, payload: Variant)

const MIRROR_ID := "native_mirror"
const GRAIN_TEXTURE_PATH := "res://assets/ui/dialogue_grain.png"
const BACKDROP_TEXTURE_PATH := "res://assets/ui/dialogue_backdrop.webp"
const SPEAKER_RIBBON_TEXTURE_PATH := "res://assets/ui/speaker_ribbon.png"
const CHOICE_NORMAL_TEXTURE_PATH := "res://assets/ui/choice_strip_normal.webp"
const CHOICE_HOVER_TEXTURE_PATH := "res://assets/ui/choice_strip_hover.png"
const OrnamentScript := preload("res://dialogue/scripts/DialogueBoxOrnament.gd")

@export var config: DialogueConfig

var manager: DialogueManager
var audio_controller: DialogueAudioController

var _is_open: bool = false
var _is_typing: bool = false
var _advance_held := false
var _is_transitioning_choice: bool = false
var _mobile_mode: bool = false
## Opt-in before adding a display-only copy of this scene to the tree.
var passive_mode := false
## Furniture captions type normally; short story overlays may still be instant.
var passive_typewriter := false
const FORMAL_BLIP_BOOST_DB := 3.0
var _last_speaker_id: String = ""
var _last_tap_msec: int = -1000

var _parsed_text: String = ""
var _total_chars: int = 0
var _visible_chars: int = 0
var _char_timer: float = 0.0
var _current_speed_scale: float = 1.0
var _current_node: Dictionary = {}
var _pov_line := false
# A scripted close is not the same as confirming the fully revealed line.
var line_confirmed := false

var _ui_theme: Theme
var _base_font: Font
var _bold_font: Font

# UI Nodes
var _input_blocker: Control
var _root: Control
var _dialogue_box: PanelContainer
var _grain_rect: TextureRect
var _ornament: Control
var _body_label: RichTextLabel
var _continue_label: Label
var _speaker_badge: PanelContainer
var _speaker_accent: ColorRect
var _speaker_label: Label
var _choice_scroll: ScrollContainer
var _choice_list: VBoxContainer

var _box_tween: Tween
var _speaker_tween: Tween
var _caret_tween: Tween
var _choice_tween: Tween


func _ready() -> void:
	layer = 20
	if config == null:
		config = DialogueConfig.new()

	_mobile_mode = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	_ensure_subsystems()
	_ensure_ui_nodes()
	_apply_fonts_and_styles()
	_connect_signals()
	_set_closed_state_immediate()
	if passive_mode:
		for control: Control in find_children("*", "Control", true, false):
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
			control.focus_mode = Control.FOCUS_NONE
		_body_label.scroll_active = false
		_body_label.selection_enabled = false
		set_process_unhandled_input(false)

	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()


func _ensure_subsystems() -> void:
	manager = get_node_or_null("DialogueManager") as DialogueManager
	if manager == null:
		manager = DialogueManager.new()
		manager.name = "DialogueManager"
		add_child(manager)

	audio_controller = get_node_or_null("DialogueAudioController") as DialogueAudioController
	if audio_controller == null:
		audio_controller = DialogueAudioController.new()
		audio_controller.name = "DialogueAudioController"
		add_child(audio_controller)
	audio_controller.configure(config, 0.0 if passive_mode else FORMAL_BLIP_BOOST_DB)


func _ensure_ui_nodes() -> void:
	_input_blocker = get_node_or_null("InputBlocker") as Control
	if _input_blocker == null:
		_input_blocker = Control.new()
		_input_blocker.name = "InputBlocker"
		_input_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_input_blocker)

	_root = get_node_or_null("DialogueRoot") as Control
	if _root == null:
		_root = Control.new()
		_root.name = "DialogueRoot"
		_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_root)

	_dialogue_box = _root.get_node_or_null("DialogueBox") as PanelContainer
	if _dialogue_box == null:
		_dialogue_box = PanelContainer.new()
		_dialogue_box.name = "DialogueBox"
		_root.add_child(_dialogue_box)

	_grain_rect = _dialogue_box.get_node_or_null("GrainOverlay") as TextureRect
	if _grain_rect == null:
		_grain_rect = TextureRect.new()
		_grain_rect.name = "GrainOverlay"
		_grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grain_rect.stretch_mode = TextureRect.STRETCH_TILE
		_grain_rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_grain_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_dialogue_box.add_child(_grain_rect)
	_grain_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if ResourceLoader.exists(GRAIN_TEXTURE_PATH):
		_grain_rect.texture = load(GRAIN_TEXTURE_PATH) as Texture2D

	_ornament = _dialogue_box.get_node_or_null("Ornament")
	if _ornament == null:
		_ornament = OrnamentScript.new()
		_ornament.name = "Ornament"
		_ornament.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_dialogue_box.add_child(_ornament)

	var margin := _dialogue_box.get_node_or_null("ContentMargin") as MarginContainer
	if margin == null:
		margin = MarginContainer.new()
		margin.name = "ContentMargin"
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dialogue_box.add_child(margin)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 10)

	var body_row := margin.get_node_or_null("BodyRow") as VBoxContainer
	if body_row == null:
		body_row = VBoxContainer.new()
		body_row.name = "BodyRow"
		body_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body_row.add_theme_constant_override("separation", 4)
		margin.add_child(body_row)

	_body_label = body_row.get_node_or_null("DialogueBody") as RichTextLabel
	if _body_label == null:
		_body_label = RichTextLabel.new()
		_body_label.name = "DialogueBody"
		_body_label.bbcode_enabled = true
		_body_label.fit_content = false
		_body_label.scroll_active = true
		_body_label.scroll_following = true
		_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_body_label.mouse_filter = Control.MOUSE_FILTER_PASS
		body_row.add_child(_body_label)

	var footer := body_row.get_node_or_null("FooterRow") as HBoxContainer
	if footer == null:
		footer = HBoxContainer.new()
		footer.name = "FooterRow"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.alignment = BoxContainer.ALIGNMENT_END
		body_row.add_child(footer)

	_continue_label = footer.get_node_or_null("ContinueIndicator") as Label
	if _continue_label == null:
		_continue_label = Label.new()
		_continue_label.name = "ContinueIndicator"
		_continue_label.text = "▼"
		_continue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_child(_continue_label)

	_speaker_badge = _root.get_node_or_null("SpeakerBadge") as PanelContainer
	if _speaker_badge == null:
		_speaker_badge = PanelContainer.new()
		_speaker_badge.name = "SpeakerBadge"
		_speaker_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_speaker_badge)

	var badge_row := _speaker_badge.get_node_or_null("BadgeRow") as HBoxContainer
	if badge_row == null:
		badge_row = HBoxContainer.new()
		badge_row.name = "BadgeRow"
		badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.add_theme_constant_override("separation", 8)
		_speaker_badge.add_child(badge_row)

	_speaker_accent = badge_row.get_node_or_null("SpeakerAccentBar") as ColorRect
	if _speaker_accent == null:
		_speaker_accent = ColorRect.new()
		_speaker_accent.name = "SpeakerAccentBar"
		_speaker_accent.custom_minimum_size = Vector2(3.0, 15.0)
		_speaker_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.add_child(_speaker_accent)

	_speaker_label = badge_row.get_node_or_null("SpeakerLabel") as Label
	if _speaker_label == null:
		_speaker_label = Label.new()
		_speaker_label.name = "SpeakerLabel"
		_speaker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.add_child(_speaker_label)

	_choice_scroll = _root.get_node_or_null("ChoiceScroll") as ScrollContainer
	if _choice_scroll == null:
		_choice_scroll = ScrollContainer.new()
		_choice_scroll.name = "ChoiceScroll"
		_choice_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_choice_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		_choice_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
		_root.add_child(_choice_scroll)

	_choice_list = _choice_scroll.get_node_or_null("ChoiceList") as VBoxContainer
	if _choice_list == null:
		_choice_list = VBoxContainer.new()
		_choice_list.name = "ChoiceList"
		_choice_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_choice_list.add_theme_constant_override("separation", 6)
		_choice_scroll.add_child(_choice_list)


func _apply_fonts_and_styles() -> void:
	_ui_theme = DialogueFontProvider.build_dialogue_theme(config, _mobile_mode)
	_base_font = _ui_theme.default_font
	_bold_font = DialogueFontProvider.make_bold_variation(_base_font, 0.38)
	_root.theme = _ui_theme

	# Feathered, weathered dark-mist backdrop texture (avoids plain boxy rectangles)
	if ResourceLoader.exists(BACKDROP_TEXTURE_PATH):
		var box_tex_style := StyleBoxTexture.new()
		box_tex_style.texture = load(BACKDROP_TEXTURE_PATH) as Texture2D
		box_tex_style.texture_margin_left = 48.0
		box_tex_style.texture_margin_right = 48.0
		box_tex_style.texture_margin_top = 28.0
		box_tex_style.texture_margin_bottom = 24.0
		_dialogue_box.add_theme_stylebox_override("panel", box_tex_style)
	else:
		var box_style := StyleBoxFlat.new()
		box_style.bg_color = Color(0.032, 0.038, 0.052, 0.56)
		_dialogue_box.add_theme_stylebox_override("panel", box_style)

	# Feathered ink-smoke ribbon for speaker name
	if ResourceLoader.exists(SPEAKER_RIBBON_TEXTURE_PATH):
		var badge_tex_style := StyleBoxTexture.new()
		badge_tex_style.texture = load(SPEAKER_RIBBON_TEXTURE_PATH) as Texture2D
		badge_tex_style.content_margin_left = 10.0
		badge_tex_style.content_margin_right = 28.0
		badge_tex_style.content_margin_top = 4.0
		badge_tex_style.content_margin_bottom = 4.0
		_speaker_badge.add_theme_stylebox_override("panel", badge_tex_style)
	else:
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = Color(0.045, 0.050, 0.068, 0.72)
		badge_style.content_margin_left = 8.0
		badge_style.content_margin_right = 12.0
		badge_style.content_margin_top = 3.0
		badge_style.content_margin_bottom = 3.0
		_speaker_badge.add_theme_stylebox_override("panel", badge_style)

	if _bold_font != null:
		_speaker_label.add_theme_font_override("font", _bold_font)
	_speaker_label.add_theme_font_size_override("font_size", config.speaker_font_size)
	_speaker_label.add_theme_color_override("font_color", Color(0.92, 0.89, 0.84, 1.0))
	_speaker_label.add_theme_color_override("font_outline_color", Color(0.008, 0.012, 0.017, 0.98))
	_speaker_label.add_theme_constant_override("outline_size", 1)

	var body_size := config.mobile_body_font_size if _mobile_mode else config.desktop_body_font_size
	if _base_font != null:
		_body_label.add_theme_font_override("normal_font", _base_font)
	if _bold_font != null:
		_body_label.add_theme_font_override("bold_font", _bold_font)
	_body_label.add_theme_font_size_override("normal_font_size", body_size)
	_body_label.add_theme_font_size_override("bold_font_size", body_size)
	_body_label.add_theme_color_override("default_color", Color(0.96, 0.96, 0.93, 1.0))
	_body_label.add_theme_color_override("font_outline_color", Color(0.008, 0.012, 0.017, 0.98))
	_body_label.add_theme_constant_override("outline_size", 1)
	_body_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
	_body_label.add_theme_constant_override("shadow_offset_x", 1)
	_body_label.add_theme_constant_override("shadow_offset_y", 1)
	_body_label.add_theme_constant_override("line_separation", config.line_separation)

	_continue_label.add_theme_font_size_override("font_size", 12)
	_continue_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72, 0.90))


## The same quiet ink as the speaker ribbon, with a pair of small waypoint marks.
## The heading stays a real, localizable CJK label rather than a symbol-font glyph.
class ObjectiveHeading extends Label:
	func _draw() -> void:
		var center := (size * 0.5).floor() + Vector2(0.5, 0.5)
		var gap := get_minimum_size().x * 0.5 + 13.0
		for side: float in [-1.0, 1.0]:
			var p := center + Vector2(side * gap, 0.0)
			var edge := Vector2(center.x + side * (center.x - 8.0), center.y)
			draw_line(p + Vector2(side * 6.0, 0.0), edge, Color("#aec6cc78"), 1.0)
			draw_colored_polygon(PackedVector2Array([
				p + Vector2.UP * 4.0, p + Vector2.RIGHT * 2.6,
				p + Vector2.DOWN * 4.0, p + Vector2.LEFT * 2.6
			]), Color("#d6bf9b"))


## Non-modal, top-of-screen objective. The caller owns the lifetime and fade;
## none of these controls should block a tap on the game or capture room input.
func make_ambient_notice(words: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "AmbientObjective"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.theme = _ui_theme
	var mist := StyleBoxTexture.new()
	mist.texture = load(BACKDROP_TEXTURE_PATH) as Texture2D
	mist.set_texture_margin_all(18.0)
	mist.content_margin_left = 12.0
	mist.content_margin_right = 12.0
	mist.content_margin_top = 3.0
	mist.content_margin_bottom = 3.0
	panel.add_theme_stylebox_override("panel", mist)

	# The mist feathers to zero at its edges. Give the information a translucent
	# backing of its own, so it reads even over the near-black victory screen.
	var card := PanelContainer.new()
	card.name = "ObjectiveCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := StyleBoxFlat.new()
	ink.bg_color = Color("#19232e85")
	ink.border_color = Color("#aec6cc82")
	ink.border_width_top = 1
	ink.border_width_bottom = 1
	ink.content_margin_left = 18.0
	ink.content_margin_right = 18.0
	ink.content_margin_top = 5.0
	ink.content_margin_bottom = 7.0
	card.add_theme_stylebox_override("panel", ink)
	panel.add_child(card)

	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 2)
	card.add_child(rows)

	var tag := ObjectiveHeading.new()
	tag.name = "ObjectiveHeading"
	tag.text = "目标"
	tag.add_theme_font_override("font", _bold_font)
	tag.add_theme_font_size_override("font_size", 17 if _mobile_mode else 16)
	tag.add_theme_color_override("font_color", Color("#bcd2d6"))
	var line := Label.new()
	line.name = "ObjectiveAction"
	line.text = words
	var body_size := 23 if _mobile_mode else 22
	line.add_theme_font_size_override("font_size", body_size)
	line.add_theme_color_override("font_color", Color(0.96, 0.96, 0.93))
	# Longer edited objectives wrap inside the card instead of leaving the screen.
	var width := _base_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size).x
	var max_width := clampf(get_viewport().get_visible_rect().size.x - 84.0, 128.0, 414.0)
	rows.custom_minimum_size.x = minf(max_width, maxf(194.0, ceilf(width) + 12.0))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for label: Label in [tag, line]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0.008, 0.012, 0.017, 0.95))
		label.add_theme_constant_override("outline_size", 1)
		rows.add_child(label)
	return panel


func _connect_signals() -> void:
	_input_blocker.gui_input.connect(_on_dialogue_area_gui_input)
	_dialogue_box.gui_input.connect(_on_dialogue_area_gui_input)

	manager.node_entered.connect(_on_manager_node_entered)
	manager.dialogue_ended.connect(_on_manager_dialogue_ended)
	manager.custom_event.connect(func(ev_name: String, payload: Variant): dialogue_event.emit(ev_name, payload))


# --- Public API ---

func start_dialogue(data: Dictionary, start_node: String = "start") -> bool:
	if data.is_empty():
		return false
	_register_characters_audio(data.get("characters", {}) as Dictionary)
	_is_open = true
	_is_transitioning_choice = false
	_last_speaker_id = ""
	_input_blocker.mouse_filter = Control.MOUSE_FILTER_IGNORE if passive_mode else Control.MOUSE_FILTER_STOP
	_root.visible = true
	_update_responsive_layout()
	_animate_open()

	var ok := manager.start(data, start_node)
	if not ok:
		_set_closed_state_immediate()
		return false
	dialogue_opened.emit(manager.current_dialogue_id)
	return true


func start_dialogue_from_file(json_path: String, start_node: String = "start") -> bool:
	var data := DialogueManager.load_from_json(json_path)
	if data.is_empty():
		return false
	return start_dialogue(data, start_node)


func close_dialogue() -> void:
	if not _is_open:
		return
	audio_controller.stop_blips()
	_is_typing = false
	if manager.is_active:
		manager.end()
	else:
		_on_manager_dialogue_ended("")


func is_dialogue_open() -> bool:
	return _is_open


func set_blip_volume(linear_0_to_1: float) -> void:
	if audio_controller != null:
		audio_controller.set_volume_linear(linear_0_to_1)


func get_blip_volume() -> float:
	return audio_controller.get_volume_linear() if audio_controller != null else 0.0


func set_blip_muted(muted: bool) -> void:
	if audio_controller != null:
		audio_controller.set_muted(muted)


func is_blip_muted() -> bool:
	return audio_controller.is_muted() if audio_controller != null else false


func set_mobile_mode(enabled: bool) -> void:
	_mobile_mode = enabled
	_apply_fonts_and_styles()
	_update_responsive_layout()


func get_visible_character_count() -> int:
	return _visible_chars


func get_total_character_count() -> int:
	return _total_chars


func is_typing() -> bool:
	return _is_typing


func get_choice_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child in _choice_list.get_children():
		if child is Button:
			buttons.append(child as Button)
	return buttons


# --- Internal Flow & Typewriter ---

func _register_characters_audio(characters: Dictionary) -> void:
	audio_controller.clear_profiles()
	for char_id in characters.keys():
		var cid := str(char_id)
		var info := characters[char_id] as Dictionary
		if info == null:
			continue
		audio_controller.register_character_profile(
			cid,
			str(info.get("blip_sound", config.default_blip_path)),
			float(info.get("base_pitch", 1.0)),
			float(info.get("pitch_jitter", config.default_pitch_jitter))
		)


func _on_manager_node_entered(node_data: Dictionary) -> void:
	line_confirmed = false
	_current_node = node_data
	_is_transitioning_choice = false
	audio_controller.stop_blips()
	_clear_choices()

	var speaker_id := str(node_data.get("speaker_id", ""))
	var speaker_name := str(node_data.get("speaker_name", ""))
	var accent := Color.from_string(str(node_data.get("accent_color", "#B8544A")), Color(0.84, 0.75, 0.61))

	# Actor dialogue only: never the intervening narrator or a room observation.
	_pov_line = not passive_mode and manager.current_dialogue_id in ["native_prologue", MIRROR_ID] and speaker_name == "你"
	_update_speaker_badge(speaker_id, speaker_name, accent)
	if _ornament != null and _ornament.has_method("set_accent_color"):
		_ornament.call("set_accent_color", accent)

	var text := str(node_data.get("text", ""))
	_current_speed_scale = maxf(0.1, float(node_data.get("speed_scale", 1.0)))
	if passive_mode and passive_typewriter:
		# A three-character observation would otherwise finish during the
		# opening fade. Keep short captions legible, longer ones brisk.
		var caption_cps := clampf(7.0 + text.length() * 0.55, 9.0, 23.0)
		_current_speed_scale = minf(_current_speed_scale, caption_cps / maxf(1.0, config.chars_per_second))
	_start_typewriter(text)
	line_started.emit(str(node_data.get("node_id", "")), speaker_id)
	if passive_mode and not passive_typewriter:
		skip_typewriter()


func _update_speaker_badge(speaker_id: String, speaker_name: String, accent: Color) -> void:
	if speaker_name.strip_edges().is_empty():
		_speaker_badge.visible = false
		_last_speaker_id = ""
		return

	_speaker_badge.visible = true
	_speaker_label.text = speaker_name
	_speaker_accent.color = accent
	_speaker_label.add_theme_color_override("font_color", accent.lerp(Color(0.95, 0.93, 0.89), 0.60))

	var max_w := _dialogue_box.size.x * config.max_speaker_badge_ratio
	if max_w > 80.0 and manager.current_dialogue_id != "room_interaction":
		_speaker_label.custom_minimum_size = Vector2(0.0, 0.0)
		_speaker_badge.size = Vector2.ZERO
		await get_tree().process_frame if is_inside_tree() else null
		if is_instance_valid(_speaker_badge) and _speaker_badge.size.x > max_w:
			_speaker_label.custom_minimum_size = Vector2(max_w - 32.0, 0.0)

	if speaker_id != _last_speaker_id:
		_last_speaker_id = speaker_id
		_animate_speaker_switch()


func _start_typewriter(bbcode_text: String) -> void:
	_body_label.text = bbcode_text
	_body_label.scroll_to_line(0)
	_parsed_text = _body_label.get_parsed_text()
	_update_responsive_layout()
	_total_chars = _parsed_text.length()
	_visible_chars = 0
	_char_timer = 0.0
	_body_label.visible_characters = 0
	_continue_label.visible = false
	_stop_caret_pulse()
	audio_controller.reset_sequence()

	if _total_chars == 0:
		_finish_typewriter()
	else:
		_is_typing = true


func _process(delta: float) -> void:
	if not _is_open or not _is_typing:
		return

	# Ignore the time spent creating the caption itself: even on a slow
	# first frame the first glyph must get its own visible beat.
	if not (passive_mode and passive_typewriter and _visible_chars == 0):
		_char_timer -= delta
	while _is_typing and _char_timer <= 0.0:
		_reveal_next_character()


func _reveal_next_character() -> void:
	if _visible_chars >= _total_chars:
		_finish_typewriter()
		return

	var ch := _parsed_text.substr(_visible_chars, 1)
	_visible_chars += 1
	_body_label.visible_characters = _visible_chars

	if ch == " " or ch == "\t" or ch == "\n" or ch == "\r":
		_char_timer += config.whitespace_delay_sec
		if _visible_chars >= _total_chars:
			_finish_typewriter()
		return

	var speaker_id := str(_current_node.get("speaker_id", ""))
	audio_controller.on_character_revealed(ch, speaker_id, _pov_line)

	var base_interval := 1.0 / maxf(1.0, config.chars_per_second * _current_speed_scale)
	var extra_pause := _get_punctuation_pause(ch)
	_char_timer += base_interval + extra_pause

	if _visible_chars >= _total_chars:
		_finish_typewriter()


func estimate_typewriter_time() -> float:
	if not _is_typing:
		return 0.0
	var interval := 1.0 / maxf(1.0, config.chars_per_second * _current_speed_scale)
	var seconds := 0.0
	for i in range(_total_chars):
		var glyph := _parsed_text.substr(i, 1)
		if glyph in [" ", "\t", "\n", "\r"]:
			seconds += config.whitespace_delay_sec
		else:
			seconds += interval + _get_punctuation_pause(glyph)
	return seconds


func _get_punctuation_pause(ch: String) -> float:
	if ch == "…" or ch == "—":
		return config.ellipsis_pause_sec
	if ch == "。" or ch == "！" or ch == "？" or ch == "." or ch == "!" or ch == "?":
		return config.sentence_pause_sec
	if ch == "，" or ch == "、" or ch == "；" or ch == "：" or ch == "," or ch == ";" or ch == ":":
		return config.comma_pause_sec
	return 0.0


func skip_typewriter() -> void:
	if not _is_typing:
		return
	audio_controller.stop_blips()
	_visible_chars = _total_chars
	_body_label.visible_characters = _total_chars
	_finish_typewriter()


func _finish_typewriter() -> void:
	_is_typing = false
	_char_timer = 0.0
	var choices := _current_node.get("choices", []) as Array
	if passive_mode:
		_continue_label.hide()
	elif not choices.is_empty():
		_continue_label.visible = false
		_show_choices(choices)
	else:
		_continue_label.visible = true
		_start_caret_pulse()
	line_completed.emit(str(_current_node.get("node_id", "")))


func set_advance_held(held: bool) -> void:
	_advance_held = held
	if is_instance_valid(_continue_label) and _is_open and not _is_typing:
		_continue_label.visible = not passive_mode and not held and (_current_node.get("choices", []) as Array).is_empty()


func advance_or_skip() -> void:
	if passive_mode or not _is_open or _is_transitioning_choice or _advance_held:
		return
	if _is_typing:
		skip_typewriter()
		return
	var choices := _current_node.get("choices", []) as Array
	if not choices.is_empty():
		return
	line_confirmed = true
	manager.advance()


func select_choice(index: int) -> void:
	if passive_mode or not _is_open or _is_typing or _is_transitioning_choice:
		return
	var choices := _current_node.get("choices", []) as Array
	if index < 0 or index >= choices.size():
		return
	var chosen := choices[index] as Dictionary
	if bool(chosen.get("disabled", false)):
		return

	_is_transitioning_choice = true
	audio_controller.stop_blips()
	choice_chosen.emit(index, chosen)

	var buttons := get_choice_buttons()
	if index < buttons.size() and not config.instant_animations:
		var btn := buttons[index]
		btn.modulate = Color(1.20, 0.92, 0.88, 1.0)
		var t := create_tween()
		t.tween_interval(0.08)
		await t.finished

	if is_instance_valid(self) and _is_open:
		manager.select_choice(index)


# --- Choice UI ---

func _clear_choices() -> void:
	if _choice_tween != null and _choice_tween.is_running():
		_choice_tween.kill()
	for child in _choice_list.get_children():
		child.queue_free()
	_choice_scroll.visible = false


func _show_choices(choices: Array) -> void:
	_clear_choices()
	if choices.is_empty():
		return

	_choice_scroll.visible = true
	var min_h := 48.0 if _mobile_mode else 40.0
	var first_enabled: Button = null

	for i in range(choices.size()):
		var c := choices[i] as Dictionary
		var btn := Button.new()
		btn.name = "Choice_%d" % i
		btn.text = "› " + str(c.get("text", ""))
		var is_disabled := bool(c.get("disabled", false))
		if is_disabled and not str(c.get("disabled_reason", "")).is_empty():
			btn.text += "  [%s]" % str(c.get("disabled_reason", ""))
		btn.disabled = is_disabled
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, min_h)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		_style_choice_button(btn)

		var idx := i
		btn.pressed.connect(func(): select_choice(idx))
		_choice_list.add_child(btn)

		if not is_disabled and first_enabled == null:
			first_enabled = btn

	_update_responsive_layout()
	_animate_choices_in()
	if first_enabled != null and not _mobile_mode:
		first_enabled.grab_focus()


func _style_choice_button(btn: Button) -> void:
	if _base_font != null:
		btn.add_theme_font_override("font", _base_font)
	btn.add_theme_font_size_override("font_size", config.choice_font_size)
	btn.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.90))
	btn.add_theme_constant_override("outline_size", 1)

	if ResourceLoader.exists(CHOICE_NORMAL_TEXTURE_PATH) and ResourceLoader.exists(CHOICE_HOVER_TEXTURE_PATH):
		var n_tex := StyleBoxTexture.new()
		n_tex.texture = load(CHOICE_NORMAL_TEXTURE_PATH) as Texture2D
		n_tex.texture_margin_left = 18.0
		n_tex.texture_margin_right = 48.0
		n_tex.texture_margin_top = 8.0
		n_tex.texture_margin_bottom = 8.0
		n_tex.content_margin_left = 14.0
		n_tex.content_margin_right = 20.0
		n_tex.content_margin_top = 8.0
		n_tex.content_margin_bottom = 8.0

		var h_tex := n_tex.duplicate() as StyleBoxTexture
		h_tex.texture = load(CHOICE_HOVER_TEXTURE_PATH) as Texture2D

		var p_tex := h_tex.duplicate() as StyleBoxTexture
		p_tex.modulate_color = Color(1.15, 0.92, 0.90, 1.0)

		var d_tex := n_tex.duplicate() as StyleBoxTexture
		d_tex.modulate_color = Color(0.7, 0.7, 0.7, 0.55)

		btn.add_theme_stylebox_override("normal", n_tex)
		btn.add_theme_stylebox_override("hover", h_tex)
		btn.add_theme_stylebox_override("focus", h_tex)
		btn.add_theme_stylebox_override("pressed", p_tex)
		btn.add_theme_stylebox_override("disabled", d_tex)
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.036, 0.042, 0.056, 0.55)
		normal.content_margin_left = 12.0
		normal.content_margin_right = 12.0
		normal.content_margin_top = 8.0
		normal.content_margin_bottom = 8.0
		btn.add_theme_stylebox_override("normal", normal)

	btn.add_theme_color_override("font_color", Color(0.88, 0.86, 0.82, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.98, 0.92, 0.88, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(0.98, 0.92, 0.88, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.84, 0.80, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.50, 0.52, 0.55))


# --- Input Isolation ---

func _on_dialogue_area_gui_input(event: InputEvent) -> void:
	if passive_mode or not _is_open:
		return
	var triggered := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			triggered = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			triggered = true

	if triggered:
		get_viewport().set_input_as_handled()
		var now_msec := Time.get_ticks_msec()
		if now_msec - _last_tap_msec < 60:
			return
		_last_tap_msec = now_msec
		advance_or_skip()


func _unhandled_input(event: InputEvent) -> void:
	if passive_mode or not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		var mirror_interact := key.keycode == KEY_E and manager.current_dialogue_id == MIRROR_ID
		if mirror_interact or key.is_action_pressed("ui_accept") or key.keycode == KEY_SPACE or key.keycode == KEY_ENTER:
			if get_viewport().gui_get_focus_owner() is Button and _choice_scroll.visible:
				return
			get_viewport().set_input_as_handled()
			advance_or_skip()


# --- Responsive Compact Layout & Animations ---

func _dialogue_bounds() -> Rect2:
	var viewport := get_viewport()
	var bounds := viewport.get_visible_rect()
	if _mobile_mode and OS.has_feature("mobile"):
		# Android reports physical screen pixels; the canvas uses stretched logical units.
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var transform := viewport.get_screen_transform()
		if safe.has_area() and not is_zero_approx(transform.determinant()):
			var inside := bounds.intersection(transform.affine_inverse() * safe)
			if inside.has_area():
				return inside
	return bounds


func _measured_dialogue_height(box_w: float, live: bool) -> float:
	# The room customizes panel margins. Measure the final width and reserve the
	# footer (including the hidden continue glyph) before the first character.
	var margin := _dialogue_box.get_node("ContentMargin") as MarginContainer
	var row := _body_label.get_parent() as VBoxContainer
	var footer := _continue_label.get_parent() as HBoxContainer
	var chrome := _dialogue_box.get_theme_stylebox("panel").get_minimum_size()
	chrome.x += margin.get_theme_constant("margin_left") + margin.get_theme_constant("margin_right")
	chrome.y += margin.get_theme_constant("margin_top") + margin.get_theme_constant("margin_bottom")
	var footer_h := 0.0 if live else footer.get_combined_minimum_size().y
	if not passive_mode:
		footer_h = maxf(footer_h, _continue_label.get_combined_minimum_size().y)
	chrome.y += row.get_theme_constant("separation") + footer_h
	var font := _body_label.get_theme_font("normal_font")
	var px := _body_label.get_theme_font_size("normal_font_size")
	var width := maxf(1.0, floorf(box_w - chrome.x))
	var breaks := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var wrapped := font.get_multiline_string_size(_parsed_text, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, breaks)
	var lines := maxf(1.0, roundf(wrapped.y / maxf(1.0, font.get_height(px))))
	return maxf(48.0 if live else 62.0, chrome.y + 4.0) + wrapped.y + lines * config.line_separation


func _update_responsive_layout() -> void:
	if _root == null or _dialogue_box == null or get_viewport() == null:
		return
	var bounds := _dialogue_bounds()
	var vp := bounds.size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return

	var is_portrait := vp.y > vp.x
	var h_margin := clampf(vp.x * (0.04 if is_portrait else 0.11), 14.0, 140.0)
	var bottom_margin := clampf(vp.y * 0.032, 12.0, 26.0)
	var box_w := minf(vp.x - h_margin * 2.0, 760.0)
	var box_h := clampf(vp.y * (0.20 if is_portrait else 0.21), 118.0, 156.0)

	# Room descriptions can be edited independently of their original length.
	# Measure full text before revealing it, so advancing never moves the panel.
	var room_line := manager != null and manager.current_dialogue_id == "room_interaction"
	# Unlike modal dialogue, live bedroom observations leave both thumbs
	# usable. Reflow before measuring the final line count, not after typing.
	var live_observation := room_line and passive_mode and passive_typewriter
	if live_observation:
		box_h = 72.0
		if _mobile_mode and not is_portrait:
			box_w = minf(box_w, maxf(288.0, vp.x - 440.0))
	if _body_label != null and not _parsed_text.is_empty():
		var required_h := _measured_dialogue_height(box_w, live_observation)
		box_h = maxf(box_h, minf(required_h, vp.y * 0.56))
	if _speaker_label != null:
		var px := config.speaker_font_size
		if room_line:
			var title_font := _speaker_label.get_theme_font("font")
			var available := maxf(20.0, box_w - 70.0)
			while px > 10 and title_font.get_string_size(_speaker_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > available:
				px -= 1
			_speaker_label.custom_minimum_size = Vector2.ZERO
		_speaker_label.add_theme_font_size_override("font_size", px)
		if room_line:
			_speaker_badge.reset_size.call_deferred()

	var box_x := bounds.position.x + (vp.x - box_w) * 0.5
	box_h = maxf(box_h, _dialogue_box.get_combined_minimum_size().y)
	var box_y := bounds.end.y - bottom_margin - box_h

	_dialogue_box.position = Vector2(box_x, box_y)
	_dialogue_box.size = Vector2(box_w, box_h)

	if _speaker_badge != null:
		_speaker_badge.position = Vector2(box_x + 12.0, box_y - 16.0)

	if _choice_scroll != null:
		var choice_w := box_w if is_portrait else minf(box_w * 0.54, 410.0)
		var choice_x := box_x if is_portrait else (box_x + box_w - choice_w)
		var max_avail_h := maxf(48.0, box_y - bounds.position.y - 32.0)
		var target_max_h := minf(config.max_choices_panel_height, max_avail_h)
		var content_h := _choice_list.get_combined_minimum_size().y + 6.0
		var choice_h := clampf(content_h, 48.0, target_max_h)
		var gap_above_box := 20.0 if _speaker_badge.visible else 10.0
		_choice_scroll.position = Vector2(choice_x, box_y - gap_above_box - choice_h)
		_choice_scroll.size = Vector2(choice_w, choice_h)


func _animate_open() -> void:
	if _box_tween != null and _box_tween.is_running():
		_box_tween.kill()
	if config.instant_animations:
		_root.modulate.a = 1.0
		_root.position.y = 0.0
		return
	_root.modulate.a = 0.0
	_root.position.y = 12.0
	_box_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_box_tween.tween_property(_root, "modulate:a", 1.0, config.open_duration_sec)
	_box_tween.tween_property(_root, "position:y", 0.0, config.open_duration_sec)


func _animate_speaker_switch() -> void:
	if config.instant_animations or not _speaker_badge.visible:
		_speaker_badge.modulate.a = 1.0
		return
	if _speaker_tween != null and _speaker_tween.is_running():
		_speaker_tween.kill()
	var target_x := _dialogue_box.position.x + 12.0
	_speaker_badge.modulate.a = 0.0
	_speaker_badge.position.x = target_x - 8.0
	_speaker_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_speaker_tween.tween_property(_speaker_badge, "modulate:a", 1.0, config.speaker_switch_duration_sec)
	# The first live caption starts before its measured, thumb-safe layout.
	# Fade its ribbon with the card; an absolute x tween would drag the
	# badge back over the joystick after that reflow (also during resize).
	if not (passive_mode and passive_typewriter and manager.current_dialogue_id == "room_interaction"):
		_speaker_tween.tween_property(_speaker_badge, "position:x", target_x, config.speaker_switch_duration_sec)


func _animate_choices_in() -> void:
	var buttons := get_choice_buttons()
	if buttons.is_empty():
		return
	if config.instant_animations:
		for b in buttons:
			b.modulate.a = 1.0
		return
	if _choice_tween != null and _choice_tween.is_running():
		_choice_tween.kill()
	_choice_tween = create_tween()
	for i in range(buttons.size()):
		var b := buttons[i]
		b.modulate.a = 0.0
		_choice_tween.tween_property(b, "modulate:a", 1.0, config.choice_fade_duration_sec).set_delay(
			config.choice_stagger_sec if i > 0 else 0.0
		)


func _start_caret_pulse() -> void:
	if config.instant_animations:
		_continue_label.modulate.a = 1.0
		return
	_stop_caret_pulse()
	_caret_tween = create_tween().set_loops()
	_caret_tween.tween_property(_continue_label, "modulate:a", 0.30, 0.55).set_trans(Tween.TRANS_SINE)
	_caret_tween.tween_property(_continue_label, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)


func _stop_caret_pulse() -> void:
	if _caret_tween != null and _caret_tween.is_running():
		_caret_tween.kill()
	if _continue_label != null:
		_continue_label.modulate.a = 1.0


func _on_manager_dialogue_ended(ended_id: String) -> void:
	_is_open = false
	_is_typing = false
	_is_transitioning_choice = false
	_input_blocker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	audio_controller.stop_blips()
	_stop_caret_pulse()
	_clear_choices()

	if config.instant_animations or not is_inside_tree():
		_set_closed_state_immediate()
		dialogue_closed.emit(ended_id)
		return

	if _box_tween != null and _box_tween.is_running():
		_box_tween.kill()
	_box_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_box_tween.tween_property(_root, "modulate:a", 0.0, config.close_duration_sec)
	_box_tween.tween_property(_root, "position:y", 8.0, config.close_duration_sec)
	await _box_tween.finished
	if is_instance_valid(self) and not _is_open:
		_set_closed_state_immediate()
	dialogue_closed.emit(ended_id)


func _set_closed_state_immediate() -> void:
	_advance_held = false
	_is_open = false
	_is_typing = false
	if _input_blocker != null:
		_input_blocker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _root != null:
		_root.visible = false
		_root.modulate.a = 1.0
		_root.position = Vector2.ZERO
