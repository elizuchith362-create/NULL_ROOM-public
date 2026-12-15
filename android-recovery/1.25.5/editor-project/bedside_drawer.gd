extends AnimatableBody3D




signal slide_finished(is_open: bool)

const TRAVEL: = 0.285
const DURATION: = 0.48
var opened: = false
var moving: = false
var _mesh: MeshInstance3D
var _closed_mesh: Vector3
var _closed_body: Vector3
var _size: Vector3
var _offset: = 0.0
var _elapsed: = 0.0
var _outward: Vector3


func _init() -> void :
	sync_to_physics = false
	top_level = true


func mount(mesh: MeshInstance3D) -> void :
	_mesh = mesh
	_closed_mesh = mesh.global_position
	_outward = mesh.global_basis.z.normalized()

	_size = mesh.get_aabb().size * mesh.global_basis.get_scale()
	_closed_body = mesh.to_global(mesh.get_aabb().get_center())
	global_transform = Transform3D(mesh.global_basis.orthonormalized(), _closed_body)
	var shape: = BoxShape3D.new()
	shape.size = _size
	var collider: = CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	add_child(collider)
	add_to_group("nightstand_interaction")
	set_meta("max_interaction_distance", 2.45)
	set_physics_process(false)


func hit_depth(origin: Vector3, direction: Vector3) -> float:


	var local: = to_local(origin)
	var ray: = global_basis.transposed() * direction
	var face: = _size.z * 0.5
	var depth: = _offset + 0.026
	if local.z < face - depth:
		return INF
	var box: = AABB(Vector3( - _size.x * 0.5, - _size.y * 0.5, face - depth), Vector3(_size.x, _size.y, depth))
	var hit = box.intersects_ray(local, ray)
	return local.distance_to(hit) if hit != null else INF


func toggle() -> bool:
	if moving:
		return false
	opened = not opened
	moving = true
	_elapsed = 0.0
	set_physics_process(true)
	return true


func _physics_process(delta: float) -> void :
	_elapsed = minf(_elapsed + delta, DURATION)
	var weight: = smoothstep(0.0, DURATION, _elapsed)
	_offset = TRAVEL * (weight if opened else (1.0 - weight))
	global_position = _closed_body + _outward * _offset
	_mesh.global_position = _closed_mesh + _outward * _offset
	if _elapsed >= DURATION:
		moving = false
		set_physics_process(false)
		slide_finished.emit(opened)
