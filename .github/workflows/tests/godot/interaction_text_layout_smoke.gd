extends SceneTree


var _world: Node3D


func _initialize() -> void:
	call_deferred("_run_interaction_text_layout_smoke_test")


func _fail(message: String) -> void:
	push_error("Interaction text layout smoke test failed: " + message)
	if is_instance_valid(_world):
		_world.free()
		_world = null
	quit(1)


func _assert_layout(panel: PanelContainer, body: Label, viewport_size: Vector2, mobile: bool) -> bool:
	if not is_equal_approx(panel.anchor_left, 0.5) or not is_equal_approx(panel.anchor_right, 0.5):
		_fail("Interaction text panel is not horizontally anchored to the screen centre")
		return false
	if not is_equal_approx(panel.offset_left, -panel.offset_right):
		_fail("Interaction text panel width is not centred around the horizontal anchor")
		return false
	if not is_equal_approx(panel.offset_top, -panel.offset_bottom):
		_fail("Interaction text panel height is not centred around its vertical anchor")
		return false
	if body == null or body.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		_fail("Interaction text body is not horizontally centred")
		return false

	var centre_y := viewport_size.y * panel.anchor_top
	var centre_ratio := centre_y / viewport_size.y
	if mobile:
		if centre_ratio < 0.55 or centre_ratio > 0.82:
			_fail("Mobile interaction text is not in the lower-middle screen band: %.3f" % centre_ratio)
			return false
		var panel_bottom := centre_y + panel.offset_bottom
		var action_button_top := viewport_size.y - 154.0
		if panel_bottom > action_button_top - 11.0:
			_fail("Mobile interaction text overlaps the bottom-right action button hit area")
			return false
	else:
		if centre_ratio < 0.80 or centre_ratio > 0.88:
			_fail("Desktop interaction text is not positioned in the lower screen area: %.3f" % centre_ratio)
			return false
	return true


func _run_interaction_text_layout_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	_world = packed_scene.instantiate() as Node3D
	if _world == null:
		_fail("Main world root is not a Node3D")
		return
	get_root().add_child(_world)
	await process_frame

	var panel := _world.get_node_or_null("InteractionUI/InteractionSubtitle") as PanelContainer
	var body := _world.get("subtitle_body") as Label
	if panel == null or body == null:
		_fail("Interaction subtitle panel or body label was not created")
		return
	if panel.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_fail("Interaction subtitle panel must not intercept gameplay input")
		return
	var viewport_size := get_root().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		_fail("Main viewport has an invalid size")
		return

	_world.set("mobile_controls_active", true)
	_world.call("_layout_interaction_text")
	await process_frame
	if not _assert_layout(panel, body, viewport_size, true):
		return
	if panel.anchor_top <= 0.5:
		_fail("Mobile interaction text was placed at or above the screen centre")
		return

	_world.set("mobile_controls_active", false)
	_world.call("_layout_interaction_text")
	await process_frame
	if not _assert_layout(panel, body, viewport_size, false):
		return

	print("Interaction text layout smoke test passed: mobile lower-middle safe placement and desktop bottom-centred placement.")
	_world.queue_free()
	await process_frame
	quit(0)
