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
	var selected := _world.call("_get_look_target") as Node3D
	if selected != target:
		_fail("Centre ray selected %s instead of %s" % [str(selected.name) if selected != null else "<none>", path])
		return null
	return target


func _tap_target(target: Node3D) -> bool:
	var camera := _world.get_node_or_null("Player/Head/Camera3D") as Camera3D
	if camera == null or target == null:
		return false
	var point := camera.unproject_position(target.global_position)
	var viewport_size := _world.get_viewport().get_visible_rect().size
	if point.x < 0.0 or point.y < 0.0 or point.x > viewport_size.x or point.y > viewport_size.y:
		return false
	_touch_index += 1
	var before := int(_world.get("mobile_world_tap_count"))
	_world.call("_input", _touch(point, true, _touch_index))
	_world.call("_input", _touch(point, false, _touch_index))
	await process_frame
	await physics_frame
	return int(_world.get("mobile_world_tap_count")) == before + 1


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
	if not await _tap_target(blind_target):
		_fail("A projected screen touch did not hit the lowered CurtainInteraction Area")
		return
	var raise_tween := _world.get("window_blind_tween") as Tween
	if raise_tween == null or not bool(_world.get("window_blind_is_raised")):
		_fail("Touching the lowered curtain did not start raising")
		return
	await raise_tween.finished
	if int(_world.get("window_blind_toggle_count")) != toggles_before_raise + 1:
		_fail("Curtain touch did not toggle exactly once")
		return
	if not glass.monitoring or not glass.monitorable or curtain.scale.y >= 0.2:
		_fail("Raised state did not switch interaction ownership from cloth to glass")
		return

	var glass_target := await _aim_at("BedroomFurniture/WindowInteraction")
	if glass_target == null:
		return
	var glass_uses_before := int(_world.get("window_interaction_count"))
	var toggles_before_glass := int(_world.get("window_blind_toggle_count"))
	if not await _tap_target(glass_target):
		_fail("A projected screen touch could not hit the raised glass Area")
		return
	if int(_world.get("window_interaction_count")) != glass_uses_before + 1:
		_fail("Raised glass touch did not invoke its own window action")
		return
	if not bool(_world.get("window_blind_is_raised")) or int(_world.get("window_blind_toggle_count")) != toggles_before_glass:
		_fail("Using the glass unexpectedly toggled the curtain")
		return
	var subtitle := _world.get("subtitle_body") as Label
	if subtitle == null or not subtitle.text.contains("玻璃"):
		_fail("Glass interaction did not display its distinct window response")
		return

	var raised_curtain := await _aim_at("BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction")
	if raised_curtain == null:
		return
	if not await _tap_target(raised_curtain):
		_fail("The rolled-up curtain could not be touched to lower it")
		return
	var lower_tween := _world.get("window_blind_tween") as Tween
	if lower_tween == null or bool(_world.get("window_blind_is_raised")):
		_fail("Touching the rolled-up curtain did not start lowering")
		return
	await lower_tween.finished
	if glass.monitoring or glass.monitorable or not curtain.monitoring:
		_fail("Lowered state did not restore cloth interaction and disable glass interaction")
		return

	print("Window interaction touch smoke passed: projected screen taps raise/lower cloth and interact with glass separately.")
	_world.queue_free()
	await process_frame
	quit(0)
