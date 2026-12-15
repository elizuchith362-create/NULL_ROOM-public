extends Control


const FACE: = Color("c0c0c0")
const BLUE: = Color("000080")
const RAISED: = 0
const SUNKEN: = 1
const GROOVE: = 4
const FOCUS: = 5
const TITLE: = 6
const COUNT: = "12 个对象"

const APPS: = [
	["显示", "查看桌面背景、颜色和显示器设置。", 
		["背景", "桌面图案", "墙纸： (无)", "图案： (无)", "桌面颜色： 青色"], 
		["设置", "默认监视器", "显示卡： 标准 PCI (VGA)", "颜色： 增强色 (16 位)", "屏幕区域： 800 × 600 像素"]], 
	["日期和时间", "查看计算机的日期、时间和时区。", 
		["日期和时间", "本地时间", "", "", ""], 
		["时区", "中国标准时间", "(GMT+08:00)", "北京、重庆、香港特别行政区", "不使用夏令时"]], 
	["鼠标", "查看鼠标按钮、指针和驱动程序。", 
		["按钮", "按钮配置", "惯用右手", "左键： 选定和拖放", "右键： 快捷菜单"], 
		["常规", "标准 PS/2 鼠标", "制造商： 标准鼠标类型", "端口： PS/2", "该设备运转正常。"]], 
	["键盘", "查看键盘类型和已安装的输入语言。", 
		["常规", "标准 101/102 键", "制造商： 标准键盘", "端口： PS/2", "该设备运转正常。"], 
		["语言", "已安装的键盘布局", "中文 (中国)", "英语 (美国)", "切换语言： 左 Alt + Shift"]], 
	["声音", "查看与系统事件关联的声音。", 
		["声音", "Windows 默认声音", "启动： The Microsoft Sound", "提示： Ding.wav", "警告： Chord.wav"], 
		["音频", "播放和录音", "首选设备： Sound Blaster 16", "录音设备： 麦克风", "MIDI： FM 合成器"]], 
	["打印机", "查看打印机及其文档队列。", 
		["常规", "本地打印机", "未安装打印机。", "等待打印的文档： 0", "默认打印机： (无)"], 
		["端口", "可用的打印机端口", "LPT1:   打印机端口", "COM1:   串行端口", "FILE:   打印到文件"]], 
	["字体", "查看这台计算机上安装的字体。", 
		["字体", "TrueType 字体", "宋体  (SimSun)", "黑体  (SimHei)", "楷体  (KaiTi_GB2312)"], 
		["示例", "宋体 (TrueType)", "天地玄黄，宇宙洪荒。", "Aa Bb Cc   0123456789", "中文 (简体)"]], 
	["网络", "查看网络组件和计算机标识。", 
		["配置", "已安装的网络组件", "Microsoft 网络用户", "拨号网络适配器", "TCP/IP"], 
		["标识", "网络上的计算机", "计算机名： HOME-PC", "工作组： WORKGROUP", "说明： (无)"]], 
	["添加/删除程序", "查看已安装的程序和 Windows 组件。", 
		["安装/卸载", "已安装的程序", "Internet Explorer 5", "Microsoft Outlook Express", "Windows Media Player"], 
		["Windows 安装程序", "已安装的组件", "附件： 计算器、记事本、画图", "通讯： 拨号网络", "多媒体： CD 播放器"]], 
	["系统", "查看系统版本、内存和设备信息。", 
		["常规", "Microsoft Windows 98", "第二版   4.10.2222 A", "GenuineIntel  Pentium II", "64.0 MB RAM"], 
		["设备管理器", "计算机", "磁盘驱动器： IDE DISK", "CD-ROM： ATAPI 24X", "软盘驱动器： 3.5 英寸"]], 
	["调制解调器", "查看拨号设备和通讯端口。", 
		["常规", "标准 56000 bps 调制解调器", "端口： COM2", "拨号方式： 音频", "状态： 未连接"], 
		["诊断", "通讯端口", "COM1:   (无)", "COM2:   56K Modem", "端口状态： 空闲"]], 
	["区域设置", "查看数字、货币和日期的显示格式。", 
		["区域设置", "中文 (中国)", "数字： 123,456,789.0", "货币： ￥123.5", "度量衡： 公制"], 
		["日期", "日期和时间格式", "短日期： yyyy-M-d", "长日期： yyyy年M月d日", "时间： HH:mm:ss"]]
]


