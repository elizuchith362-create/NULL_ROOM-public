extends Node

const GAME = preload("res://minigames/dark_ruins/game/main.tscn")
const RULES = preload("res://minigames/dark_ruins/game/skill_lab_rules.gd")
const FENCE = preload("res://minigames/dark_ruins/game/fencing.gd")
const GEAR = preload("res://minigames/dark_ruins/game/skill_gear.gd")
const OVERLAY = preload("res://minigames/dark_ruins/game/skill_lab_overlay.gd")
const CLIP_FRAMES: = 198
const FOLEY_CLIPS: = [0, 1, 3, 9]
const DECK = [
	["fireball", "火球术", "远程直射 · 撞击爆散 · 每关四次"], 
	["crossbow", "弩箭", "停步瞄准 · 再按发射 · 随后装填"], 
	["shield", "盾牌", "迎着攻击举盾 · 格挡后震退对手"], 
	["rope", "绳索", "只钩正上方 · 按住收绳 · 松手脱离"], 
	["rewind", "残影回溯", "先留残影 · 再按回到记录位置"], 
	["roll", "翻滚", "从背后越过敌人 · 两格充能"], 
	["rage", "热血沸腾", "消耗一格生命 · 换两格临时生命和强化"], 
	["double_jump", "二段跳", "空中再跳一次 · 落地恢复"], 
	["wall_jump", "攀墙墙跳", "抓墙上攀 · 向外蹬离"], 
	["wings", "魔法翼", "短时间控制升降 · 越过断层"], 
	["downslash", "空中下劈", "下降时下劈 · 命中尖刺强力反弹"], 
]
var game: Node
var overlay: Control
var bank
var gear: Node3D
var clip: = 0
var frame_in: = 0
var snapshots: Array[Dictionary] = []
var done: = false
var cue_players: Array[AudioStreamPlayer] = []
var sound_cursor: = 0
var sound_bank: Dictionary = {}
var audio_events: Array[Dictionary] = []
var movie_step: = 0
var last_swing_age: = -1
var boot_stride: = 0.0

func clip_length() -> int:
	if focus_bow: return 388
	if focus_rope: return 210
	if focus_foley and clip == 0: return 174
	if focus_foley and clip == 9: return 299
	if clip == 1: return 314
	if clip == 9: return 345
	if clip == 3: return 258
	if clip == 6: return 240
	return CLIP_FRAMES

func consume_audio() -> void :
	for name in bank.sounds:
		if not sound_bank.has(name):
			var path: String = "res://minigames/dark_ruins/audio/skill_lab/" + str(name) + ".wav"
			if not ResourceLoader.exists(path):
				push_error("Missing skill cue: " + name)
				continue
			sound_bank[name] = load(path)
		var voice: = cue_players[sound_cursor]
		sound_cursor = (sound_cursor + 1) % cue_players.size()
		voice.stream = sound_bank[name]
		voice.pitch_scale = 1.0
		voice.volume_db = -11.0 if name in ["slash", "hit", "player_hurt_chip", "boots_step"] else -1.5
		if name in ["rope_pull", "rope_pull_b", "rope_pull_c"]: voice.volume_db = -0.1
		if name == "rope_hook": voice.volume_db = -9.0
		if name in ["fire_explosion", "rope_tension", "wing_beat", "wing_beat_b", "wing_beat_c"]: voice.volume_db = -0.5
		voice.play()
		audio_events.append({"frame": movie_step, "clip": clip, "cue": name})

var proof_path: = OS.get_environment("SKILL_LAB_PROOF")
var render_capture: = OS.has_environment("SKILL_LAB_CAPTURE")
var focus_rope: = OS.has_environment("SKILL_LAB_ROPE_REEL")
var focus_bow: = OS.has_environment("SKILL_LAB_BOW_REEL")
var focus_wings: = OS.has_environment("SKILL_LAB_WINGS_REEL")
var focus_foley: = focus_bow or focus_rope or focus_wings or OS.has_environment("SKILL_LAB_FOLEY_REEL")

func capture_deck() -> Array:
	if focus_wings: return [9]
	return [1] if focus_bow else ([3] if focus_rope else FOLEY_CLIPS)

func tile(a: float, b: float, h: float, kind: String = "floor") -> Dictionary:
	return {"x0": a, "x1": b, "y": h, "kind": kind, "lane": 0, "s0": a - 20.0, "s1": b - 20.0, "home_y": h, "home_x0": a, "home_x1": b}

