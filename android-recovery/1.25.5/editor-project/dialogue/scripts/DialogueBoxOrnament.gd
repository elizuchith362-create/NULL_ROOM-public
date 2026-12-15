extends Control


@export var accent_color: Color = Color(0.84, 0.75, 0.61, 0.25)


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_accent_color(color: Color) -> void :
	accent_color = Color(color.r, color.g, color.b, 0.28)
	queue_redraw()


func _draw() -> void :

	pass
