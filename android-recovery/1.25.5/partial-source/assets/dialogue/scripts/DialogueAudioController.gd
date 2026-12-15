class_name DialogueAudioController
extends Node
## Manages character Text Blip audio playback with throttling, pitch jitter, and independent volume/mute.

signal volume_changed(linear_volume: float)
signal mute_changed(is_muted: bool)

const SILENT_CHARS := " \t\n\r，。！？、；：,.!?;:—…「」『』（）()[]{}\"'`~·"

var _player: AudioStreamPlayer
var _config: DialogueConfig
var _volume_linear: float = 0.75
var _blip_trim_db := 0.0
var _muted: bool = false
var _char_counter: int = 0
var _last_blip_msec: int = -10000
var _rng := RandomNumberGenerator.new()

# character_id -> { "stream": AudioStream, "base_pitch": float, "pitch_jitter": float }
var _profiles: Dictionary = {}
var _default_stream: AudioStream

# Three unpitched original-speed V3 cuts from esperar, "Hmms various 2.wav" (CC0).
# https://freesound.org/people/esperar/sounds/170766/
const POV_COOLDOWN_MS := 118
var _pov_streams: Array[AudioStreamWAV] = []
var _pov_checked := false
var _pov_index := 0


func _load_pov_streams() -> void:
	if _pov_checked:
		return
	_pov_checked = true
	for n in range(1, 4):
		var path := "res://assets/audio/dialogue/pov_v3/voice_%02d.wav" % n
		var sound: AudioStreamWAV
		# The installed APK contains raw WAVs. Also handle normal editor imports.
		if FileAccess.file_exists(path):
			sound = AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		elif ResourceLoader.exists(path):
			sound = load(path) as AudioStreamWAV
		if sound != null:
			_pov_streams.append(sound)
		else:
			push_warning("Missing first-person dialogue clip: " + path)


func _ready() -> void:
	_rng.randomize()
	_ensure_player()


func configure(config: DialogueConfig, blip_trim_db: float = 0.0) -> void:
	_config = config
	_blip_trim_db = clampf(blip_trim_db, 0.0, 3.0)
	_ensure_player()
	if _config != null:
		_volume_linear = clampf(_config.default_blip_volume, 0.0, 1.0)
		_muted = _config.default_blip_muted
		if ResourceLoader.exists(_config.default_blip_path):
			_default_stream = load(_config.default_blip_path) as AudioStream
	_apply_player_volume()


func _ensure_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = get_node_or_null("BlipPlayer") as AudioStreamPlayer
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.name = "BlipPlayer"
		add_child(_player)
	# Use dedicated DialogueBlip bus if project defines it; otherwise stay on Master
	# with independent volume_db scaling so room ambience does not override it.
	if AudioServer.get_bus_index("DialogueBlip") != -1:
		_player.bus = "DialogueBlip"
	else:
		_player.bus = "Master"


func register_character_profile(
	character_id: String,
	stream_path: String,
	base_pitch: float = 1.0,
	pitch_jitter: float = -1.0
) -> void:
	var stream: AudioStream = null
	if not stream_path.is_empty() and ResourceLoader.exists(stream_path):
		stream = load(stream_path) as AudioStream
	var jitter := pitch_jitter
	if jitter < 0.0:
		jitter = _config.default_pitch_jitter if _config != null else 0.06
	_profiles[character_id] = {
		"stream": stream,
		"base_pitch": clampf(base_pitch, 0.5, 2.0),
		"pitch_jitter": clampf(jitter, 0.0, 0.25),
	}


func clear_profiles() -> void:
	_profiles.clear()


func set_volume_linear(value: float) -> void:
	_volume_linear = clampf(value, 0.0, 1.0)
	_apply_player_volume()
	volume_changed.emit(_volume_linear)


func get_volume_linear() -> float:
	return _volume_linear


func set_muted(muted: bool) -> void:
	_muted = muted
	if _muted:
		stop_blips()
	_apply_player_volume()
	mute_changed.emit(_muted)


func is_muted() -> bool:
	return _muted


func _apply_player_volume() -> void:
	_ensure_player()
	if _muted or _volume_linear <= 0.001:
		_player.volume_db = -80.0
	else:
		_player.volume_db = linear_to_db(_volume_linear) + _blip_trim_db


static func is_punctuation_or_whitespace(ch: String) -> bool:
	if ch.is_empty():
		return true
	return SILENT_CHARS.contains(ch)


func reset_sequence() -> void:
	_char_counter = 0


func stop_blips() -> void:
	_char_counter = 0
	if _player != null and is_instance_valid(_player) and _player.playing:
		_player.stop()


func on_character_revealed(ch: String, character_id: String = "", use_pov: bool = false) -> bool:
	if _muted or _volume_linear <= 0.001:
		return false
	if is_punctuation_or_whitespace(ch):
		return false

	if use_pov:
		_load_pov_streams()
	if use_pov and not _pov_streams.is_empty():
		var at := Time.get_ticks_msec()
		if at - _last_blip_msec < POV_COOLDOWN_MS:
			return false
		_ensure_player()
		# This is one player, never a pile of pitched overlapping syllables.
		_player.stream = _pov_streams[_pov_index]
		_pov_index = (_pov_index + 1) % _pov_streams.size()
		_player.pitch_scale = 1.0
		_apply_player_volume()
		_player.play()
		_last_blip_msec = at
		return true

	var interval := _config.blip_char_interval if _config != null else 2
	interval = maxi(1, interval)
	_char_counter += 1
	if (_char_counter - 1) % interval != 0:
		return false

	var now_msec := Time.get_ticks_msec()
	var cooldown_msec := int((_config.min_blip_cooldown_sec if _config != null else 0.055) * 1000.0)
	if now_msec - _last_blip_msec < cooldown_msec:
		return false

	var profile: Dictionary = _profiles.get(character_id, {})
	var stream: AudioStream = profile.get("stream", null) as AudioStream
	if stream == null:
		stream = _default_stream
	if stream == null:
		return false

	_ensure_player()
	var base_pitch := float(profile.get("base_pitch", 1.0))
	var jitter := float(profile.get("pitch_jitter", _config.default_pitch_jitter if _config != null else 0.06))
	_player.stream = stream
	_player.pitch_scale = clampf(base_pitch + _rng.randf_range(-jitter, jitter), 0.5, 2.0)
	_apply_player_volume()
	_player.play()
	_last_blip_msec = now_msec
	return true