func foe(x: float, face: int, hp: int) -> Dictionary:
	return {"kind": "unfaced", "x": x, "y": 0.0, "face": face, "hp": hp, "minx": x - 19.0, "maxx": x + 19.0, "lane": 0, "s": 0}

func _ready() -> void :
	game = GAME.instantiate()
	game.manual = true
	game.embedded = true
	game.fx_snd = false
	add_child(game)
	gear = GEAR.new()
	game.world.add_child(gear)
	for i in 10:
		var voice: = AudioStreamPlayer.new()
		add_child(voice)
		cue_players.append(voice)
	game.hud.hide()
	game.set_process(false)
	var layer: = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	overlay = OVERLAY.new();overlay.arena = self;overlay.view = game.eye
	overlay.cine_font = SystemFont.new();overlay.cine_font.font_names = PackedStringArray(["Noto Sans CJK SC", "DejaVu Sans"])
	overlay.heading = SystemFont.new();overlay.heading.font_names = PackedStringArray(["Noto Serif CJK SC", "DejaVu Serif"])
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if focus_bow: clip = 1
	elif focus_rope: clip = 3
	elif focus_wings: clip = 9
	reset_clip()

func tick_lab(input: Dictionary) -> void :
	var old_hurt: int = game.run.hurt_serial
	game.tick(input)
	if game.run.hurt_serial != old_hurt: bank.cue("player_hurt_chip")
	var swing: int = game.run.p.swing
	if swing != 0:
		var age: int = FENCE.length(swing) - game.run.p.attack
		if age == FENCE.first(swing) - 1 and age != last_swing_age: bank.cue("slash")
		last_swing_age = age
	else: last_swing_age = -1
	if not game.run.impact_events.is_empty() and swing != 0 and not bank.sounds.has("dive_hit"):
		bank.cue("hit")
	if game.run.p.ground and bank.roll == 0 and absf(game.run.p.vx) > 0.5:
		boot_stride += absf(game.run.p.vx)
		if boot_stride > 29.0:
			boot_stride -= 29.0;bank.cue("boots_step")
	consume_audio()

func _process(dt: float) -> void :
	if not is_instance_valid(game): return


	var physical: Dictionary = game.run.p
	if bank.rope_lift != 0.0:
		game.run.p = physical.duplicate()
		game.run.p.y -= bank.rope_lift
	game.visual(dt)
	game.run.p = physical

	game.eye.size = 0.035 * 260.0
	if clip in [3, 9]: game.eye.position.y += 0.035 * (13.0 if clip == 3 else 6.0)
	gear.update_gear(game.run, bank, game.eye, game.actors.cape.position)
	if not done: overlay.queue_redraw()

func reset_clip() -> void :
	var who: String = DECK[clip][0]
	var start: = 135.0
	var ground: Array = [tile(20.0, 540.0, 0.0)]
	var enemies: Array = []
	var hazards: Array = []
	match who:
		"fireball", "crossbow": enemies.append(foe(260.0, -1, 3))
		"shield": enemies.append(foe(165.0, -1, 4))
		"rope":
			ground.append(tile(160.0, 193.0, -37.0, "shelf"))
			ground.append(tile(111.0, 190.0, -82.0, "shelf"))
		"roll": enemies.append(foe(169.0, 1, 4))
		"rage": enemies.append(foe(172.0, -1, 3))
		"wall_jump":
			start = 204.0
			ground = [tile(20.0, 224.0, 0.0), tile(224.0, 500.0, -87.0)]
		"wings": ground = [tile(20.0, 172.0, 0.0), tile(253.0, 540.0, 0.0)]
		"downslash":
			start = 185.0
			enemies.append(foe(186.0, 1, 3))
			hazards.append({"x0": 185.0, "x1": 207.0, "y": 0.0, "lane": 0, "s": 165.0, "w": 22.0})
	var map: Dictionary = {"length": 570.0, "route": 414.0, "platforms": ground, "hazards": hazards, "enemies": enemies, "gaps": [], "rises": [], "signs": [], "checks": [], "regions": [], "turns": [], "theme": "deep" if clip % 3 == 2 else "forest", "seed": 25847, "mage_start": {"x": -1000.0, "y": 0.0}, "mage_end": {"x": -1000.0, "y": 0.0}, "sections": [{"x": 20.0, "y": 0.0, "s": 0.0, "lane": 0, "route": 0.0, "title": "技能试验场", "sub": ""}], "start": {"x": start, "y": 0.0, "lane": 0}, "exit": {"x": 550.0, "y": 0.0, "lane": 0}}
	game.map = map
	game.run.setup(map)
	if focus_rope and OS.get_environment("SKILL_LAB_ROPE_FACE") == "-1": game.run.p.face = -1
	var old: Node = game.scenics
	game.world.remove_child(old);old.queue_free()
	game.make_scenics()
	bank = RULES.new();game.run.skills = bank
	if who == "downslash":
		game.run.p.y = -94.0;game.run.p.ground = false;game.run.support = -1
	if who == "roll": game.run.mobs[0].mode = "recover";game.run.mobs[0].age = 0
	if who == "shield":
		game.run.mobs[0].x = 155.0;game.run.mobs[0].mode = "windup";game.run.mobs[0].age = 3
	game.reset_camera()
	gear.reset()
	overlay.bank = bank;overlay.run = game.run
	overlay.queue_redraw()
	frame_in = 0
	boot_stride = 0.0
	last_swing_age = -1

