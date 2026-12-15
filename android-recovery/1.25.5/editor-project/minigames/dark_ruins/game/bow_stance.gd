extends RefCounted


const Mount = preload("res://minigames/dark_ruins/game/crossbow_angle_mounts.gd")
const INK = preload("res://minigames/dark_ruins/game/bow_stance.gdshader")
const HIP: = Vector2(113, 134)
const STEPS: = 37
const COLS: = 10
static var poses: Dictionary = {}
static func active(n: int) -> bool:
	return n >= 0 and n < STEPS * 2 and n % STEPS > 22
static func cell(n: int) -> Vector2:
	return Vector2(n % COLS, n / COLS) * 256.0
static func pose(n: int) -> Dictionary:
	if poses.has(n): return poses[n]
	var degrees: float = (n % STEPS - 18) * 5.0
	var deep: = smoothstep(20.0, 90.0, degrees)
	var source: int = 22 + int(degrees >= 65.0) + (STEPS if n >= STEPS else 0)
	var angle: = deg_to_rad(degrees - (source % STEPS - 18) * 5.0)
	var hip: = HIP + Vector2(-8.0 * deep, 25.0 * deep)
	var info: = {"source": source, "origin": cell(n), "delta": cell(source) - cell(n), 
		"rotation": Vector2(cos(angle), sin(angle)), "hip": hip, 
		"step": smoothstep(20.0, 65.0, degrees), "drape": clampf(angle / deg_to_rad(65.0), 0.0, 1.0), 
		"pins": hip + (Mount.PINS[source] - HIP).rotated(angle), 
		"muzzles": hip + (Mount.MUZZLES[source] - HIP).rotated(angle)}
	poses[n] = info
	return info
static func bind(m: ShaderMaterial, n: int, legs: Texture2D) -> void :
	var p: = pose(n)
	m.set_shader_parameter("legs", legs)
	m.set_shader_parameter("cell_xy", p.origin)
	m.set_shader_parameter("source_shift", p.delta)
	m.set_shader_parameter("rot", p.rotation)
	m.set_shader_parameter("hip", p.hip)
	m.set_shader_parameter("step_out", p.step)
