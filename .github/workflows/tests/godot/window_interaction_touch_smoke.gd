extends SceneTree

var _world: Node3D
var _touch_index := 31


func _initialize() -> void:
	call_deferred("_run_window_interaction_touch_smoke_test")


func _fail(message: String) -> void:
	push_error("Window interaction touch smoke test failed: " + message)
	if is_instance_valid(_world):
		_world.free()
		_world = null
	quit(1)


func _current_dialogue_text(world: Node) -> String:
	var dialogue_ui: Variant = world.get("dialogue_ui")
	if dialogue_ui == null or not bool(dialogue_ui.call("is_dialogue_open")):
		return ""
	var manager: Variant = dialogue_ui.get("manager")
	if manager == null:
		return ""
	var current_node: Dictionary = manager.call("get_current_node")
	return str(current_node.get("text", ""))


func _dismiss_room_dialogue() -> void:
	var dialogue_ui: Variant = _world.get("dialogue_ui")
	if dialogue_ui != null and bool(dialogue_ui.call("is_dialogue_open")):
		dialogue_ui.call("close_dialogue")
		await process_frame
		await physics_frame


func _touch(position: Vector2, pressed: bool, index: int) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	return event


func _aim_at(path: String) -> Node3D:
	var target := _world.get_node_or_null(path) as Node3D
	if target == null:
		_fail("Missing interaction target: " + path)
		return null
	if not bool(_world.call("_e2e_aim_at_target", path, Vector3.RIGHT)):
		_fail("Could not aim at interaction target: " + path)
		return null
	await physics_frame
	await physics_frame
	var selected := _world.get("cached_look_target") as Node3D
	if selected != target:
		_fail("Physics-synchronized centre reticle selected %s instead of %s" % [str(selected.name) if selected != null else "<none>", path])
		return null
	return target


func _screen_touch_is_inert(target: Node3D) -> bool:
	var camera := _world.get_node_or_null("Player/Head/Camera3D") as Camera3D
	if camera == null or target == null:
		return false
	var point := camera.unproject_position(target.global_position)
	var viewport_size := _world.get_viewport().get_visible_rect().size
	if point.x < 0.0 or point.y < 0.0 or point.x > viewport_size.x or point.y > viewport_size.y:
		return false
	_touch_index += 1
	var attempts_before := int(_world.get("interaction_attempt_count"))
	_world.call("_input", _touch(point, true, _touch_index))
	_world.call("_input", _touch(point, false, _touch_index))
	await physics_frame
	await physics_frame
	return int(_world.get("interaction_attempt_count")) == attempts_before


func _interact_with_reticle_target(target: Node3D) -> bool:
	if target == null or _world.get("cached_look_target") != target:
		return false
	var attempts_before := int(_world.get("interaction_attempt_count"))
	_world.call("_interact")
	# SceneTree.physics_frame is emitted before node _physics_process callbacks.
	await physics_frame
	await physics_frame
	return (
		int(_world.get("interaction_attempt_count")) == attempts_before + 1
		and str(_world.get("interaction_last_target_name")) == str(target.name)
	)


