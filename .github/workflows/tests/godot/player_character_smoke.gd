extends SceneTree

var world: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	const MODEL_PATH := "res://assets/characters/Meshy_AI_Cloudgazer_Walk.glb"
	if not ResourceLoader.exists(MODEL_PATH):
		print("SKIP Player character smoke: upload the Cloudgazer GLB to assets/characters to enable this test.")
		quit(0)
		return

	var packed := load("res://main_world.tscn") as PackedScene
	if packed == null:
		_fail("Could not load main_world.tscn")
		return
	world = packed.instantiate() as Node3D
	if world == null:
		_fail("MainWorld did not instantiate as Node3D")
		return
	root.add_child(world)
	await process_frame
	await physics_frame
	await physics_frame

	var player := world.get_node_or_null("Player") as CharacterBody3D
	var character := world.get_node_or_null("Player/CloudgazerCharacter") as Node3D
	var capsule := world.get_node_or_null("Player/CollisionShape3D") as CollisionShape3D
	var camera := world.get_node_or_null("Player/Head/Camera3D") as Camera3D
	var animator := world.get("player_character_animation_player") as AnimationPlayer
	if player == null or character == null or capsule == null or camera == null or animator == null:
		_fail("Player, imported Cloudgazer visual, capsule, camera or AnimationPlayer is missing")
		return
	if not (capsule.shape is CapsuleShape3D):
		_fail("Player collider must remain the original CapsuleShape3D")
		return
	var capsule_shape := capsule.shape as CapsuleShape3D
	if not is_equal_approx(capsule_shape.height, 1.7) or not is_equal_approx(capsule_shape.radius, 0.32):
		_fail("Player collider dimensions changed while attaching the character model")
		return

	var meshes := character.find_children("*", "MeshInstance3D", true, false)
	var skeletons := character.find_children("*", "Skeleton3D", true, false)
	if meshes.is_empty() or skeletons.is_empty():
		_fail("Cloudgazer must contain visible mesh geometry and a Skeleton3D")
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton == null or skeleton.get_bone_count() < 18:
		_fail("Cloudgazer skeleton is incomplete (expected at least 18 bones)")
		return
	if not animator.has_animation("Walk"):
		_fail("Cloudgazer imported animation player is missing the Walk clip")
		return
	var walk := animator.get_animation("Walk")
	if walk == null or walk.length < 0.75:
		_fail("Walk animation duration is unexpectedly short")
		return
	if not is_equal_approx(character.scale.x, 0.895) or not is_equal_approx(character.scale.y, 0.895) or not is_equal_approx(character.scale.z, 0.895):
		_fail("Cloudgazer model is not fitted uniformly to the existing player capsule")
		return
	if absf(absf(character.rotation.y) - PI) > 0.01:
		_fail("Cloudgazer model is not facing the same forward direction as the player controller")
		return
	if absf(camera.position.z) > 0.02 or absf(camera.position.y - 0.55) > 0.02:
		_fail("First-person camera must remain at eye level, centered inside the player capsule")
		return
	if (camera.cull_mask & 4) != 0:
		_fail("First-person camera must not render the isolated avatar layer")
		return
	for mesh_node in meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.layers != 4:
			_fail("Cloudgazer body meshes must stay on isolated render layer 3, separate from mirror glass layer 2")
			return
	if absf(player.global_position.z - 2.0) > 0.1:
		_fail("Loading the avatar must not shift the original player spawn point for a third-person camera")
		return

	world.call("_set_player_locomotion_animation", true)
	if not animator.is_playing() or animator.current_animation != "Walk":
		_fail("Walking input did not start the imported Walk animation")
		return
	world.call("_set_player_locomotion_animation", false)
	if animator.is_playing():
		_fail("Stopping movement did not return the character to its neutral pose")
		return

	print("Player character smoke passed: Cloudgazer GLB, 19-bone skeleton, Walk loop, first-person eye camera, isolated avatar render layer, unchanged spawn, fitted capsule and walk/stop transitions.")
	world.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("Player character smoke test failed: " + message)
	if world != null and is_instance_valid(world):
		world.queue_free()
	await process_frame
	quit(1)