func script_input(t: int) -> Dictionary:
	var who: String = DECK[clip][0]
	var c: Dictionary = {}
	match who:
		"fireball":
			if t == 22: c.skill = who
		"crossbow":
			if focus_bow:
				var heading: = -1.0 if OS.get_environment("SKILL_LAB_BOW_FACE") == "-1" else 1.0
				if t == 16 or t == 82 or t == 334: c.skill = who
				if t >= 17 and t <= 82:
					var sweep: = smoothstep(25.0, 43.0, float(t))
					var pitch: = lerpf( - 0.65, 0.56, sweep)
					if t >= 49: pitch = lerpf(0.56, - 0.59, smoothstep(49.0, 75.0, float(t)))
					c.aim = Vector2(heading, pitch)
				if t >= 334 and t < 366: c.aim = Vector2( - heading, 0.42)
				if t == 360: c.skill = "cancel"
			else:
				if t == 20 or t == 56: c.skill = who
				if t >= 21 and t < 55: c.aim = Vector2(1.0, lerpf( - 0.22, 0.04, clampf((t - 26.0) / 17.0, 0.0, 1.0)))
		"shield":
			if t == 13: c.skill = who
			c.skill_hold = t >= 13 and t < 67
		"rope":
			if t == 23: c.skill = who
			c.rope_hold = t >= 23 and t < 226
		"rewind":
			if t == 18 or t == 94: c.skill = who
			if t >= 32 and t < 82: c.axis = 1.0
		"roll":
			if t == 19: c.skill = who
		"rage":
			if t == 15: c.skill = who
			if t == 37 or t == 65 or t == 94: c.attack_pulse = true
		"double_jump":
			if t == 18: c.jump = true
			if t >= 18 and t < 68: c.hold = true;c.axis = 1.0
			if t == 37: c.skill = who
		"wall_jump":
			c.axis = 1.0 if t < 63 else -1.0
			if t == 16: c.jump = true
			c.hold = t >= 16 and t < 90
			c.grip = t >= 22 and t <= 63
			c.climb_y = -1.0
			if t == 63: c.skill = who;c.axis = 1.0
		"wings":
			if t == 20 or t == 232: c.skill = who
			if t >= 38 and t <= 130: c.axis = 1.0
			if t >= 20 and t < 232: c.climb_y = - 0.8 if t < 65 else (0.58 if t >= 133 and t < 181 else 0.0)
		"downslash":
			if t == 16: c.skill = who
			if t >= 30 and t <= 57: c.axis = 1.0
	return c

