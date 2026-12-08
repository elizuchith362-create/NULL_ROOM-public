extends SceneTree


func _initialize() -> void:
	call_deferred("_run_cjk_font_smoke_test")


func _run_cjk_font_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load main_world.tscn")
		return
	var world := packed_scene.instantiate() as Node3D
	if world == null:
		_fail("Main world root is not Node3D")
		return
	get_root().add_child(world)
	await process_frame

	var ui_theme := world.get("interface_theme") as Theme
	if ui_theme == null or ui_theme.default_font == null:
		_fail("The game UI did not load its embedded CJK font")
		return
	var font := ui_theme.default_font
	var manifest := "res://assets/fonts/required-glyphs.txt"
	if not FileAccess.file_exists(manifest):
		_fail("Required CJK glyph manifest is missing")
		return
	var checked_glyphs := 0
	for row in FileAccess.get_file_as_string(manifest).split("\n", false):
		var value := row.strip_edges()
		if value.is_empty():
			continue
		var codepoint := int(value)
		if not font.has_char(codepoint):
			_fail("Embedded font is missing required glyph U+%04X" % codepoint)
			return
		checked_glyphs += 1

	var crosshair := world.get_node_or_null("InteractionUI/CenterCrosshair") as Label
	if crosshair == null or crosshair.get_theme_font("font") != font:
		_fail("HUD did not inherit the embedded CJK font")
		return
	world.call("_open_computer_terminal")
	var terminal := world.get_node_or_null("InteractionUI/ComputerTerminal") as Control
	var terminal_font: Font = terminal.get_theme_font("font") if terminal != null else null
	var terminal_has_embedded_fallback := terminal_font == font
	if terminal_font is SystemFont:
		terminal_has_embedded_fallback = (terminal_font as SystemFont).fallbacks.has(font)
	if terminal == null or not terminal_has_embedded_fallback:
		_fail("Computer terminal did not inherit the embedded CJK font or include it as a system-font fallback")
		return

	print("CJK UI font smoke test passed: %d required glyphs and HUD/terminal theme inheritance verified." % checked_glyphs)
	world.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("CJK font smoke test failed: " + message)
	quit(1)
