extends CanvasLayer
## Local opt-in diagnostic. No network or persistent logs created by this node.
const DEFAULT_ENABLED := false
var scope_label: String = "ROOM"
var _label: Label
var _elapsed := 0.0

static func enabled() -> bool:
	return DEFAULT_ENABLED or OS.get_cmdline_user_args().has("--perf") or FileAccess.file_exists("user://nullroom_perf_debug.flag")

func _ready() -> void:
	layer = 110 if scope_label == "ROOM" else 200
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = Vector2(8, 8)
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)
	_sample()

func _process(delta: float) -> void:
	_elapsed += maxf(0.0, delta)
	if _elapsed < 1.0: return
	_elapsed = 0.0
	_sample()

static func _tenth(value:float) -> float:
	return roundf(value * 10.0) / 10.0

func _sample() -> void:
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var state := ""
	if scope_label == "DARK RUINS":
		var host := get_parent()
		var r = host.get("run")
		if r != null:
			var nearby := 0
			for m in r.mobs:
				if m.hp > 0 and m.lane == r.p.lane and absf(float(m.x)-float(r.p.x)) < 440.0: nearby += 1
			state = " L%d %s mobs near:%d/%d" % [int(host.get("level_id")), r.state, nearby, r.mobs.size()]
	var line := "%s%s | %.0f FPS\nProcess %.1f ms | Physics %.1f ms\nMem %.1f MB | VRAM %.1f MB\nNodes %d | Orphans %d | Draw %d | Prims %d" % [scope_label,state,fps,_tenth(process_ms),_tenth(physics_ms),_tenth(mem_mb),_tenth(vram_mb),nodes,orphans,calls,primitives]
	_label.text = line
	print("[NULLROOM PERF] ", line.replace("\n", " | "))
