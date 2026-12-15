extends Node
signal cue_played(key: String)
var bank: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var cursor: = 0
var bed: AudioStreamPlayer
var running: = false

const COMBAT_PATHS = {
	"shaft_tick": "res://minigames/dark_ruins/audio/skill_lab/bow_latch.wav", 
	"shaft_drop": "res://minigames/dark_ruins/audio/skill_lab/bow_shot.wav", 
	"slash": "res://minigames/dark_ruins/audio/combat/slash.wav", "chop": "res://minigames/dark_ruins/audio/combat/chop.wav", 
	"thrust": "res://minigames/dark_ruins/audio/combat/thrust.wav", "hit": "res://minigames/dark_ruins/audio/combat/hit.wav", 
	"counter": "res://minigames/dark_ruins/audio/combat/counter.wav", "omen": "res://minigames/dark_ruins/audio/combat/omen.wav", 
	"hurt": "res://minigames/dark_ruins/audio/combat/player_hurt_chip.wav", 
	"monster_hit_1": "res://minigames/dark_ruins/audio/combat/monster_hit_1.wav", 
	"monster_hit_2": "res://minigames/dark_ruins/audio/combat/monster_hit_2.wav", 
	"monster_hit_3": "res://minigames/dark_ruins/audio/combat/monster_hit_3.wav", 
	"hunter_swing": "res://minigames/dark_ruins/audio/combat/hunter_swing.wav", 
	"hunter_step_1": "res://minigames/dark_ruins/audio/combat/hunter_step_1.wav", 
	"hunter_step_2": "res://minigames/dark_ruins/audio/combat/hunter_step_2.wav", 
	"hunter_step_3": "res://minigames/dark_ruins/audio/combat/hunter_step_3.wav"
}
const CUE_DB = {"shaft_tick": -14.0, "shaft_drop": -10.0, "slash": -9.4, "chop": -8.7, "thrust": -7.5, "foe_slash": -12.0, "hit": -8.0, "counter": -7.6, "omen": -10.5, "hurt": -2.0, "monster_hit_1": -5.0, "monster_hit_2": -4.5, "monster_hit_3": -4.0, "hunter_swing": -5.1, "hunter_step_1": -10.5, "hunter_step_2": -10.5, "hunter_step_3": -10.5}
const FALLBACK = {"coin_pickup": [0.125, 850.0, 1510.0, 0.035], "shaft_tick": [0.17, 530.0, 185.0, 0.38], "shaft_drop": [0.15, 374.0, 114.0, 0.85], "omen": [0.27, 185.0, 315.0, 0.21], "jump": [0.15, 320.0, 540.0, 0.21], "land": [0.12, 104.0, 46.0, 0.74], "slash": [0.18, 260.0, 104.0, 0.83], "hit": [0.16, 168.0, 79.0, 0.55], "counter": [0.28, 540.0, 158.0, 0.4], "mark": [0.6, 495.0, 740.0, 0.05], "gate": [1.3, 112.0, 206.0, 0.12], "step": [0.062, 125.0, 70.0, 0.65]}

func sample(file: String) -> AudioStream:
	return (load(file) as AudioStream) if ResourceLoader.exists(file) else null

func _ready() -> void :
	for k in COMBAT_PATHS:
		var snd: = sample(COMBAT_PATHS[k])
		if snd != null: bank[k] = snd
	for k in FALLBACK:
		if not bank.has(k): bank[k] = make(FALLBACK[k], k)
	if not bank.has("thrust"): bank.thrust = bank.slash
	if not bank.has("chop"): bank.chop = bank.slash
	bank.foe_slash = bank.chop
	for i in 8:
		var v: = AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	bed = AudioStreamPlayer.new()
	bed.stream = make([8.0, 55.0, 1.0, 0.0], "bed")
	bed.volume_db = -18.0
	add_child(bed)

func set_ambience(value: bool) -> void :
	if not is_instance_valid(bed): return
	if value and running:
		if not bed.playing: bed.play()
	elif bed.playing: bed.stop()

func set_running(value: bool) -> void :
	running = value
	set_ambience(value)
	if not value:
		for v in voices:
			if v.playing: v.stop()

func make(setup: Array, key: String) -> AudioStreamWAV:
	const F: = 22050.0
	var n: = int(F * float(setup[0]))
	var bytes: = PackedByteArray()
	bytes.resize(n * 2)
	var rng: = RandomNumberGenerator.new()
	rng.seed = 911
	var sm: = 0.0
	var pm: = 0.0
	for i in n:
		var t: = float(i) / F
		var q: = float(i) / float(n)
		var noise: = rng.randf_range(-1, 1)
		sm = lerpf(sm, noise, 0.12)
		pm += TAU * lerpf(float(setup[1]), float(setup[2]), q) / F
		var env: = minf(1, t * 85) * pow(1 - q, 2.3)
		var v: = env * (sin(pm) * 0.17 * (1 - float(setup[3])) + (noise * 0.39 + sm * 0.61) * float(setup[3]) * 0.28)
		if key == "mark" or key == "gate":
			v += env * (sin(TAU * float(setup[1]) * 1.5 * t) * 0.1 + sin(TAU * float(setup[1]) * 2.001 * t) * 0.05)
		elif key == "bed":
			var blend: = pow(sin(q * PI), 2.0)
			v = 0.23 * sm * blend + 0.018 * blend * (sin(TAU * 55 * t) + 0.75 * sin(TAU * 82.5 * t)) + 0.006 * blend * sin(t * TAU * 110.25)
			var wings: = sin(t * TAU * 0.58)
			if wings > 0.975 and q > 0.13 and q < 0.97:
				v += 0.018 * sin(t * TAU * 1850 + 7 * sin(t * 68)) * pow((wings - 0.975) * 40, 2)
		bytes.encode_s16(i * 2, int(clampf(v, -1, 1) * 32767.0))
	var snd: = AudioStreamWAV.new()
	snd.format = AudioStreamWAV.FORMAT_16_BITS
	snd.mix_rate = int(F)
	snd.data = bytes
	if key == "bed":
		snd.loop_mode = AudioStreamWAV.LOOP_FORWARD
		snd.loop_end = n - 1
	return snd
func cue(k: String, pitch: float = 1.0, gain: float = 0.0) -> void :
	if not running or not bank.has(k) or voices.is_empty(): return
	var sound: AudioStream = bank[k]
	var index: = cursor
	for n in voices.size():
		var candidate: = (cursor + n) % voices.size()
		if not voices[candidate].playing:
			index = candidate
			break
	var v: = voices[index]
	cursor = (index + 1) % voices.size()
	v.stream = sound
	v.volume_db = float(CUE_DB.get(k, -9.0)) + gain
	v.pitch_scale = pitch
	v.play()
	cue_played.emit(k)

func _exit_tree() -> void :
	if is_instance_valid(bed):
		bed.stop()
		bed.stream = null
	for v in voices:
		v.stop()
		v.stream = null

func skill_cue(key: String) -> void :
	if key == "boots_land": return
	if not bank.has(key):
		var clip: = sample("res://minigames/dark_ruins/audio/skill_lab/" + key + ".wav")
		if clip == null: return
		bank[key] = clip
	cue(key, 1.0, -2.0)