func _physics_process(_dt: float) -> void :
	if done: return
	if render_capture or not proof_path.is_empty():
		frame_in += 1
		movie_step += 1
		tick_lab(script_input(frame_in))
		record_proof()
		if frame_in >= clip_length():
			if focus_foley:
				var at: = capture_deck().find(clip) + 1
				if at >= capture_deck().size(): finish();return
				clip = capture_deck()[at]
			else:
				if clip >= DECK.size() - 1: finish();return
				clip += 1
			reset_clip()
	else:
		frame_in = mini(frame_in + 1, CLIP_FRAMES)
		var c = {"axis": float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), "hold": Input.is_physical_key_pressed(KEY_K), "grip": Input.is_physical_key_pressed(KEY_W), "climb_y": float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))}
		if pressed_jump: c.jump = true
		if pressed_attack: c.attack_pulse = true
		if not pending.is_empty(): c.skill = pending
		c.rope_hold = Input.is_physical_key_pressed(KEY_F)
		c.skill_hold = c.rope_hold
		c.parkour = DECK[clip][0]
		if bank.aiming:
			var target: = get_viewport().get_mouse_position()
			var a: Vector2 = overlay.current_bow_screen_origin()
			var delta: = target - a
			delta.y /= game.eye.global_basis.y.y
			c.aim = delta.normalized()
		pending = "";pressed_jump = false;pressed_attack = false
		tick_lab(c)
	overlay.queue_redraw()

var pending: = ""
var pressed_jump: = false
var pressed_attack: = false
func _unhandled_key_input(event: InputEvent) -> void :
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_RIGHT: clip = (clip + 1) % DECK.size();reset_clip()
		KEY_LEFT: clip = posmod(clip - 1, DECK.size());reset_clip()
		KEY_F: pending = DECK[clip][0]
		KEY_G:
			if DECK[clip][0] == "wings": pending = "wings"
		KEY_C:
			if DECK[clip][0] == "wall_jump": pending = "wall_jump"
		KEY_R: reset_clip()
		KEY_K: pressed_jump = true
		KEY_J: pressed_attack = true
		KEY_Q: pending = "cancel"

func record_proof() -> void :
	var slot: = capture_deck().find(clip) if focus_foley else clip
	if snapshots.size() <= slot: snapshots.append({"id": DECK[clip][0], "casts": 0, "blocked": 0, "lowest_y": 0.0, "highest_x": 0.0, "lowest_hp": 999.0, "ward": 0, "effects": {}})
	var test: Dictionary = snapshots[slot]
	test.casts = bank.casts;test.blocked = bank.blocked
	test.lowest_y = minf(test.lowest_y, game.run.p.y)
	test.highest_x = maxf(test.highest_x, game.run.p.x)
	if not game.run.mobs.is_empty(): test.lowest_hp = minf(test.lowest_hp, game.run.mobs[0].hp)
	test.ward = maxi(test.ward, bank.ward)
	if bank.blocked > 0 and not test.has("guard_hp"): test.guard_hp = game.run.p.hp
	if clip == 6 and frame_in == 29: test.rage_hp = game.run.p.hp
	for f in bank.effects: test.effects[f.kind] = true
	var sf: int = game.actors.skill_active_frame(game.run.p)
	if sf >= 0: test.get_or_add("animated_frames", {})[str(sf)] = true
	var flight_cel: int = game.actors.flight_vis_frame
	if flight_cel >= 0: test.get_or_add("flight_vis_frames", {})[str(flight_cel)] = true
	if bank.aiming: test.aimed = true
	if bank.rail != 0: test.gripped = true
	if bank.flight > 0: test.flew = true
	if bank.cooldowns.get("wings", 0) > 0: test.flight_cooldown = true
	if clip == 3 and game.run.p.ground and game.run.p.y == -82.0: test.rope_mantled = true
	if game.run.p.get("rage_blade", false): test.red_sword = true
	if not bank.anchor.is_empty(): test.rope_anchor = [bank.anchor.at.x, bank.anchor.at.y]
	if not bank.rope_visual.is_empty(): test.get_or_add("rope_stages", {})[bank.rope_visual.phase] = true
	if gear.shield.visible: test.shield_mesh = true
	if gear.wings[0].visible and gear.wings[1].visible: test.wing_meshes = true
	if bank.plunge: test.dived = true
	if clip == 4 and frame_in == 114: test.recall_x = game.run.p.x
	if clip == 10 and game.run.p.vy < 0.0: test.bounced = true

func finish() -> void :
	done = true
	if not proof_path.is_empty():
		var out: = FileAccess.open(proof_path, FileAccess.WRITE)
		out.store_string(JSON.stringify(snapshots, "  "))
		var cues: = FileAccess.open(proof_path + ".cues.json", FileAccess.WRITE)
		cues.store_string(JSON.stringify(audio_events))
	print(JSON.stringify(snapshots))
	get_tree().quit()
