extends SceneTree


var _test_world: Node3D


func _initialize() -> void:
	call_deferred("_run_mobile_multitouch_smoke_test")


func _touch(index: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	return event


func _drag(index: int, position: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	return event


func _fail(message: String) -> void:
	push_error("Mobile multitouch smoke test failed: " + message)
	if is_instance_valid(_test_world):
		_test_world.free()
		_test_world = null
	quit(1)


func _run_mobile_multitouch_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	var world := packed_scene.instantiate() as Node3D
	if world == null:
		_fail("Main world scene root is not a Node3D")
		return
	_test_world = world
	get_root().add_child(world)
	await process_frame

	world.set("mobile_controls_active", true)
	world.call("_build_mobile_controls")
	await process_frame
	var joystick := world.get_node_or_null("InteractionUI/VirtualJoystickBase") as Control
	var player := world.get_node_or_null("Player") as CharacterBody3D
	var joystick_knob := world.get_node_or_null("InteractionUI/VirtualJoystickBase/VirtualJoystickKnob") as Control
	var interaction_button := world.get_node_or_null("InteractionUI/InteractionButton") as Button
	if joystick == null or player == null or joystick_knob == null or interaction_button == null:
		_fail("Mobile joystick, joystick knob, interaction button, or player node is missing")
		return
	if joystick.size.x <= 0.0 or joystick.size.y <= 0.0 or joystick_knob.size.x <= 0.0 or joystick_knob.size.y <= 0.0:
		_fail("Mobile joystick controls have no visible layout size")
		return
	if interaction_button.visible or not interaction_button.disabled:
		_fail("Contextual interaction button should start hidden and disabled without a target")
		return
	var viewport_size := world.get_viewport().get_visible_rect().size
	var joystick_center := joystick.get_global_rect().get_center()
	var look_zone_start := float(world.call("_get_mobile_look_zone_start_x"))
	if look_zone_start <= joystick.get_global_rect().end.x or look_zone_start >= viewport_size.x:
		_fail("Camera-look zone overlaps the joystick or lies outside the viewport")
		return
	var look_start := Vector2(maxf(look_zone_start + 24.0, viewport_size.x * 0.82), viewport_size.y * 0.44)

	world.call("_input", _touch(3, joystick_center, true))
	world.call("_input", _touch(8, look_start, true))
	var roles: Dictionary = world.get("mobile_touch_roles")
	if roles.get(3, "") != "move" or roles.get(8, "") != "look":
		_fail("Simultaneous movement and look pointers did not receive distinct roles")
		return

	var initial_yaw := player.rotation.y
	var initial_pitch := float(world.get("pitch"))
	world.call("_input", _drag(3, joystick_center + Vector2(245.0, 38.0)))
	if absf(player.rotation.y - initial_yaw) > 0.0001 or absf(float(world.get("pitch")) - initial_pitch) > 0.0001:
		_fail("Movement pointer changed camera rotation")
		return
	# A small finger drift is still a tap and must not rotate the camera.
	world.call("_input", _drag(8, look_start + Vector2(18.0, -12.0)))
	if absf(player.rotation.y - initial_yaw) > 0.0001 or absf(float(world.get("pitch")) - initial_pitch) > 0.0001:
		_fail("Sub-threshold look jitter rotated the camera during a tap")
		return
	# Crossing the 32 px deadzone turns the same pointer into a real look drag.
	world.call("_input", _drag(8, look_start + Vector2(48.0, -36.0)))
	if absf(player.rotation.y - initial_yaw) < 0.04 or absf(float(world.get("pitch")) - initial_pitch) < 0.02:
		_fail("Independent look pointer did not rotate after crossing the tap deadzone")
		return

	world.call("_input", _touch(3, joystick_center, false))
	if int(world.get("joystick_touch_index")) != -1 or int(world.get("look_touch_index")) != 8:
		_fail("Releasing movement cancelled the independent look pointer")
		return
	var movement: Vector2 = world.get("touch_move")
	if movement.length_squared() > 0.0001:
		_fail("Joystick release left movement input active")
		return

	var yaw_after_move_release := player.rotation.y
	var pitch_after_move_release := float(world.get("pitch"))
	world.call("_input", _drag(8, look_start + Vector2(75.0, -8.0)))
	if absf(player.rotation.y - yaw_after_move_release) < 0.02 or absf(float(world.get("pitch")) - pitch_after_move_release) < 0.01:
		_fail("Look pointer stopped responding when movement pointer was released")
		return
	world.call("_input", _touch(8, look_start, false))
	var yaw_after_look_release := player.rotation.y
	var pitch_after_look_release := float(world.get("pitch"))
	world.call("_input", _drag(8, look_start + Vector2(40.0, 0.0)))
	if absf(player.rotation.y - yaw_after_look_release) > 0.0001 or absf(float(world.get("pitch")) - pitch_after_look_release) > 0.0001:
		_fail("Released pointer continued to rotate the camera")
		return

	# Reject a discontinuous pointer jump; the next small delta should recover.
	world.call("_input", _touch(12, look_start, true))
	var yaw_before_jump := player.rotation.y
	var pitch_before_jump := float(world.get("pitch"))
	world.call("_input", _drag(12, look_start + Vector2(240.0, -210.0)))
	if absf(player.rotation.y - yaw_before_jump) > 0.0001 or absf(float(world.get("pitch")) - pitch_before_jump) > 0.0001:
		_fail("Discontinuous touch event caused uncontrolled camera rotation")
		return
	world.call("_input", _drag(12, look_start + Vector2(250.0, -205.0)))
	if absf(player.rotation.y - yaw_before_jump) < 0.02 or absf(float(world.get("pitch")) - pitch_before_jump) < 0.01:
		_fail("Camera look did not recover after rejecting a discontinuous event")
		return

	# A blocked touch cannot become a look pointer simply by crossing the screen.
	var blocked_position := Vector2(joystick.get_global_rect().end.x + 5.0, joystick_center.y)
	world.call("_input", _touch(15, blocked_position, true))
	var before_blocked_drag_yaw := player.rotation.y
	var before_blocked_drag_pitch := float(world.get("pitch"))
	world.call("_input", _drag(15, Vector2(viewport_size.x * 0.9, blocked_position.y)))
	if absf(player.rotation.y - before_blocked_drag_yaw) > 0.0001 or absf(float(world.get("pitch")) - before_blocked_drag_pitch) > 0.0001:
		_fail("Blocked dead-zone pointer changed roles and rotated camera")
		return
	world.call("_input", _touch(15, blocked_position, false))

	# Simulate app focus loss while another look touch is held.
	world.call("_input", _touch(22, look_start, true))
	world.call("_notification", Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var roles_after_focus_loss: Dictionary = world.get("mobile_touch_roles")
	if int(world.get("joystick_touch_index")) != -1 or int(world.get("look_touch_index")) != -1 or not roles_after_focus_loss.is_empty():
		_fail("Window focus loss left stale mobile pointer ownership")
		return
	if (world.get("touch_move") as Vector2).length_squared() > 0.0001:
		_fail("Window focus loss left joystick movement active")
		return

	print("Mobile multitouch smoke test passed: isolated pointers, independent release, jump rejection, dead-zone locking and focus cleanup.")
	world.queue_free()
	await process_frame
	quit(0)
