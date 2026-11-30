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
	if not is_equal_approx(panel.anchor_top, 1.0) or not is_equal_approx(panel.anchor_bottom, 1.0):
		_fail("Interaction text panel is not anchored to the bottom edge")
		return false
	if panel.offset_top >= panel.offset_bottom or not is_equal_approx(panel.offset_bottom, -30.0):
		_fail("Interaction text panel does not preserve its bottom safe margin")
		return false
	if body == null or body.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		_fail("Interaction text body is not horizontally centred")
		return false

	# The panel is anchored at the bottom edge; measure its rendered centre,
	# not the anchor itself (which is always 1.0 and says nothing about placement).
	var panel_centre_y := viewport_size.y * panel.anchor_top + (panel.offset_top + panel.offset_bottom) * 0.5
	var centre_ratio := panel_centre_y / viewport_size.y
	var panel_bottom := viewport_size.y * panel.anchor_bottom + panel.offset_bottom
	if mobile:
		# Touch layouts retain a 30 px bottom inset and 112 px panel height.
		# Validate the rendered centre against that actual lower-screen band.
		if centre_ratio < 0.90 or centre_ratio > 0.95:
			_fail("Mobile interaction text is not in the bottom screen band: %.3f" % centre_ratio)
			return false
	else:
		if centre_ratio < 0.84 or centre_ratio > 0.94:
			_fail("Desktop interaction text is not positioned near the bottom edge: %.3f" % centre_ratio)
			return false
	if panel_bottom > viewport_size.y - 8.0:
		_fail("Interaction text panel extends beyond the bottom safe margin")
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

	print("Interaction text layout smoke test passed: mobile and desktop subtitles stay in the bottom screen band with a safe edge margin.")
	_world.queue_free()
	await process_frame
	quit(0)
