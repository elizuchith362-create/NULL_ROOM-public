extends Control

enum Motif{WORDMARK, THRESHOLD, SOUND}
const PAPER: = Color("#ece8db")
const AMBER: = Color("#ecbf84")
var motif: = Motif.WORDMARK
var face: Font
var audible: = true

func _init(shape: int, font: Font = null) -> void :
	motif = shape
	face = font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void :
	match motif:
		Motif.WORDMARK:
			_draw_wordmark()
		Motif.THRESHOLD:
			_draw_threshold()
		Motif.SOUND:
			_draw_sound()

func _draw_wordmark() -> void :

	var px: = maxi(24, roundi(size.y * 0.61))
	var cap: = float(px) * 0.735
	var ink: = Color("#e7e8e4")
	for row in 2:
		var word: = "NULL" if row == 0 else "ROOM"
		var baseline: = Vector2(0.0, cap + float(row) * 0.497 * size.y)
		var natural: = face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var gap: = (size.x - natural) / 3.0
		for letter in 4:
			var ch: = word[letter]
			var width: = face.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(face, baseline + Vector2(1.0, 2.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.008, 0.012, 0.017, 0.84))
			draw_string(face, baseline, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
			if row == 1 and letter == 1:
				var eye: = baseline + Vector2(width * 0.5, - cap * 0.49)
				var r: = cap * 0.051
				draw_circle(eye - Vector2.UP * r * 0.65, r * 2.0, Color(1.0, 0.69, 0.29, 0.075), true, -1.0, true)
				draw_circle(eye - Vector2.UP * r * 0.65, r * 1.5, Color(1.0, 0.69, 0.29, 0.113), true, -1.0, true)
				draw_circle(eye - Vector2.DOWN * r * 0.62, r, AMBER, true, -1.0, true)
				draw_colored_polygon(PackedVector2Array([eye - Vector2(r * 0.36, 0.0), eye + Vector2(r * 0.36, 0.0), eye + Vector2(r * 0.85, 2.1 * r), eye + Vector2( - r * 0.85, 2.1 * r)]), AMBER)
			baseline.x += width + gap

func _draw_threshold() -> void :
	var a: = size.x * 0.3
	var b: = size.x * 0.72
	var y: = size.y * 0.1
	var h: = size.y * 0.9
	draw_polyline(PackedVector2Array([Vector2(a, h), Vector2(a, y), Vector2(b, y), Vector2(b, h)]), AMBER, 1.05, true)
	var far: = a + (b - a) * 0.58
	draw_colored_polygon(PackedVector2Array([Vector2(a, y), Vector2(far, y + size.y * 0.12), Vector2(far, h - size.y * 0.08), Vector2(a, h)]), Color(0.97, 0.78, 0.53, 0.66))
	draw_line(Vector2(b, y + 1.0), Vector2(b, h), PAPER, 1.35, true)
	draw_colored_polygon(PackedVector2Array([Vector2(far, h - 0.6), Vector2(b, h - 0.6), Vector2(size.x * 1.15, size.y), Vector2(a, size.y)]), Color(0.98, 0.75, 0.43, 0.45))

func _draw_sound() -> void :
	var center: = size * 0.5
	var ink: = PAPER if audible else Color("#a9b4bc")
	var heights: = [0.26, 0.57, 0.96, 0.45, 0.69, 0.26]
	for i in heights.size():
		var middle: = Vector2(2.0 + float(i) * (size.x - 4.0) / 5.0, center.y)
		var offset: = Vector2(0.0, (heights[i] if audible else 0.14) * center.y)
		draw_line(middle - offset, middle + offset, ink, 1.5, true)
	if not audible:
		draw_line(Vector2(2.0, size.y - 1.0), Vector2(size.x - 2.0, 1.0), AMBER, 1.4, true)
