extends Node3D



const FRAME_COUNT: = 14
const CELL: = Vector2i(88, 68)
const ORIGIN: = Vector2(43.5, 33.5)
const ATLAS_ROWS: = 5
const BLOOD_STYLE: = 3
const SNAP_STYLE: = 4
const SNAP_AGE: = 6
const POOL_SIZE: = 12
const PIXEL: = 0.035 * 0.5
const UNIT: = 0.035

const SPECS: = [
	[Vector2(0.96, - 0.27), 26.0, 9.0, 2.4], 
	[Vector2(0.58, - 0.81), 19.0, 6.4, 1.7], 
	[Vector2(0.85, 0.51), 18.0, 6.0, 1.6], 
	[Vector2( - 0.67, 0.32), 9.0, 3.8, 1.35], 
	[Vector2(0.14, 0.95), 13.0, 4.4, 1.6], 
]
var atlas: Texture2D
var slots: Array[Sprite3D] = []
var birth: = PackedInt32Array()
var styles: = PackedInt32Array()
var cursor: = 0
var last_tick: = -1


func nib(im: Image, offset: Vector2i, a: Vector2, b: Vector2, width: float, ink: Color) -> void :
	var ab: = b - a
	var length_sq: = maxf(ab.length_squared(), 0.01)
	var margin: = width + 1.0
	for y in range(maxi(0, floori(minf(a.y, b.y) - margin)), mini(CELL.y, ceili(maxf(a.y, b.y) + margin) + 1)):
		for x in range(maxi(0, floori(minf(a.x, b.x) - margin)), mini(CELL.x, ceili(maxf(a.x, b.x) + margin) + 1)):
			var v: = Vector2(x + 0.5, y + 0.5) - a
			var along: = clampf(v.dot(ab) / length_sq, 0.0, 1.0)
			var edge: = width * (0.17 + 0.83 * sin(PI * along))
			var coverage: = clampf(0.65 + edge - (v - ab * along).length(), 0.0, 1.0)
			if coverage <= 0.015: continue
			var p: = offset + Vector2i(x, y)
			im.set_pixelv(p, im.get_pixelv(p).blend(Color(ink, ink.a * coverage)))


const BLOOD_SPECS: = [
	[Vector2(1.0, - 0.22), 23.0, 8.6, 3.6], [Vector2(0.88, - 0.59), 20.5, 6.8, 2.8], 
	[Vector2(0.59, - 0.83), 14.7, 4.4, 2.06], [Vector2(0.92, 0.42), 17.3, 4.8, 2.53], 
	[Vector2( - 0.35, - 0.92), 10.3, 3.5, 1.72], [Vector2(0.51, 0.87), 12.0, 3.2, 1.68], 
	[Vector2(0.9, 0.13), 25.5, 2.9, 1.38], [Vector2(0.12, -1.0), 10.0, 2.7, 1.25], 
]
func draw_blood(im: Image, offset: Vector2i, i: int) -> void :
	var t: = float(i) / float(FRAME_COUNT)
	var speed: = 1.0 - pow(1.0 - t, 2.4)
	var fade: = 1.0 - smoothstep(0.13, 1.0, t)
	for j in BLOOD_SPECS.size():
		var s: Array = BLOOD_SPECS[j]
		var d: Vector2 = s[0]
		var length_px: = float(s[2]) * (0.58 + 0.71 * exp( - t * 5.0))
		var tip: = ORIGIN + d * (length_px * 0.74 + float(s[1]) * speed) + Vector2(0.0, 11.0 * t * t + j * 0.35)
		var tail: = tip - d * length_px
		var w: = float(s[3]) * (1.0 - 0.58 * t)
		nib(im, offset, tail, tip, w, Color(Color("#581427"), fade * 0.91))
		nib(im, offset, tail + d * 0.55, tip - d * 0.25, w * 0.66, Color(Color("#a72940"), fade * 0.97))
		if j < 3 and i < 6:
			nib(im, offset, tail + d * length_px * 0.39, tip - d * 0.38, w * 0.31, Color(Color("#c34853"), fade * 0.82))


func draw_snap(im: Image, offset: Vector2i, i: int) -> void :
	if i >= SNAP_AGE: return
	var t: = float(i) / SNAP_AGE
	var alpha: = pow(1.0 - t, 1.35)
	var axis: = Vector2(0.88, - 0.47)
	var cross_axis: = Vector2(0.4, 0.92)
	var grow: = 1.0 + t * 0.65
	var warm: = Color("#db9a61")
	var pale: = Color("#fff0cb")
	nib(im, offset, ORIGIN - axis * 10.0 * grow, ORIGIN + axis * 14.0 * grow, 2.5 * (1.0 - t), Color(warm, alpha * 0.87))
	nib(im, offset, ORIGIN - axis * 8.0 * grow, ORIGIN + axis * 11.0 * grow, 1.23, Color(pale, alpha))
	nib(im, offset, ORIGIN - cross_axis * 6.0 * grow, ORIGIN + cross_axis * 7.0 * grow, 1.1, Color(warm, alpha * 0.9))
	if i < 3:
		nib(im, offset, ORIGIN - axis * 2.0, ORIGIN + axis * 3.0, 2.35, Color(pale, alpha * 0.96))
	nib(im, offset, ORIGIN + axis * (11.0 + 8.0 * t) + cross_axis * 4.0, ORIGIN + axis * (16.0 + 8.0 * t) + cross_axis * 4.0, 0.83, Color(warm, alpha * 0.84))
	nib(im, offset, ORIGIN - axis * (8.0 + 6.0 * t) - cross_axis * 3.0, ORIGIN - axis * (11.0 + 6.0 * t) - cross_axis * 3.0, 0.78, Color(pale, alpha * 0.73))


