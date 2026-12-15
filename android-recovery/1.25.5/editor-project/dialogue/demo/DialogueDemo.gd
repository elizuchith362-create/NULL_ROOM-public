extends Control


const DEMO_STORY_PATH: = "res://dialogue/stories/demo_night_room.json"
const DialogueUIScene: = preload("res://dialogue/scenes/DialogueUI.tscn")

var _dialogue_ui: DialogueUI
var _status_label: Label
var _log_label: RichTextLabel
var _volume_slider: HSlider
var _mute_check: CheckBox
var _mobile_check: CheckBox
var _world_drag_count: int = 0
var _world_tap_count: int = 0


func _ready() -> void :
	_build_demo_ui()
	_dialogue_ui = DialogueUIScene.instantiate() as DialogueUI
	add_child(_dialogue_ui)

	_dialogue_ui.dialogue_opened.connect( func(id: String): _append_log("对话开启: " + id))
	_dialogue_ui.dialogue_closed.connect( func(id: String):
		_append_log("对话结束: " + id + "（玩家控制已恢复）")
		_refresh_status()
	)
	_dialogue_ui.line_started.connect( func(nid: String, sid: String):
		_append_log("节点 [%s] 说话者: %s" % [nid, sid])
		_refresh_status()
	)
	_dialogue_ui.choice_chosen.connect( func(idx: int, data: Dictionary):
		_append_log("选择分支 #%d -> %s" % [idx + 1, str(data.get("next", ""))])
	)
	_dialogue_ui.dialogue_event.connect( func(ev: String, _p: Variant):
		_append_log("触发事件: " + ev)
	)
	_refresh_status()


func _build_demo_ui() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base_font: = DialogueFontProvider.get_base_cjk_font()
	var theme: = Theme.new()
	theme.default_font = base_font
	theme.default_font_size = 15
	self.theme = theme


	var bg: = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.045, 0.055, 0.075, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin: = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var vbox: = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var title: = Label.new()
	title.text = "NULL_ROOM 对话 UI 系统 — 独立演示场景"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	vbox.add_child(_status_label)

	var btn_row: = HFlowContainer.new()
	btn_row.add_theme_constant_override("h_separation", 10)
	btn_row.add_theme_constant_override("v_separation", 8)
	vbox.add_child(btn_row)

	_add_btn(btn_row, "1. 完整剧情演示", func(): _dialogue_ui.start_dialogue_from_file(DEMO_STORY_PATH, "intro_normal"))
	_add_btn(btn_row, "2. 长中文段落", func(): _dialogue_ui.start_dialogue_from_file(DEMO_STORY_PATH, "long_cn_paragraph"))
	_add_btn(btn_row, "3. 中日英混合", func(): _dialogue_ui.start_dialogue_from_file(DEMO_STORY_PATH, "mixed_lang_line"))
	_add_btn(btn_row, "4. 三选项分支", func(): _dialogue_ui.start_dialogue_from_file(DEMO_STORY_PATH, "speaker_switch_visitor"))
	_add_btn(btn_row, "强制关闭对话", func(): _dialogue_ui.close_dialogue())

	var audio_row: = HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 14)
	vbox.add_child(audio_row)

	var vol_lbl: = Label.new()
	vol_lbl.text = "说话音效音量:"
	audio_row.add_child(vol_lbl)

	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.05
	_volume_slider.value = 0.75
	_volume_slider.custom_minimum_size = Vector2(160, 24)
	_volume_slider.value_changed.connect( func(v: float): _dialogue_ui.set_blip_volume(v))
	audio_row.add_child(_volume_slider)

	_mute_check = CheckBox.new()
	_mute_check.text = "静音说话音效"
	_mute_check.toggled.connect( func(m: bool): _dialogue_ui.set_blip_muted(m))
	audio_row.add_child(_mute_check)

	_mobile_check = CheckBox.new()
	_mobile_check.text = "移动端排版模式"
	_mobile_check.toggled.connect( func(m: bool): _dialogue_ui.set_mobile_mode(m))
	audio_row.add_child(_mobile_check)

	_log_label = RichTextLabel.new()
	_log_label.custom_minimum_size = Vector2(0, 120)
	_log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label.scroll_following = true
	_log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_label.add_theme_color_override("default_color", Color(0.68, 0.73, 0.78))
	vbox.add_child(_log_label)


func _add_btn(parent: Control, label_text: String, cb: Callable) -> void :
	var btn: = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 38)
	btn.pressed.connect(cb)
	parent.add_child(btn)


func _unhandled_input(event: InputEvent) -> void :

	if _dialogue_ui != null and _dialogue_ui.is_dialogue_open():
		return
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or event is InputEventScreenDrag:
			_world_drag_count += 1
			_refresh_status()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_world_tap_count += 1
		_refresh_status()


func _refresh_status() -> void :
	var locked: = _dialogue_ui != null and _dialogue_ui.is_dialogue_open()
	_status_label.text = "模态锁定: %s | 视角误触拖动次数: %d | 世界误触点击次数: %d" % [
		"是（已拦截视角与交互）" if locked else "否（可自由控制）", 
		_world_drag_count, 
		_world_tap_count, 
	]


func _append_log(msg: String) -> void :
	if _log_label != null:
		_log_label.append_text("• " + msg + "\n")