class Glyph extends Control:
	const INK: = Color("101018")
	const SHADE: = Color("808080")
	const SILVER: = Color("c0c0c0")
	const NAVY: = Color("000080")
	const TEAL: = Color("008080")
	const AQUA: = Color("00ffff")
	const SUN: = Color("ffff00")
	const WHITE: = Color.WHITE
	var kind: int
	var now: = {}
	func _init(i: int, extent: int = 32):
		kind = i
		custom_minimum_size = Vector2.ONE * extent
		size_flags_horizontal = SIZE_SHRINK_CENTER
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE
	func box(x: int, y: int, w: int, h: int, col: Color) -> void :
		draw_rect(Rect2(x, y, w, h), col)
	func tile(x: int, y: int, w: int, h: int, c: Color = SILVER) -> void :
		box(x, y, w, h, INK)
		box(x, y, w - 1, h - 1, WHITE)
		box(x + 1, y + 1, w - 2, h - 2, SHADE)
		box(x + 1, y + 1, w - 3, h - 3, c)
	func monitor(x: int, y: int, w: int) -> void :
		tile(x + 1, y + w - 3, w - 2, 3)
		tile(x, y, w, w - 3)
		box(x + 1, y + 1, w - 4, w - 7, INK)
		box(x + 2, y + 2, w - 5, w - 8, TEAL)
		box(x + w - 4, y + w - 6, 1, 1, Color.GREEN)
	func _draw() -> void :
		var factor: = size.x / 16.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * factor)
		match kind:
			0, 9:
				monitor(1, 1, 14)
				if kind == 0:
					tile(7, 6, 9, 8)
					box(8, 7, 6, 1, NAVY)
					for j in 6: box(8 + j, 9, 1, 3, [Color.RED, SUN, Color.LIME, AQUA, Color.BLUE, Color.MAGENTA][j])
				else:
					for j in 3: tile(8, 8 + 2 * j, 8, 3, TEAL)
					box(9, 9, 1, 1, AQUA)
					box(9, 11, 1, 1, SUN)
			1:
				draw_circle(Vector2(8, 8), 7.5, INK)
				draw_circle(Vector2(7.5, 7.5), 7, NAVY)
				draw_circle(Vector2(8, 8), 6, WHITE)
				for n in 12:
					var p: = Vector2(8, 8) + Vector2.UP.rotated(n * TAU / 12.0) * 5
					draw_circle(p, 0.35, NAVY)
				for pair in [[float(now.get("hour", 10)) + float(now.get("minute", 10)) / 60, 12, 3.0], [now.get("minute", 10), 60, 4.0], [now.get("second", 30), 60, 4.4]]:
					var second: bool = pair[2] > 4.0
					draw_line(Vector2(8, 8), Vector2(8, 8) + Vector2.UP.rotated(float(pair[0]) * TAU / pair[1]) * pair[2], Color.RED if second else INK, 0.23 if second else 0.62)
				draw_circle(Vector2(8, 8), 0.55, INK)
			2:
				draw_polyline(PackedVector2Array([Vector2(3, 5), Vector2(3, 2), Vector2(5, 1), Vector2(8, 2), Vector2(8, 5)]), INK, 1)
				tile(4, 4, 9, 10)
				box(5, 5, 6, 3, WHITE)
				box(7, 5, 1, 3, INK)
				box(4, 8, 8, 1, SHADE)
				box(5, 9, 1, 3, WHITE)
				box(6, 13, 5, 1, SHADE)
			3:
				box(7, 1, 1, 4, INK)
				tile(0, 4, 16, 9)
				for row in 3:
					for col in 6: box(2 + col * 2, 5 + row * 2, 1, 1, NAVY)
				box(4, 10, 6, 1, WHITE)
			4:
				box(1, 6, 5, 5, INK)
				box(2, 7, 4, 2, SUN)
				for n in 5:
					box(4 + n, 5 - n, 1, 7 + 2 * n, INK)
					box(4 + n, 6 - n, 1, 4 + 2 * n, SUN)
					box(4 + n, 9 + n, 1, 1, Color("c06000"))
				for n in 2: draw_arc(Vector2(8, 8), 4 + n * 3, -0.88, 0.88, 8, NAVY, 1)
			5:
				tile(3, 1, 10, 9, WHITE)
				tile(1, 5, 14, 7)
				box(2, 6, 10, 1, INK)
				box(12, 8, 1, 1, Color.LIME)
				tile(3, 9, 10, 6, WHITE)
				box(4, 10, 6, 1, SHADE)
				box(4, 12, 4, 1, SHADE)
			6:
				tile(0, 3, 15, 11, SUN)
				tile(4, 1, 11, 13, WHITE)
				for n in 8:
					box(9 - int(n / 2.5), 3 + n, 1, 1, NAVY)
					box(9 + int(n / 2.5), 3 + n, 1, 1, NAVY)
				box(7, 8, 5, 1, NAVY)
			7:
				box(3, 7, 1, 7, INK)
				box(3, 13, 10, 1, INK)
				monitor(0, 0, 10)
				monitor(6, 6, 10)
			8:
				tile(1, 1, 12, 11)
				box(2, 2, 9, 2, NAVY)
				box(2, 5, 8, 4, WHITE)
				draw_circle(Vector2(11, 11), 4.6, INK)
				draw_circle(Vector2(11, 11), 3.9, SILVER)
				draw_line(Vector2(8, 9), Vector2(14, 13), AQUA, 1)
				draw_circle(Vector2(11, 11), 1, INK)
			10:
				tile(1, 7, 14, 6)
				box(2, 9, 10, 2, INK)
				for n in 3: box(3 + n * 2, 9, 1, 1, Color.LIME)
				box(2, 2, 12, 2, NAVY)
				for n in [2, 11]: box(n, 2, 3, 4, NAVY)
			11:
				draw_circle(Vector2(8, 8), 7.3, INK)
				draw_circle(Vector2(8, 8), 6.6, NAVY)
				for r in [Rect2(4, 3, 5, 3), Rect2(7, 4, 4, 1), Rect2(3, 5, 3, 3), Rect2(5, 7, 4, 3), Rect2(7, 10, 2, 3), Rect2(11, 6, 3, 3)]:
					draw_rect(r, Color("00bd56"))
				draw_arc(Vector2(8, 8), 5.9, 3.4, 4.6, 8, AQUA, 1)

