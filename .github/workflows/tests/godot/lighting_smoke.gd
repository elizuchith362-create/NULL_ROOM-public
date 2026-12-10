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


func _serialized_shadow_light_count(scene_source: String) -> int:
	var shadow_light_count := 0
	var sections := scene_source.split("\n[node ")
	for section_index in range(1, sections.size()):
		var block := "[node " + sections[section_index]
		var end := block.find("\n[")
		if end >= 0:
			block = block.substr(0, end)
		var header_end := block.find("\n")
		var header := block.substr(0, header_end) if header_end >= 0 else block
		if header.contains("Light3D") and block.contains("shadow_enabled = true"):
			shadow_light_count += 1
	return shadow_light_count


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

	# Godot's headless dummy renderer can return placeholder values for visual
	# server properties. Verify the serialized configuration that Web export uses.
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
			_fail("Room Environment is missing expected serialized setting: " + required_setting)
			return

	var scene_source := FileAccess.get_file_as_string("res://main_world.tscn")
	var lamp := world.get_node_or_null("BedsideLampLight") as OmniLight3D
	var lamp_source := _node_source_block(scene_source, "BedsideLampLight")
	if lamp == null or lamp_source.is_empty():
		_fail("Warm bedside lamp or its serialized configuration is missing")
		return
	for required_setting in [
		"light_color = Color(1, 0.72, 0.52, 1)",
		"light_energy = 0.94",
		"shadow_enabled = true",
		"omni_shadow_mode = 0"
	]:
		if not lamp_source.contains(required_setting):
			_fail("Bedside lamp serialized configuration is missing: " + required_setting)
			return

	# The integrated main-line scene uses a root-level SpotLight3D for the
	# cool window fill. Preserve that node/layout while checking its mobile-safe
	# non-shadowing configuration.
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

	# The latest 3D source also restores a second, non-shadowing cool fill beneath
	# the real window after generated moon-prop cleanup. Verify it survives _ready.
	var window_root := world.get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_omni_fill := window_root.get_node_or_null("WindowMoonlightFill") as OmniLight3D if window_root != null else null
	if window_omni_fill == null:
		_fail("Cinematic window omni fill was removed during moon-prop cleanup")
		return
	if (
		window_omni_fill.shadow_enabled
		or not is_equal_approx(window_omni_fill.light_energy, 0.78)
		or not is_equal_approx(window_omni_fill.omni_range, 5.5)
	):
		_fail("Window omni fill must keep its restrained non-shadowing mobile-safe profile")
		return
	if not FileAccess.get_file_as_string("res://main_world.gd").contains("_ensure_cinematic_window_fill_lights()"):
		_fail("Bedroom startup must restore window fill lights after generated prop cleanup")
		return

	var static_shadow_lights := _serialized_shadow_light_count(scene_source)
	if static_shadow_lights != 1:
		_fail("The bedroom must keep exactly one serialized shadow-casting light for mobile performance")
		return

	# The computer screen light is created below the imported computer model;
	# find it recursively and verify the runtime explicitly disables its shadows.
	var computer_light := world.find_child("ComputerScreenLight", true, false) as OmniLight3D
	if computer_light == null:
		_fail("Dynamic computer screen light is missing under the imported desk")
		return
	var script_source := FileAccess.get_file_as_string("res://main_world.gd")
	if not script_source.contains("computer_screen_light.shadow_enabled = false"):
		_fail("Dynamic computer screen light must be configured without shadows")
		return

	print("PASS: mobile-safe Filmic bedroom lighting, warm lamp shadows, cool window fill and single-shadow budget")
	world.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("LIGHTING SMOKE TEST FAILED: " + message)
	quit(1)
