class_name DialogueFontProvider
extends RefCounted



const CJK_UI_FONT_PATH: = "res://assets/fonts/null_room_cjk_ui_subset.ttf"


static func get_base_cjk_font() -> Font:
	if ResourceLoader.exists(CJK_UI_FONT_PATH):
		var embedded: = load(CJK_UI_FONT_PATH) as Font
		if embedded != null:
			return embedded

	var fallback: = SystemFont.new()
	fallback.font_names = PackedStringArray([
		"Noto Sans CJK SC", 
		"Noto Sans SC", 
		"Source Han Sans SC", 
		"Noto Sans CJK JP", 
		"Noto Sans JP", 
		"Droid Sans Fallback", 
		"sans-serif"
	])
	fallback.allow_system_fallback = true
	return fallback


static func make_bold_variation(base_font: Font, embolden: float = 0.35) -> Font:
	if base_font == null:
		return null
	var variation: = FontVariation.new()
	variation.base_font = base_font
	variation.variation_embolden = embolden
	return variation


static func build_dialogue_theme(config: DialogueConfig, is_mobile: bool = false) -> Theme:
	var theme: = Theme.new()
	var base_font: = get_base_cjk_font()
	theme.default_font = base_font
	theme.default_font_size = config.mobile_body_font_size if is_mobile else config.desktop_body_font_size
	return theme
