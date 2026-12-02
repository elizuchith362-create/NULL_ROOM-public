extends SceneTree

var _world: Node3D


func _initialize() -> void:
	call_deferred("_run_mobile_render_budget_smoke")


func _fail(message: String) -> void:
	push_error("Mobile render budget smoke failed: " + message)
	if is_instance_valid(_world):
		_world.free()
		_world = null
	quit(1)


func _run_mobile_render_budget_smoke() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load the main bedroom scene")
		return
	var world := packed_scene.instantiate() as Node3D
	if world == null:
		_fail("Main world root is not Node3D")
		return
	_world = world
	# Exercise the same asset budget used by Android and Web exports even on
	# the Linux headless CI runner.
	world.set("force_mobile_asset_budget_for_tests", true)
	get_root().add_child(world)
	await process_frame

	var desk := world.get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var chair := world.get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
	var mirror := world.get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	if desk == null or chair == null or mirror == null:
		_fail("Fallback furniture roots are missing")
		return
	if desk.get_node_or_null("ImportedVintageComputerSet") != null:
		_fail("The 492k-triangle computer GLB bypassed the mobile geometry budget")
		return
	if desk.get_node_or_null("ImportedDeskChairSet") != null:
		_fail("The 402k-triangle desk/chair GLB bypassed the mobile geometry budget")
		return
	if mirror.get_node_or_null("OptimizedMirrorFit") != null:
		_fail("The 192k-triangle mirror GLB bypassed the mobile geometry budget")
		return
	var legacy_monitor := desk.get_node_or_null("ComputerMonitor") as Node3D
	var legacy_mirror_frame := mirror.get_node_or_null("Frame") as MeshInstance3D
	var legacy_mirror_glass := mirror.get_node_or_null("Glass") as MeshInstance3D
	if legacy_monitor == null or not legacy_monitor.visible:
		_fail("Procedural computer fallback is not visible")
		return
	if legacy_mirror_frame == null or not legacy_mirror_frame.visible:
		_fail("Procedural mirror frame fallback is not visible")
		return
	if legacy_mirror_glass == null or not legacy_mirror_glass.visible:
		_fail("Procedural mirror glass fallback is not visible")
		return
	print("Mobile render budget passed: heavy computer (492,630), desk/chair (402,204) and mirror (191,950) triangle imports fall back to lightweight scene geometry.")
	world.queue_free()
	await process_frame
	quit(0)
