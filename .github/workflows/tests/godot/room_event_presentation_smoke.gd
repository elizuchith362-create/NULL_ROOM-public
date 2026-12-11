extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String, failures: PackedStringArray) -> void:
	if not condition:
		failures.append(message)


func _run() -> void:
	var world := (load("res://main_world.tscn") as PackedScene).instantiate()
	world.set("force_mobile_asset_budget_for_tests", true)
	root.add_child(world)
	await process_frame
	world.set_process(false)
	world.set_physics_process(false)
	var ui := world.get("dialogue_ui") as DialogueUI
	var body := ui.get_node("DialogueRoot/DialogueBox/ContentMargin/BodyRow/DialogueBody") as RichTextLabel
	var footer := ui.get_node("DialogueRoot/DialogueBox/ContentMargin/BodyRow/FooterRow") as HBoxContainer
	var cue := footer.get_node_or_null("RoomEventContext") as Label
	var failures := PackedStringArray()
	_check(cue != null and world.find_child("DialogueCard", true, false) == null, "Room still has a parallel legacy subtitle card or no contextual footer.", failures)

	# Simulate actual mobile modal handover across two consecutive event pages.
	if world.get("joystick_base") == null:
		world.set("mobile_controls_active", true)
		world.call("_build_mobile_controls")
	ui.config.instant_animations = true
	var joystick := world.get("joystick_base") as Control
	var action := world.get("interaction_button") as Button
	joystick.visible = true
	action.visible = true
	action.disabled = false
	world.call("_show_interaction_text", "墙上时钟", "第一句", 30.0)
	var plain := "第二句 [url=https://example.com]逐字显示[/url]"
	world.call("_show_interaction_text", "墙上时钟", plain, 30.0)
	_check(ui.is_dialogue_open() and not joystick.visible and not action.visible, "The shared UI failed to isolate mobile controls across event pages.", failures)
	_check(not body.bbcode_enabled and body.get_parsed_text() == plain, "Room event copy is not presented as safe literal text.", failures)
	_check(cue != null and cue.text.contains("TIME"), "The clock page is missing its context cue.", failures)
	ui.close_dialogue()
	_check(joystick.visible and action.visible and not action.disabled, "Replacing an open page lost the previous mobile control states.", failures)

	var choice_ids := ["question", "deny", "avoid"]
	for choice_index in range(choice_ids.size()):
		world.set("mirror_dialogue_choice", "")
		world.call("_show_mirror_choice_dialogue")
		ui.skip_typewriter()
		await process_frame
		_check(ui.get_choice_buttons().size() == 3, "A mirror branch disappeared from the new choice UI.", failures)
		_check(cue != null and cue.text.contains("REFLECTION"), "The mirror event is missing its context cue.", failures)
		ui.select_choice(choice_index)
		ui.skip_typewriter()
		_check(world.get("mirror_dialogue_choice") == choice_ids[choice_index] and body.text.length() > 10, "The selected mirror branch did not render its response.", failures)
		ui.close_dialogue()

	for heading in ["房门", "衣柜", "窗帘", "窗户", "书柜", "书桌", "床", "床头柜", "床头灯"]:
		world.call("_show_interaction_text", heading, "调查内容", 30.0)
		_check(ui.is_dialogue_open() and body.text == "调查内容" and cue != null and not cue.text.is_empty(), "Room event did not bind to the shared UI: " + heading, failures)
		ui.close_dialogue()

	if cue != null:
		world.call("_show_interaction_text", "衣柜", "调查内容", 30.0)
		var view_size := Vector2(360.0, 640.0)
		ui.call("_apply_responsive_layout", view_size)
		await process_frame
		var panel := ui.get_node("DialogueRoot/DialogueBox") as Control
		_check(panel.position.x >= 0 and panel.position.x + panel.size.x <= view_size.x, "A contextual event clips horizontally at 360px.", failures)
		_check(panel.position.y >= 0 and panel.position.y + panel.size.y <= view_size.y, "The context footer falls below the bottom of a narrow display.", failures)
		var speaker := ui.get_node("DialogueRoot/SpeakerBadge/BadgeRow/SpeakerLabel") as Label
		_check(speaker.size.x >= 28.0, "The event speaker badge collapsed to an unlabeled strip.", failures)
		_check(body.size.y >= 55.0, "The event artwork leaves insufficient room for two lines of text.", failures)

	if not failures.is_empty():
		push_error("Room event UI: " + "\n".join(failures))
		quit(1)
		return
	print("Room event UI: shared feathered event panel, literal text, timed handover, three mirror branches and narrow layout verified.")
	world.queue_free()
	await process_frame
	quit(0)
