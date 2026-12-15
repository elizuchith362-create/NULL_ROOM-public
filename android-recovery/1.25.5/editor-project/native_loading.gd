extends CanvasLayer

const NODE_NAME: = "NullRoomLoading"
const FONT: Font = preload("res://assets/fonts/null_room_cjk_ui_subset.ttf")
const INK: = Color("#0c1016")
const SCREEN: = Color("#f6f5f0")
const FILM: = preload("res://projector_film.gdshader")
const PROJECTOR_ROLL: = preload("res://assets/audio/prologue/film_projector_8mm.wav")

var phase: = "loading"
var prologue_requested: = false
var shade: ColorRect
var error_label: Label
var projector_title: Label
var spinner: Control
var film_surface: ColorRect
var film_material: ShaderMaterial
var animation_time: = 0.0
var projector_audio: AudioStreamPlayer
var resources: Array[Resource] = []


static func begin(window: Window, _heading: String, show_prologue: = false) -> CanvasLayer:
	if window.get_node_or_null(NODE_NAME) != null:
		return null
	var transition = new()
	transition.name = NODE_NAME
	transition.layer = 240
	transition.process_mode = Node.PROCESS_MODE_ALWAYS
	transition.prologue_requested = show_prologue
	window.add_child(transition)
	return transition


func _ready() -> void :
	shade = ColorRect.new()
	shade.name = "TransitionShade"
	shade.color = INK
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP

	film_surface = ColorRect.new()
	film_surface.name = "FilmSurface"
	film_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_material = ShaderMaterial.new()
	film_material.shader = FILM
	film_surface.material = film_material
	shade.add_child(film_surface)
	film_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film_surface.hide()

	spinner = SpinnerControl.new()
	spinner.name = "Spinner"
	spinner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(spinner)
	spinner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

	error_label = _label("", 17, Color("#d6c8b3"), 0.5, -12)
	error_label.hide()

	projector_title = _label("序章", 49, Color("#171611"), 0.5, -30)
	projector_title.name = "PrologueTitle"
	projector_title.hide()


class SpinnerControl extends Control:
	func _draw() -> void :
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 54, Color("#36383b"), 2.0, true)
		for i in range(24):
			var first: = TAU * float(i) / 60.0
			var last: = TAU * float(i + 1) / 60.0
			var alpha: = lerpf(0.08, 1.0, smoothstep(0.0, 1.0, float(i) / 23.0))
			draw_arc(Vector2.ZERO, 14.0, first, last + 0.015, 4, Color(0.92, 0.88, 0.78, alpha), 2.2, true)
		var tip: = Vector2.from_angle(TAU * 24.0 / 60.0) * 14.0
		draw_circle(tip, 1.1, Color("#ebe0c7"), true, -1.0, true)


func _label(value: String, px: int, color: Color, y: float, offset: float) -> Label:
	var item: = Label.new()
	item.text = value
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_override("font", FONT)
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	shade.add_child(item)
	item.anchor_right = 1
	item.anchor_top = y
	item.anchor_bottom = y
	item.offset_top = offset
	return item


func _input(event: InputEvent) -> void :
	if event is InputEventKey or event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void :
	animation_time += delta
	if phase == "loading":
		spinner.rotation = fmod(animation_time * 5.0, TAU)
	elif phase == "prologue":
		film_material.set_shader_parameter("film_time", animation_time)

		var step: = floorf(animation_time * 12.0)
		var jitter_x: = sin(step * 1.87) * 1.3
		var jitter_y: = sin(step * 2.39 + 0.8) * 0.95
		projector_title.offset_left = jitter_x
		projector_title.offset_right = jitter_x
		projector_title.offset_top = -30.0 + jitter_y
		projector_title.offset_bottom = jitter_y


func present(_message: = "") -> void :

	await get_tree().process_frame
	await get_tree().process_frame


func load_scene(path: String) -> PackedScene:
	return ( await load_asset(path, "PackedScene")) as PackedScene


func load_asset(path: String, hint: = "") -> Resource:
	var request: = ResourceLoader.load_threaded_request(path, hint)
	if request != OK:
		return null
	var status: = ResourceLoader.load_threaded_get_status(path)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(path)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	return ResourceLoader.load_threaded_get(path)


func stage(message: String, source_paths: Array) -> void :
	await present(message)
	for path: String in source_paths:
		if ResourceLoader.exists(path) and not ResourceLoader.has_cached(path):
			var resource: = await load_asset(path)
			if resource != null: resources.append(resource)


func _start_projector_audio() -> void :
	if is_instance_valid(projector_audio):
		return
	projector_audio = AudioStreamPlayer.new()
	projector_audio.name = "FilmProjectorAudio"
	projector_audio.stream = PROJECTOR_ROLL
	projector_audio.bus = "Master"
	projector_audio.volume_db = -1.5
	add_child(projector_audio)
	projector_audio.play()


func finish() -> void :
	resources.clear()
	if prologue_requested:
		phase = "prologue"
		spinner.hide()
		shade.color = SCREEN
		film_surface.show()
		_start_projector_audio()
		film_material.set_shader_parameter("lamp", 0.0)
		var light_up: = create_tween()
		light_up.tween_property(film_material, "shader_parameter/lamp", 1.0, 0.28).set_trans(Tween.TRANS_SINE)
		await light_up.finished
		await get_tree().create_timer(0.27, true).timeout
		projector_title.modulate.a = 0.0
		projector_title.show()
		var reveal: = create_tween()
		reveal.tween_property(projector_title, "modulate:a", 1.0, 0.3)
		await reveal.finished
		await get_tree().create_timer(1.48, true).timeout
		var fade: = create_tween()
		fade.tween_property(projector_title, "modulate:a", 0.0, 0.18)
		fade.tween_property(shade, "modulate:a", 0.0, 0.37).set_trans(Tween.TRANS_SINE)
		if is_instance_valid(projector_audio):
			fade.parallel().tween_property(projector_audio, "volume_db", -52.0, 0.37).set_trans(Tween.TRANS_SINE)
		await fade.finished
		if is_instance_valid(projector_audio):
			projector_audio.stop()
	else:
		await present()
		var fade: = create_tween()
		fade.tween_property(shade, "modulate:a", 0.0, 0.16)
		await fade.finished
	queue_free()


func fail(message: String) -> void :
	if is_instance_valid(projector_audio):
		projector_audio.stop()
	phase = "error"
	spinner.hide()
	error_label.text = message
	error_label.show()
	await get_tree().create_timer(1.35, true).timeout
	queue_free()
