extends RefCounted
# Use the live trap events, not an audio timer. Rock and arrow launchers
# share the event names in ArrowGallery, but have distinct axes and lanes.
const DIR := "res://minigames/dark_ruins/audio/stone/"
const SOUND := {"shaft_tick": "stone_loose", "shaft_drop": "stone_fall", "land": "stone_impact"}
# Sound.cue already gives custom bank entries -9 dB, using its normal voice pool.
const TRIM := {"stone_loose": -2.0, "stone_fall": -2.4, "stone_impact": -0.5}

static func install(sfx: Node) -> void:
	for key: String in TRIM:
		var path := DIR + key + ".wav"
		var clip: AudioStreamWAV
		if FileAccess.file_exists(path):
			clip = AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		elif ResourceLoader.exists(path):
			clip = load(path) as AudioStreamWAV
		if clip != null:
			sfx.bank[key] = clip
		else:
			push_warning("Missing stone sound: " + key)

static func emit_if_stone(sfx: Node, run, event: Dictionary, dx: float) -> bool:
	if not SOUND.has(event.cue) or run.trap_started.is_empty():
		return false
	# trap_started only carries rock cycles. The trap id stays stable even if
	# another hazard in the same step also emits a shaft event.
	var traps: Array = run.data.get("traps", [])
	for id: int in run.trap_started:
		if id < 0 or id >= traps.size(): continue
		var t: Dictionary = traps[id]
		if t.get("axis", "") != "rock" or t.lane != run.p.lane or t.x != event.x: continue
		var key: String = SOUND[event.cue]
		if sfx.bank.has(key):
			var distance := clampf(dx / 132.0, 0.0, 1.0)
			var gain := float(TRIM[key]) - distance * (7.0 + 15.0 * distance)
			var pitch: float = [1.0, .973, 1.018][posmod(id + int(run.trap_started[id]), 3)]
			sfx.cue(key, pitch, gain)
		return true
	return false
