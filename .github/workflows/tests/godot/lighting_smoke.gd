extends SceneTree

func _initialize() -> void:
	call_deferred("_run_lighting_smoke_test")


func _room_environment_source() -> String:
	var scene_source := FileAccess.get_file_as_string("res://main_world.tscn")
	var marker := "[sub_resource type=\"Environment\" id=\"RoomEnvironment\"]"
	var start := scene_source.find(marker)
	if start < 0:
		return ""
	var end := scene_source.find("\n[sub_resource", start + marker.length())
	if end < 0:
		end = scene_source.length()
	return scene_source.substr(start, end - start)

func _node_source_block(scene_source: String, node_name: String) -> String:
	var marker := '[node name="' + node_name + '"'
	var start := scene_source.find(marker)
	if start < 0:
		return ""
	var end := scene_source.find("\n[node ", start + marker.length())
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

	# The headless dummy renderer does not reliably expose Light3D shadow/energy
	# getters. Read the saved node properties instead of treating dummy values as
	# the live renderer configuration.
	var scene_source := FileAccess.get_file_as_string("res://main_world.tscn")
	var lamp := world.get_node_or_null("BedsideLampLight") as OmniLight3D
	var lamp_source := _node_source_block(scene_source, "BedsideLampLight")
	if lamp == null or lamp_source.is_empty():
		_fail("Warm bedside lamp is missing")
		return
	for required_setting in [
		"light_color = Color(1, 0.72, 0.52, 1)",
		"light_energy = 7.6",
		"omni_range = 7.0",
		"shadow_enabled = true",
		"omni_shadow_mode = 0"
	]:
		if not lamp_source.contains(required_setting):
			_fail("Bedside lamp serialized configuration is missing: " + required_setting)
			return

	var window_fill := world.get_node_or_null("WindowMoonFillLight") as SpotLight3D
	var window_fill_source := _node_source_block(scene_source, "WindowMoonFillLight")
	if window_fill == null or window_fill_source.is_empty():
		_fail("Cool window fill light is missing")
		return
	for required_setting in [
		"light_energy = 0.48",
		"shadow_enabled = false",
		"spot_range = 5.8",
		"spot_angle = 58.0"
	]:
		if not window_fill_source.contains(required_setting):
			_fail("Window fill serialized configuration is missing: " + required_setting)
			return

	var computer_light := world.find_child("ComputerScreenLight", true, false) as OmniLight3D
	if computer_light == null:
		_fail("Dynamic computer screen light is missing under the imported desk")
		return
	var script_source := FileAccess.get_file_as_string("res://main_world.gd")
	if not script_source.contains("computer_screen_light.shadow_enabled = false"):
		_fail("Computer screen light must be configured without shadows")
	if not script_source.contains("const LAMP_ON_ENERGY: float = 7.6"):
		_fail("Bedside lamp on-state must be bright enough to read as the room's primary practical light.")
		return
	if not script_source.contains("const LAMP_GLOW_ON_ENERGY: float = 0.70"):
		_fail("Bedside lamp bulb glow must remain visible without making the whole shade emissive.")
		return
	if not script_source.contains("window_blind_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)"):
		_fail("Curtain animation must continue when gameplay is paused or the legacy game is foregrounded.")
		return
	if script_source.contains("bedside_lamp_light.shadow_enabled"):
		_fail("Runtime script must not add or toggle a dynamic bedside-lamp shadow caster.")
		return
	if script_source.contains("lamp_shade_material"):
		_fail("Lamp switch still animates the retired hidden shade material.")
		return
	if not script_source.contains("lamp_tween.parallel().tween_property(imported_lamp_material, \"emission_energy_multiplier\", target_glow, 0.22)"):
		_fail("Bedside lamp bulb must fade with the lamp switch.")
		return

	print("PASS: Filmic bedroom lighting, warm lamp on/off shadow lifecycle, cool window fill and mobile shadow budget")
	quit(0)

func _fail(message: String) -> void:
	push_error("LIGHTING SMOKE TEST FAILED: " + message)
	quit(1)
