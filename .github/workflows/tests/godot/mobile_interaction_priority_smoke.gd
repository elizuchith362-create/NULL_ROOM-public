extends SceneTree


var _world: Node3D


func _initialize() -> void:
	call_deferred("_run_mobile_interaction_priority_smoke_test")


func _fail(message: String) -> void:
	push_error("Mobile interaction priority smoke test failed: " + message)
	if is_instance_valid(_world):
		_world.free()
		_world = null
	quit(1)


func _aim_camera_at(camera: Camera3D, origin: Vector3, target: Vector3) -> void:
	camera.global_position = origin
	camera.look_at(target, Vector3.UP)


func _run_mobile_interaction_priority_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	_world = packed_scene.instantiate() as Node3D
	if _world == null:
		_fail("Main world scene root is not a Node3D")
		return
	get_root().add_child(_world)
	await process_frame
	await physics_frame
	await physics_frame

	_world.set("mobile_controls_active", true)
	var player := _world.get_node_or_null("Player") as CharacterBody3D
	var camera := _world.get_node_or_null("Player/Head/Camera3D") as Camera3D
	var desk := _world.get_node_or_null("BedroomFurniture/DeskInteraction") as Area3D
	var computer := _world.get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Area3D
	if player == null or camera == null or desk == null or computer == null:
		_fail("Player, camera, desk target or computer target is missing")
		return

	var desk_collision := desk.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if desk_collision == null or not (desk_collision.shape is BoxShape3D):
		_fail("Desk target does not have its expected BoxShape3D")
		return
	var desk_shape := desk_collision.shape as BoxShape3D

	# Aim at a clear tabletop point away from the monitor. From this approach
	# angle the legacy horizontal-only assist still considers the computer
	# eligible, but the actual centre ray must select the desk surface.
	var tabletop_point := desk.global_transform * Vector3(-desk_shape.size.x * 0.35, 0.0, 0.0)
	var desk_origin := tabletop_point + Vector3(0.0, 1.10, 2.40)
	_aim_camera_at(camera, desk_origin, tabletop_point)
	await physics_frame
	await physics_frame

	var direction := -camera.global_transform.basis.z
	var assisted_target := _world.call("_get_mobile_computer_target", camera.global_position, direction) as Node3D
	if assisted_target != computer:
		_fail("Regression setup did not reproduce the overlapping mobile computer-assist candidate")
		return

	var ray_query := PhysicsRayQueryParameters3D.create(
		camera.global_position,
		camera.global_position + direction * 4.1
	)
	ray_query.collision_mask = 2
	ray_query.collide_with_areas = true
	ray_query.collide_with_bodies = false
	ray_query.exclude = [player.get_rid()]
	var ray_hit := _world.get_world_3d().direct_space_state.intersect_ray(ray_query)
	if ray_hit.is_empty():
		_fail("Test camera did not hit the desk interaction Area3D")
		return
	var centre_ray_target := _world.call("_find_interaction_target", ray_hit.get("collider")) as Node3D
	if centre_ray_target != desk:
		_fail("Test camera centre ray did not resolve to the tabletop target")
		return

	var selected_target := _world.call("_get_look_target") as Node3D
	if selected_target != desk:
		_fail("Mobile computer assistance overrode an exact desk centre-ray hit")
		return

	# Aiming directly at the computer must still make the computer available.
	var computer_origin := computer.global_position + Vector3(0.0, 0.12, 2.40)
	_aim_camera_at(camera, computer_origin, computer.global_position)
	await physics_frame
	await physics_frame
	selected_target = _world.call("_get_look_target") as Node3D
	if selected_target != computer:
		_fail("A direct centre-ray aim at the computer did not select the computer")
		return

	print("Mobile interaction priority smoke test passed: exact desk and computer centre-ray hits take precedence over the mobile assist.")
	_world.queue_free()
	await process_frame
	quit(0)