func draw_frame(im: Image, offset: Vector2i, style: int, i: int) -> void :
	if style == SNAP_STYLE:
		draw_snap(im, offset, i)
		return
	if style == BLOOD_STYLE:
		draw_blood(im, offset, i)
		return
	var t: = float(i) / float(FRAME_COUNT)
	var ease: = 1.0 - pow(1.0 - t, 1.9)
	var alpha: = pow(1.0 - t, 1.25)
	var lit: = Color("#e2e4cd")
	var shade: = Color("#58666a")
	if style == 1:
		lit = Color("#b9e6f1")
		shade = Color("#4d6d84")
	elif style == 2:
		lit = Color("#ffd376")
		shade = Color("#946335")
	var n: = 5 if style == 2 else (4 if style == 1 else 3)
	for j in n:
		var s: Array = SPECS[j]
		var d: Vector2 = s[0]
		var length_px: = float(s[2]) * (1.0 - 0.66 * t)
		var reach: float = (float(s[1]) + (2.0 if style == 2 else 0.0)) * ease
		var head: = ORIGIN + d * (reach + length_px + 1.0) + Vector2(0.0, 4.0 * t * t)
		var tail: = head - d * length_px
		nib(im, offset, tail + Vector2(0.0, 0.9), head + Vector2(0.0, 0.9), float(s[3]) * 0.64, Color(shade, 0.76 * alpha))
		nib(im, offset, tail, head, float(s[3]) * 0.54, Color(lit, alpha))

	if style == 2 and i <= 9:
		var u: = float(i) / 10.0
		var radius: = 5.0 + 11.0 * (1.0 - pow(1.0 - u, 2.0))
		for sector in 3:
			var start: = float(sector) * TAU / 3.0 + 0.24
			var last: = ORIGIN + Vector2.from_angle(start) * radius
			for seg in range(1, 6):
				var a: = start + (0.95 + 0.52 * (1.0 - u)) * seg / 5.0
				var next: = ORIGIN + Vector2.from_angle(a) * radius
				nib(im, offset, last, next, 1.05 - 0.38 * u, Color(lit, (1.0 - u) * 0.84))
				last = next

func setup() -> void :
	if not slots.is_empty(): return
	var im: = Image.create(CELL.x * FRAME_COUNT, CELL.y * ATLAS_ROWS, false, Image.FORMAT_RGBA8)
	for row in ATLAS_ROWS:
		for i in FRAME_COUNT:
			draw_frame(im, Vector2i(i * CELL.x, row * CELL.y), row, i)
	im.fix_alpha_edges()
	atlas = ImageTexture.create_from_image(im)
	birth.resize(POOL_SIZE);birth.fill(-1)
	styles.resize(POOL_SIZE)
	for i in POOL_SIZE:
		var s: = Sprite3D.new()
		s.name = "Contact_%d" % i
		s.texture = atlas;s.hframes = FRAME_COUNT;s.vframes = ATLAS_ROWS
		s.pixel_size = PIXEL;s.shaded = false;s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.render_priority = 3;s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visible = false;add_child(s);slots.append(s)

func emit_contact(at: Vector2, face: int, kind: String, weight: float = 1.0) -> void :
	var style: int
	match kind:
		"hit": style = 0
		"interrupt": style = 1
		"counter": style = 2
		"blood": style = BLOOD_STYLE
		"snap": style = SNAP_STYLE
		_: return
	if slots.is_empty(): setup()
	var j: = cursor
	cursor = (cursor + 1) % POOL_SIZE
	var s: = slots[j]
	birth[j] = -1
	styles[j] = style
	s.frame = style * FRAME_COUNT;s.flip_h = face < 0
	s.pixel_size = PIXEL * weight
	s.position = Vector3(at.x * UNIT, - at.y * UNIT, 0.073 if style == SNAP_STYLE else (0.061 if style == BLOOD_STYLE else 0.046))
	s.visible = true

func advance(tick: int) -> void :
	if last_tick >= 0 and tick < last_tick: clear()
	last_tick = tick
	for j in slots.size():
		var s: = slots[j]
		if not s.visible: continue
		if birth[j] < 0: birth[j] = tick
		var age: = tick - birth[j]
		if age >= (SNAP_AGE if styles[j] == SNAP_STYLE else FRAME_COUNT):
			s.visible = false
		else:
			s.frame = styles[j] * FRAME_COUNT + age

func clear() -> void :
	for s in slots: s.visible = false
	birth.fill(-1)
	last_tick = -1
	cursor = 0
