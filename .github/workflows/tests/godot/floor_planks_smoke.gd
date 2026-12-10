extends SceneTree

var _world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("Floor plank smoke test failed: " + message)
	if is_instance_valid(_world):
		_world.free()
	quit(1)

func _run() -> void:
	var packed := load("res://main_world.tscn") as PackedScene
	if packed == null:
		_fail("Main bedroom scene could not be loaded")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("Main bedroom root is not Node3D")
		return
	get_root().add_child(_world)
	await process_frame

	var floor_body := _world.get_node_or_null("Room/Floor") as StaticBody3D
	var base_floor := floor_body.get_node_or_null("Mesh") as MeshInstance3D if floor_body != null else null
	var planks := floor_body.get_node_or_null("DetailedWoodPlanks") as MeshInstance3D if floor_body != null else null
	if base_floor == null or planks == null or planks.mesh == null:
		_fail("Detailed plank surface or original floor collision slab is missing")
		return
	if planks.mesh.get_surface_count() != 1:
		_fail("Plank boards must be batched into one mobile-friendly mesh surface")
		return
	var bounds := planks.mesh.get_aabb()
	if bounds.size.x < 11.8 or bounds.size.z < 9.8:
		_fail("Plank surface does not cover the full room floor")
		return
	var material := planks.material_override as StandardMaterial3D
	if material == null or material.albedo_texture == null or not material.normal_enabled or material.normal_texture == null or material.roughness_texture == null:
		_fail("Planks must use the complete colour/normal/roughness PBR wood maps")
		return
	if floor_body.get_node_or_null("Collision") == null:
		_fail("Original floor collision must remain untouched")
		return

	print("Floor plank smoke test passed: staggered boards are batched into one mesh with full PBR maps and original collision preserved.")
	_world.queue_free()
	await process_frame
	quit(0)
