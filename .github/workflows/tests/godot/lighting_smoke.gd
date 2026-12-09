extends SceneTree

func _initialize() -> void:
	call_deferred("_run_lighting_smoke_test")


func _room_environment_source() -> String:
	var scene_source := FileAccess.get_file_as_string("res://main_world.tscn")
	var marker := "[sub_resource type=\\"Environment\\" id=\\"RoomEnvironment\\"]"
	var start := scene_source.find(marker)
	if start < 0:
		return ""
	var end := scene_source.find("\\n[sub_resource", start + marker.length())
	if end < 0:
		end = scene_source.length()
	return scene_source.substr(start, end - start)

func _run_lighting_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	var world := packed_scene.instantiate() as Node3D
	if world == null:
		_fail("Main world scene root is not a Node3D")
		return
	get_root().add_child(world)
	await process_frame

	var environment_node := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if environment_node == null or environment_node.environment == null:
		_fail("Bedroom WorldEnvironment is missing")
		return
	# --headless uses Godot's dummy renderer; visual-server getters can return dummy
	# values there. Validate serialized Environment settings, not rendered-server state.
	var environment_source := _room_environment_source()
	for required_setting in [
		"tonemap_mode = 2",
		"glow_enabled = true",
		"glow_bloom = 0.035",
		"glow_hdr_threshold = 0.90",
		"glow_intensity = 1.10",
		"ambient_light_energy = 0.19",
		"ambient_light_color = Color(0.30, 0.34, 0.43, 1)"
	]:
		if not environment_source.contains(required_setting):
			_fail("Room Environment is missing expected serialized lighting setting: " + required_setting)
			return

	var lamp := world.get_node_or_null("BedsideLampLight") as OmniLight3D
	if lamp == null:
		_fail("Warm bedside lamp is missing")
		return
	if not lamp.shadow_enabled or lamp.light_energy < 4.5:
		_fail("Warm bedside lamp must remain the primary bright shadow-casting light")
		return
	if lamp.omni_shadow_mode != OmniLight3D.SHADOW_DUAL_PARABOLOID:
		_fail("Bedside lamp must use the mobile-friendly dual-paraboloid shadow mode")
		return

	var window_fill := world.get_node_or_null("WindowMoonFillLight") as SpotLight3D
	if window_fill == null:
		_fail("Cool window fill light is missing")
		return
	if window_fill.shadow_enabled or window_fill.light_energy <= 0.0 or window_fill.light_energy > 0.7:
		_fail("Window fill must be low-energy and must not cast shadows")
		return
	if window_fill.spot_range < 4.5 or window_fill.spot_angle < 45.0:
		_fail("Window fill does not cover enough of the room")
		return

	var computer_light := world.get_node_or_null("ComputerScreenLight") as OmniLight3D
	if computer_light == null:
		_fail("Dynamic computer screen light is missing")
		return
	if computer_light.shadow_enabled:
		_fail("Computer screen light must not cast shadows")

	print("PASS: Filmic bedroom lighting, restrained glow, warm lamp shadows, cool window fill and shadow budget")
	quit(0)

func _fail(message: String) -> void:
	push_error("LIGHTING SMOKE TEST FAILED: " + message)
	quit(1)