var current: = -1
var tab_index: = 0
var desktop
var status: Label
var grid: GridContainer
var dialog: PanelContainer
var title: Label
var detail_icon: Glyph
var heading: Label
var fields: Array[Label] = []
var tabs: Array[Button] = []
var ok: Button
var icons: Array[Button] = []

func setup(host: Node, window: Dictionary, compact: bool) -> void :
	desktop = host
	name = "ControlPanelApplets"
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	status = window.status
	grid = GridContainer.new()
	grid.add_theme_constant_override("v_separation", 4 if compact else 8)
	grid.add_theme_constant_override("h_separation", 4)
	window.body.add_child(grid)
	grid.columns = 4
	grid.resized.connect(_fit_grid)
	for i in APPS.size():
		var b: = Button.new()
		b.name = "Applet_%02d" % i
		b.custom_minimum_size = Vector2(78, 65 if compact else 76)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.accessibility_name = APPS[i][0]
		b.accessibility_description = APPS[i][1]
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var hover: StyleBox = desktop._computer_box(Color("e7effb"), Color("9db9db"), 1, 0, 0, 0)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.add_theme_stylebox_override("focus", desktop._w98_style(FOCUS, Color.TRANSPARENT, 1, 1))
		grid.add_child(b)
		var contents: = VBoxContainer.new()
		b.add_child(contents)
		contents.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		contents.mouse_filter = MOUSE_FILTER_IGNORE
		contents.alignment = BoxContainer.ALIGNMENT_CENTER
		contents.add_child(Glyph.new(i))
		var label: Label = desktop._computer_label(APPS[i][0], 12, Color.BLACK, true)
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		contents.add_child(label)
		b.mouse_entered.connect(_describe.bind(i))
		b.focus_entered.connect(_describe.bind(i))
		b.mouse_exited.connect(_describe.bind(-1))
		b.focus_exited.connect(_describe.bind(-1))
		b.pressed.connect(_open.bind(i))
		icons.append(b)
	_build_sheet()
	get_parent().visibility_changed.connect(_page_visibility)
	resized.connect(_fit_sheet)

func _fit_grid() -> void :
	grid.columns = clampi(int((grid.size.x + 4) / 90), 1, 4)

func _fit_sheet() -> void :
	dialog.custom_minimum_size.x = clampf(size.x - 14.0, 226.0, 356.0)

func _page_visibility() -> void :
	if not get_parent().is_visible_in_tree():
		current = -1
		hide()
		status.text = COUNT