func _run_window_interaction_touch_smoke_test() -> void:
	var packed := load("res://main_world.tscn") as PackedScene
	if packed == null:
		_fail("Unable to load res://main_world.tscn")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("Main world root is not Node3D")
		return
	get_root().add_child(_world)
	await process_frame
	await physics_frame
	await physics_frame
	var header_mesh := _world.get_node_or_null("Room/LeftWallHeader/Mesh") as MeshInstance3D
	var ceiling_mesh := _world.get_node_or_null("Room/Ceiling") as MeshInstance3D
	var header_box := header_mesh.mesh as BoxMesh if header_mesh != null else null
	var ceiling_box := ceiling_mesh.mesh as BoxMesh if ceiling_mesh != null else null
	if header_box == null or ceiling_box == null:
		_fail("Ceiling/header overlap fixture is missing its BoxMesh geometry")
		return
	var header_bottom_y := header_mesh.global_position.y - header_box.size.y * header_mesh.global_transform.basis.y.length() * 0.5
	var ceiling_bottom_y := ceiling_mesh.global_position.y - ceiling_box.size.y * ceiling_mesh.global_transform.basis.y.length() * 0.5
	if absf((ceiling_bottom_y - header_bottom_y) - 0.02) > 0.003:
		_fail("Window header and ceiling undersides are still coplanar or too close; expected a 2 cm clearance")
		return

	_world.set("mobile_controls_active", true)
	_world.call("_build_mobile_controls")
	await process_frame

	var curtain := _world.get_node_or_null("BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction") as Area3D
	var glass := _world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if curtain == null or glass == null:
		_fail("Separate CurtainInteraction and WindowInteraction Areas were not created")
		return
	if not curtain.monitoring or glass.monitoring or glass.monitorable:
		_fail("Initial state must expose cloth interaction and hide glass interaction")
		return

	var blind_target := await _aim_at("BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction")
	if blind_target == null:
		return
	var toggles_before_raise := int(_world.get("window_blind_toggle_count"))
	if not await _screen_touch_is_inert(blind_target):
		_fail("A direct world-space touch unexpectedly triggered the lowered curtain")
		return
	if not await _interact_with_reticle_target(blind_target):
		_fail("The stationary reticle-selected lowered curtain did not respond to the interaction action")
		return
	var raise_tween := _world.get("window_blind_tween") as Tween
	if raise_tween == null or not bool(_world.get("window_blind_is_raised")):
		_fail("Touching the lowered curtain did not start raising")
		return
	await raise_tween.finished
	if int(_world.get("window_blind_toggle_count")) != toggles_before_raise + 1:
		_fail("Curtain touch did not toggle exactly once")
		return
	var raised_curtain_area_shape := curtain.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var raised_curtain_box := raised_curtain_area_shape.shape as BoxShape3D if raised_curtain_area_shape != null else null
	var raised_curtain_world_height := raised_curtain_box.size.y * raised_curtain_area_shape.global_transform.basis.y.length() if raised_curtain_box != null else 0.0
	if (
		not glass.monitoring
		or not glass.monitorable
		or curtain.scale.y < 0.98
		or absf(raised_curtain_world_height - 0.30) > 0.02
	):
		_fail("Raised state must expose glass below a stable 30 cm roller hotspot")
		return

	await _dismiss_room_dialogue()
	var glass_target := await _aim_at("BedroomFurniture/WindowInteraction")
	if glass_target == null:
		return
	var glass_uses_before := int(_world.get("window_interaction_count"))
	var toggles_before_glass := int(_world.get("window_blind_toggle_count"))
	if not await _screen_touch_is_inert(glass_target):
		_fail("A direct world-space touch unexpectedly triggered the raised glass")
		return
	if not await _interact_with_reticle_target(glass_target):
		_fail("The stationary reticle-selected glass did not respond to the interaction action")
		return
	if int(_world.get("window_interaction_count")) != glass_uses_before + 1:
		_fail("Raised glass touch did not invoke its own window action")
		return
	if not bool(_world.get("window_blind_is_raised")) or int(_world.get("window_blind_toggle_count")) != toggles_before_glass:
		_fail("Using the glass unexpectedly toggled the curtain")
		return
	if not _current_dialogue_text(_world).contains("玻璃"):
		_fail("Glass interaction did not display its distinct window dialogue")
		return

	await _dismiss_room_dialogue()
	var raised_curtain := await _aim_at("BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction")
	if raised_curtain == null:
		return
	if not await _screen_touch_is_inert(raised_curtain):
		_fail("A direct world-space touch unexpectedly triggered the raised curtain hotspot")
		return
	if not await _interact_with_reticle_target(raised_curtain):
		_fail("The stationary reticle-selected raised curtain did not respond to the interaction action")
		return
	var lower_tween := _world.get("window_blind_tween") as Tween
	if lower_tween == null or bool(_world.get("window_blind_is_raised")):
		_fail("Touching the rolled-up curtain did not start lowering")
		return
	await lower_tween.finished
	var lowered_curtain_shape := curtain.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var lowered_curtain_box := lowered_curtain_shape.shape as BoxShape3D if lowered_curtain_shape != null else null
	var original_curtain_hitbox_height := float(curtain.get_meta("full_cloth_hitbox_height", 0.0))
	if (
		glass.monitoring
		or glass.monitorable
		or not curtain.monitoring
		or lowered_curtain_box == null
		or absf(lowered_curtain_box.size.y - original_curtain_hitbox_height) > 0.01
	):
		_fail("Lowered state did not restore full cloth interaction and disable glass interaction")
		return

	print("Window interaction smoke passed: direct world taps are inert; reticle + interaction action raises/lowers cloth and inspects glass separately.")
	_world.queue_free()
	await process_frame
	quit(0)
