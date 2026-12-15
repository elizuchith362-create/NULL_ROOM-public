extends Node

const GAME = preload("res://minigames/dark_ruins/game/main.tscn")
const Pursuer = preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const Guard = preload("res://minigames/dark_ruins/game/stagger_guard.gd")
var game: Node
var title: Label
var tick_in: = 0
var section: = 0
var proof: Array[Dictionary] = []
var switches: Array[Dictionary] = []
var audible: Array[Dictionary] = []
var guarded: Array[Dictionary] = []
var bleeding: Array[Dictionary] = []
var shove_proof: Array[Dictionary] = []
var blood_label: = ""
var blood_label_until: = -1
var was_guarded: = false
var caption: = false
var capture: = OS.has_environment("BLADE_PURSUER_RECORD")
var proof_target: = OS.get_environment("BLADE_PURSUER_PROOF")
func row(a: float, b: float, h: float) -> Dictionary:
	return {"x0": a, "x1": b, "y": h, "kind": "floor", "lane": 0, "s0": a - 20.0, "s1": b - 20.0, "home_y": h, "home_x0": a, "home_x1": b}
func specimen(x: float, face: = 1) -> Dictionary:
	return {"kind": Pursuer.ID, "x": x, "y": 0.0, "hp": 5.0, "face": face, "lane": 0, "minx": x - 10.0, "maxx": x + 18.0, "hunter_alert": false, "hunter_ground": true}
func _ready() -> void :
	game = GAME.instantiate()
	game.embedded = true
	game.manual = capture
	add_child(game)
	if capture:
		game.set_process(false)
		game.hud.hide()
		game.sfx.cue_played.connect(captured_cue)
	var c: = CanvasLayer.new()
	c.layer = 20
	add_child(c)
	title = Label.new()
	var font: = SystemFont.new()
	font.font_names = PackedStringArray(["Noto Sans CJK SC", "DejaVu Sans"])
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("#f2e4cd"))
	title.add_theme_color_override("font_shadow_color", Color("#262930"))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.position = Vector2(24, 24)
	c.add_child(title)
	set_stage(0)
func set_stage(n: int) -> void :
	section = n
	tick_in = 0
	blood_label_until = -1
	was_guarded = false
	game.auto_start_level(1)
	game.run.skills = null
	var x0: = 142.0 if n == 0 else 224.0
	var y0: = 0.0 if n == 0 else -32.0
	var m: = specimen(215.0 if n == 0 else 145.0)
	var floors: = [row(20.0, 800.0, 0.0)] if n == 0 else [row(20.0, 188.0, 0.0), row(188.0, 800.0, -32.0)]
	var data = {"length": 850.0, "route": 800.0, "platforms": floors, "hazards": [], "enemies": [m], "gaps": [], "rises": [], "signs": [], "checks": [], "regions": [], "turns": [], "theme": "deep", "seed": 31764, "mage_start": {"x": -1000.0, "y": 0.0}, "mage_end": {"x": -1000.0, "y": 0.0}, "sections": [{"x": 20.0, "y": 0.0, "s": 0.0, "lane": 0, "route": 0.0, "title": "利刃追击者", "sub": ""}], "start": {"x": x0, "y": y0, "lane": 0}, "exit": {"x": 817.0, "y": y0, "lane": 0}}
	game.map = data
	game.run.setup(data)
	var old: Node = game.scenics
	game.world.remove_child(old)
	old.queue_free()
	game.make_scenics()
	game.reset_camera()
	title.text = ("利刃追击者  /  发现、追击、斩击" if n == 0 else "利刃追击者  /  跃上高台") if capture else "利刃追击者试验场 · R 重来 / T 切换高台"
	proof.append({"section": n, "seen": false, "modes": {}, "x": m.x, "min_x": m.x, "max_x": m.x, "max_step_y": m.y, "patrol_min": m.minx, "patrol_max": m.maxx, "min_hp": 5.0, "hero_hp": 5, "cels": {}, "leap_landed": false})