func _describe(index: int) -> void :
	if not visible:
		status.text = COUNT if index < 0 else APPS[index][1]

func _button(parent: Control, key: String, caption: String, width: int, action: Callable) -> Button:
	var b: = Button.new()
	b.name = key
	b.text = caption
	desktop._computer_style_button(b, BLUE, Vector2(width, 24 if key == "ControlClose" else 30), 13, 4.0)
	if action.is_valid():
		b.pressed.connect(desktop._play_keyboard_tap)
		b.pressed.connect(action)
	else:
		b.disabled = true
	parent.add_child(b)
	return b

func _panel(parent: Control, kind: int, margin: int, color: Color = FACE) -> PanelContainer:
	var p: = PanelContainer.new()
	p.add_theme_stylebox_override("panel", desktop._w98_style(kind, color, margin, margin))
	parent.add_child(p)
	return p

func _build_sheet() -> void :
	var center: = CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dialog = _panel(center, RAISED, 4)
	_fit_sheet()
	var col: = VBoxContainer.new()
	dialog.add_child(col)
	var title_bar: = _panel(col, TITLE, 2, BLUE)
	var header: = HBoxContainer.new()
	title_bar.add_child(header)
	title = desktop._computer_label("", 13, Color.WHITE)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	var x: = _button(header, "ControlClose", "×", 28, dismiss)
	var tabs_row: = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 0)
	col.add_child(tabs_row)
	for i in 2:
		var b: = _button(tabs_row, "ControlTab_%d" % i, "", 95 if i == 0 else 124, _show_tab.bind(i))
		tabs.append(b)
	var interior: = _panel(col, GROOVE, 9)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	interior.add_child(row)
	detail_icon = Glyph.new(0, 56)
	row.add_child(detail_icon)
	var lines: = VBoxContainer.new()
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(lines)
	heading = desktop._computer_label("", 14, BLUE)
	lines.add_child(heading)
	lines.add_child(desktop._computer_rule())
	for i in 3:
		var line: Label = desktop._computer_label("", 13, Color.BLACK)
		lines.add_child(line)
		fields.append(line)
	var action_row: = HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(action_row)
	ok = _button(action_row, "ControlOK", "确定", 68, dismiss)
	var cancel: = _button(action_row, "ControlCancel", "取消", 68, dismiss)
	_button(action_row, "ControlApply", "应用(A)", 72, Callable())

	var order: = [x, tabs[0], tabs[1], ok, cancel]
	for i in order.size():
		var b: Button = order[i]
		b.focus_next = b.get_path_to(order[(i + 1) % order.size()])
		b.focus_previous = b.get_path_to(order[i - 1])
		b.focus_neighbor_top = b.focus_previous
		b.focus_neighbor_bottom = b.focus_next
		b.focus_neighbor_left = b.focus_previous
		b.focus_neighbor_right = b.focus_next

func _open(index: int) -> void :
	if visible: return
	desktop._play_keyboard_tap()
	current = index
	title.text = " " + str(APPS[current][0]) + " 属性"
	detail_icon.kind = index
	detail_icon.queue_redraw()
	for i in tabs.size():
		tabs[i].text = APPS[index][2 + i][0]
	show()
	_show_tab(0)
	ok.grab_focus()

func _show_tab(index: int) -> void :
	if current < 0: return
	tab_index = index
	var data: Array = APPS[current][index + 2]
	heading.text = data[1]
	for i in 3:
		fields[i].text = data[i + 2]
	for i in tabs.size():
		var bg: StyleBox = desktop._w98_style(RAISED if i == index else SUNKEN, FACE if i == index else Color("aaaaaa"), 4, 4)
		tabs[i].add_theme_stylebox_override("normal", bg)
	if current == 1: update_clock(Time.get_datetime_dict_from_system())

func update_clock(now: Dictionary) -> void :
	if current != 1: return
	detail_icon.now = now
	detail_icon.queue_redraw()
	if tab_index == 0:
		fields[0].text = "%04d 年 %d 月 %d 日" % [now.year, now.month, now.day]
		fields[1].text = "星期" + "日一二三四五六"[now.weekday]
		fields[2].text = "%02d:%02d:%02d" % [now.hour, now.minute, now.second]

func dismiss() -> void :
	var previous: = current
	current = -1
	hide()
	if previous >= 0 and grid.is_visible_in_tree():
		icons[previous].grab_focus()
