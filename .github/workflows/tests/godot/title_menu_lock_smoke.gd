extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var screen := preload("res://title_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var new_game_attempts := [0]
	screen.disconnect("new_game_requested", Callable(screen, "_launch_main_world"))
	screen.connect("new_game_requested", func(): new_game_attempts[0] += 1)
	screen.call("_on_menu_pressed", 2)
	var buttons: Array = screen.get("menu_buttons")
	if not buttons.all(func(button: Button): return button.disabled):
		push_error("Title lock: title buttons remain active under Settings")
		screen.queue_free()
		quit(1)
		return
	screen.call("_on_menu_pressed", 1)
	if new_game_attempts[0] != 0:
		push_error("Title lock: a different title action ran through Settings")
		quit(1)
		return
	screen.call("_close_settings")
	if buttons[1].disabled:
		push_error("Title lock: title stayed locked after Settings closed")
		quit(1)
		return
	screen.call("_on_menu_pressed", 1)
	screen.call("_on_menu_pressed", 1)
	if new_game_attempts[0] != 1:
		push_error("Title lock: a single transition accepted more than one confirmation")
		quit(1)
		return
	await create_timer(0.32).timeout
	screen.queue_free()
	await process_frame
	print("Native title: modal lock, unlock, and single-start checks passed.")
	quit(0)