func captured_cue(key: String) -> void :
	if not (key.begins_with("hunter_") or key.begins_with("monster_hit_")): return
	var mob: Dictionary = game.run.mobs[0]
	audible.append({"n": section, "f": tick_in, "key": key, "alert": bool(mob.get("hunter_alert", false)), "ground": bool(mob.get("hunter_ground", true)), "mode": mob.mode, "speed": absf(mob.vx)})

func observed() -> void :
	var m: Dictionary = game.run.mobs[0]
	var f: Dictionary = proof[section]
	f.seen = f.seen or bool(m.get("hunter_alert", false))
	f.modes[m.mode] = true
	var protected: = Guard.active(m, game.run.elapsed)
	f.cels[str(Pursuer.cel(m))] = true
	if not guarded.is_empty() or protected:
		if protected != was_guarded:
			guarded.append({"n": section, "f": tick_in, "on": protected, "hp": m.hp, "deadline": int(m.get("armor_until", 0))})
			was_guarded = protected
	if capture and section == 0:
		title.text = "利刃追击者  /  霸体中：受伤但不硬直" if protected else "利刃追击者  /  2 秒内命中两次触发霸体"
	f.min_x = minf(f.min_x, m.x);f.max_x = maxf(f.max_x, m.x)
	f.max_step_y = minf(f.max_step_y, m.y)
	f.min_hp = minf(f.min_hp, m.hp)
	f.hero_hp = mini(f.hero_hp, int(game.run.p.hp))
	if m.x >= 188.0 and absf(m.y + 32.0) < 0.03: f.leap_landed = true
	if switches.is_empty() or switches[-1].n != section or switches[-1].mode != m.mode:
		switches.append({"n": section, "f": tick_in, "mode": m.mode})
func _physics_process(_dt: float) -> void :
	if not capture: return
	tick_in += 1
	var action: Dictionary = {}
	if section == 0:
		if tick_in >= 104 and tick_in <= 143: action.axis = -1.0
		if tick_in in [164, 174, 199, 225, 235, 261, 280]: action.attack_pulse = true
		if tick_in >= 150 and tick_in <= 176: action.axis = 1.0
	else:
		if tick_in >= 100 and tick_in <= 140: action.axis = 1.0
		if tick_in == 174: action.attack_pulse = true
	var start_x: float = game.run.mobs[0].x
	game.tick(action)
	for hit in game.run.impact_events:
		shove_proof.append({"n": section, "f": tick_in, "swing": hit.swing, "shoved": hit.get("shoved", false), "dx": game.run.mobs[0].x - start_x, "face": hit.face})
	var guarded_hit: = Guard.active(game.run.mobs[0], game.run.elapsed)
	for event in game.run.damage_events:
		bleeding.append({"n": section, "f": tick_in, "target": event.target, "guarded": guarded_hit})
	observed()
	if not game.run.damage_events.is_empty():
		var event: Dictionary = game.run.damage_events.back()
		blood_label = "主角受伤  /  同一套血花" if event.target == "hero" else ("霸体受击  /  不后退" if guarded_hit else "非霸体受击  /  按剑势小幅后退")
		blood_label_until = tick_in + 28
	if tick_in <= blood_label_until: title.text = blood_label
	if tick_in >= (318 if section == 0 else 228):
		if section == 0: set_stage(1)
		else:
			if not proof_target.is_empty():
				var out: = FileAccess.open(proof_target, FileAccess.WRITE)
				out.store_string(JSON.stringify({"proof": proof, "switches": switches, "audio": audible, "armored": guarded, "blood": bleeding, "shove": shove_proof}, "  "))
			get_tree().quit()
func _process(dt: float) -> void :
	if capture:
		game.visual(dt)
		game.eye.size = 0.035 * 215.0
func _unhandled_key_input(e: InputEvent) -> void :
	if capture or not e is InputEventKey or not e.pressed or e.echo: return
	if e.physical_keycode == KEY_R: set_stage(section)
	if e.physical_keycode == KEY_T: set_stage(1 - section)
