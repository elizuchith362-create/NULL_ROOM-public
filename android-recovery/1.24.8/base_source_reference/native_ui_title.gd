# Both the title and the bedroom pause panel build this row through the
# original title script. Keep their font, existing options and callbacks.
extends "res://title_baseline.gd"

const NativeInterface := preload("res://native_ui_quality.gd")

func _make_quality_settings() -> Control:
	return NativeInterface.extend_row(super._make_quality_settings(), GOLD, _play_title_menu_click)
