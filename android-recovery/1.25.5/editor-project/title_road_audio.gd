extends Node


const WIND: AudioStream = preload("res://assets/audio/title_road/treetops.ogg")
const TOWARD: AudioStream = preload("res://assets/audio/title_road/toward.ogg")
const AWAY: AudioStream = preload("res://assets/audio/title_road/away.ogg")
const REFERENCE_SPEED: = 8.0
const TAKE_SECONDS: = 7.5
const FADE_IN: = 1.05

var _traffic: Node3D
var _wind: = AudioStreamPlayer.new()
var _car: = AudioStreamPlayer3D.new()
var _enabled: = false
var _age: = 0.0
var _direction: = 0
var _last_progress: = 0.0
var _sync_timer: = 0.0

func _ready() -> void :
	_wind.name = "Treetops"
	_wind.stream = WIND
	_wind.bus = &"Master"
	add_child(_wind)
	_car.name = "PassingTires"
	_car.bus = &"Master"


	_car.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_car.panning_strength = 0.58
	_car.max_distance = 0.0
	add_child(_car)
	set_process(false)

func setup(traffic: Node) -> void :
	set_enabled(false)
	_traffic = traffic as Node3D
	set_enabled(is_instance_valid(_traffic) and _traffic.has_method("get_state"))

func set_enabled(enabled: bool) -> void :
	_enabled = enabled
	set_process(enabled)
	if not enabled:
		_stop()
	elif is_inside_tree():
		_process(0.0)

func _exit_tree() -> void :
	_stop()

func _stop() -> void :
	_wind.stop()
	_car.stop()
	_age = 0.0
	_direction = 0

func _process(delta: float) -> void :
	if not _enabled or not is_instance_valid(_traffic) or not _traffic.is_inside_tree():
		set_enabled(false)
		return
	var title: = get_parent() as CanvasItem
	var state: Dictionary = _traffic.call("get_state")
	if title and not title.is_visible_in_tree():
		if _age > 0.0 or _wind.playing or _direction != 0:
			_stop()
		return
	if not _wind.playing:
		_wind.volume_db = -80.0
		_wind.play()
	if _age < FADE_IN:
		_age = minf(_age + delta, FADE_IN)
		_wind.volume_db = linear_to_db(maxf(0.0001, smoothstep(0.0, FADE_IN, _age)))
	if not state.active or not state.passing:
		if _direction != 0:
			_car.stop()
			_direction = 0
		return



	_car.global_position = _traffic.to_global(Vector3(state.x, 0.48, state.z))
	var progress: float = state.progress
	var cursor: = progress * TAKE_SECONDS
	if state.direction != _direction or progress < _last_progress:
		_direction = state.direction
		_car.stream = TOWARD if _direction > 0 else AWAY
		_car.pitch_scale = float(state.speed) / REFERENCE_SPEED
		_car.play(cursor)
		_sync_timer = 0.0
	else:

		_sync_timer += delta
		if _sync_timer >= 0.3:
			_sync_timer = 0.0
			if _car.playing and absf(_car.get_playback_position() - cursor) > 0.24:
				_car.seek(cursor)
	_last_progress = progress

func get_state() -> Dictionary:
	return {"enabled": _enabled, "wind_playing": _wind.playing, 
		"car_playing": _car.playing, "direction": _direction, 
		"wind_db": _wind.volume_db, "car_pitch": _car.pitch_scale, 
		"car_cursor": _car.get_playback_position(), "position": _car.position}
