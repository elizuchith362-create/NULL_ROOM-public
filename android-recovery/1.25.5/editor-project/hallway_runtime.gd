extends RefCounted
## A continuous extension of the existing bedroom, not a scene transition.
## Door state belongs to the currently selected campaign. World position,
## prologue and story progression keep their original ownership.
const Store := preload("res://native_persistence.gd")
const HALL := "res://hallway.tscn"
const BATH := "res://hall_bathroom.tscn"
const KITCHEN := "res://hall_kitchen.tscn"
const LEAF := "res://hall_leaf.tscn"
const FRAME := "res://hall_frame.tscn"
const SAVE_KEY := "hallway_latches_v1"
const HALL_BIT := 1 << 12
const KITCHEN_BIT := 1 << 13
const BATH_BIT := 1 << 14

# Each authored hinge has local +X from pivot to latch. Its zero rotation
# closes the opening; swing AWAY from the player, including on re-entry.
class SwingDoor:
	const SWING_SECONDS := 0.61
	var id: String
	var title: String
	var hinge: Node3D
	var button: Area3D
	var shut_inverse: Transform3D
	var center: Vector2
	var extent: Vector2
	var phase := 0.0
	var settled := 0
	var goal := 0
	var travel := 0.0
	var waiting := 0.0

	func _init(key: String, label: String, pivot: Node3D, area: Area3D = null) -> void:
		id = key
		title = label
		hinge = pivot
		shut_inverse = hinge.global_transform.affine_inverse()
		var solid := hinge.get_node("DoorBody/CollisionShape3D") as CollisionShape3D
		var size := (solid.shape as BoxShape3D).size
		var local := hinge.to_local(solid.global_position)
		center = Vector2(local.x, local.z)
		extent = Vector2(size.x, size.z) * 0.5
		button = area
		if button == null:
			button = Area3D.new()
			button.name = "DoorInteraction"
			hinge.add_child(button)
		else:
			button.reparent(hinge, false)
		button.transform = Transform3D(Basis.IDENTITY, local)
		button.collision_layer = 2
		button.collision_mask = 0
		button.set_meta("door_id", id)
		button.set_meta("interaction_padding", Vector3(0.0, 0.0, 0.018))
		var sensor := button.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if sensor == null:
			sensor = CollisionShape3D.new()
			sensor.name = "CollisionShape3D"
			button.add_child(sensor)
		sensor.transform = Transform3D.IDENTITY
		var box := BoxShape3D.new()
		box.size = size + Vector3(0.0, 0.0, 0.036)
		sensor.shape = box
		sensor.disabled = false

	func restore(value: Variant) -> void:
		if not value is int or value < -1 or value > 1:
			return
		settled = value
		goal = value
		_apply(float(settled))

	func moving() -> bool:
		return phase != float(goal)

	func aperture_visible() -> bool:
		return phase != 0.0 or goal != 0

	func toggle(player: Vector3) -> bool:
		if moving():
			return false
		goal = 0 if settled != 0 else (1 if (shut_inverse * player).z >= 0.0 else -1)
		waiting = 0.0
		return true

	func _apply(value: float) -> void:
		phase = value
		travel = smoothstep(0.0, 1.0, absf(phase)) * signf(phase) * PI * 0.5
		hinge.rotation.y = travel
		hinge.force_update_transform()

	func _gap_sq(p: Vector2, angle: float) -> float:
		var offset := ((p.rotated(angle) - center).abs() - extent).max(Vector2.ZERO)
		return offset.length_squared()

	func advance(delta: float, player: Vector3, radius: float) -> bool:
		if not moving():
			return false
		# Test the swept solid, not the padded Area3D. Do not let a moving
		# StaticBody teleport through a capsule crossing the doorway. If it
		# is blocked, ease back rather than snapping or pushing the player.
		var next := move_toward(phase, float(goal), delta / SWING_SECONDS)
		var angle := smoothstep(0.0, 1.0, absf(next)) * signf(next) * PI * 0.5
		var pos := shut_inverse * player
		var point := Vector2(pos.x, pos.z)
		var previous := _gap_sq(point, travel)
		var steps := maxi(1, ceili(absf(angle - travel) / 0.025))
		for n in range(1, steps + 1):
			var distance := _gap_sq(point, lerpf(travel, angle, float(n) / float(steps)))
			if distance < radius * radius and distance < previous - 0.000001:
				waiting += delta
				if waiting >= 0.12:
					goal = settled
				return false
			previous = distance
		waiting = 0.0
		_apply(next)
		if moving() or settled == goal:
			return false
		settled = goal
		return true

var root: Node3D
var bathroom: Node3D
var kitchen: Node3D
var bedroom: SwingDoor
var bath: SwingDoor
var cook: SwingDoor
var bedroom_open: bool:
	get: return bedroom != null and bedroom.settled != 0
var bath_open: bool:
	get: return bath != null and bath.settled != 0
var kitchen_open: bool:
	get: return cook != null and cook.settled != 0
var sealed_from_room := false
var _doors: Dictionary = {}
var _threshold: Vector3
var _room_right: float
var _radius: float
var _moving := false
var _audio: Array[AudioStreamPlayer] = []
var _volumes := PackedFloat32Array()
var _attenuation := 0.0

static func _box(shape: CollisionShape3D) -> AABB:
	var size := (shape.shape as BoxShape3D).size
	return shape.global_transform * AABB(-size * 0.5, size)

func prepare_entry(world: Node3D) -> void:
	# Previously the static door was split by triangle centroids: sawtooth
	# holes appeared when opened. Reuse the clean, physically separated
	# frame/leaf meshes from the same original door as the two hall doors.
	var leaf_mesh := load(LEAF) as PackedScene
	var frame_mesh := load(FRAME) as PackedScene
	if leaf_mesh == null or frame_mesh == null:
		push_error("Rear door art unavailable; retaining the closed door.")
		return
	var left := _box(world.get_node("Room/BackWallLeft/Collision"))
	var right := _box(world.get_node("Room/BackWallRight/Collision"))
	var head := _box(world.get_node("Room/DoorHeader/Collision"))
	var floor_y := _box(world.get_node("Room/Floor/Collision")).end.y
	var width := right.position.x - left.end.x
	var height := head.position.y - floor_y
	_threshold = Vector3((left.end.x + right.position.x) * 0.5, floor_y, left.position.z)
	_room_right = right.end.x - _threshold.x
	# RearDoor inherited a non-uniform furniture scale. Keep its hierarchy
	# but pivot in metres, without shearing the leaf or its collision shape.
	var entry := world.get_node("BedroomFurniture/RearDoor") as Node3D
	entry.top_level = true
	entry.global_transform = Transform3D(Basis.IDENTITY, _threshold)
	for path in ["Frame", "Hinge/Panel", "Hinge/Handle"]:
		var legacy := entry.get_node_or_null(path) as Node3D
		if legacy:
			legacy.visible = false
	var fit := Vector3(width, height / 2.0, 1.0)
	var frame := frame_mesh.instantiate() as MeshInstance3D
	frame.name = "ImportedRearDoorFrame"
	frame.layers = 1
	frame.position = Vector3(0.0, 0.0, left.size.z)
	frame.scale = fit
	entry.add_child(frame)
	var pivot := entry.get_node("Hinge") as Node3D
	pivot.transform = Transform3D(Basis.IDENTITY, Vector3(-width * 0.5, 0.0, 0.027))
	var leaf := leaf_mesh.instantiate() as MeshInstance3D
	leaf.name = "ImportedRearDoorLeaf"
	leaf.layers = 1 | HALL_BIT
	leaf.position = Vector3(width * 0.5, 0.0, 0.0)
	leaf.scale = fit
	pivot.add_child(leaf)
	var body := pivot.get_node("DoorBody") as StaticBody3D
	body.transform = Transform3D(Basis.IDENTITY, Vector3(width * 0.5, height * 0.5, 0.0))
	var solid := body.get_node("CollisionShape3D") as CollisionShape3D
	solid.transform = Transform3D.IDENTITY
	var box := BoxShape3D.new()
	box.size = Vector3(width * 0.994, height * 0.99, 0.05)
	solid.shape = box
	bedroom = SwingDoor.new("bedroom", "房门", pivot, entry.get_node("DoorInteraction"))

func install(world: Node3D, player: CharacterBody3D, new_game: bool) -> void:
	var hall_scene := load(HALL) as PackedScene
	var bath_scene := load(BATH) as PackedScene
	var kitchen_scene := load(KITCHEN) as PackedScene
	if not bedroom or not hall_scene or not bath_scene or not kitchen_scene:
		push_error("Hallway resources unavailable; keeping the bedroom sealed.")
		return
	root = hall_scene.instantiate() as Node3D
	root.name = "Hallway"
	root.position = world.to_local(_threshold)
	world.add_child(root)
	var wash := root.get_node("BathThreshold") as Marker3D
	var pantry := root.get_node("KitchenThreshold") as Marker3D
	# The room lamp must also light the inner casing and back of its door.
	wash.get_node("InteriorCasing").layers = BATH_BIT
	wash.get_node("Hinge/Leaf").layers = BATH_BIT | HALL_BIT
	pantry.get_node("InteriorCasing").layers = KITCHEN_BIT
	pantry.get_node("Hinge/Leaf").layers = KITCHEN_BIT | HALL_BIT
	bathroom = bath_scene.instantiate() as Node3D
	kitchen = kitchen_scene.instantiate() as Node3D
	wash.add_child(bathroom)
	pantry.add_child(kitchen)
	bath = SwingDoor.new("bathroom", "洗手间门", wash.get_node("Hinge"))
	cook = SwingDoor.new("kitchen", "厨房门", pantry.get_node("Hinge"))
	_doors = {"bedroom": bedroom, "bathroom": bath, "kitchen": cook}
	var capsule := player.get_node("CollisionShape3D") as CollisionShape3D
	_radius = (capsule.shape as CapsuleShape3D).radius + player.safe_margin
	if not new_game and not OS.has_feature("web"):
		var saved: Variant = Store.read_room_state().get_value(Store.ROOM_PROGRESS, SAVE_KEY, {})
		if saved is Dictionary:
			for id: String in _doors:
				_doors[id].restore(saved.get(id, 0))
	_sync_visibility(player.global_position)

func attach_audio(channels: Dictionary) -> void:
	for key in ["computer_idle", "clock"]:
		if channels.has(key):
			_audio.append(channels[key])
			_volumes.append(channels[key].volume_db)

func _door_for(target: Node) -> SwingDoor:
	return _doors.get(target.get_meta("door_id", ""))

func hint(target: Node) -> String:
	var d := _door_for(target)
	return ("关上" if d.settled != 0 else "打开") + d.title if d else "房门"

func is_open(target: Node) -> bool:
	var d := _door_for(target)
	return d != null and d.settled != 0

func in_motion(target: Node) -> bool:
	var d := _door_for(target)
	return d == null or d.moving()

func toggle(target: Node, player: Vector3) -> bool:
	var d := _door_for(target)
	if d == null or not d.toggle(player):
		return false
	_moving = true
	_sync_visibility(player)
	return true

func _sync_visibility(player: Vector3) -> void:
	# Only cull visuals. All solids, reticle targets and the door itself
	# remain in the same physics world on either side of a closed leaf.
	var at := player - _threshold
	var inside_room := at.z > 0.027 and at.x < _room_right
	var inside_bath := (bath.shut_inverse * player).z < 0.0
	var inside_kitchen := (cook.shut_inverse * player).z < 0.0 and at.x > _room_right
	root.visible = not inside_room or bedroom.aperture_visible()
	bathroom.visible = inside_bath or bath.aperture_visible()
	kitchen.visible = inside_kitchen or cook.aperture_visible()
	sealed_from_room = (not inside_room and not bedroom.aperture_visible()) or (inside_bath and not bath.aperture_visible()) or (inside_kitchen and not cook.aperture_visible())

func _mix_ambience(delta: float, player: Vector3) -> void:
	# Existing non-spatial clock and computer tracks stay at their exact
	# bedroom gain on return. Only distant, occluded sources fall away.
	var at := player - _threshold
	var target := 0.0
	if at.z < 0.027 or at.x > _room_right:
		target = minf(31.0, Vector2(at.x, at.z).length() * 3.6 + (11.0 if sealed_from_room else 0.0))
	if _attenuation == target:
		return
	_attenuation = move_toward(_attenuation, target, 38.0 * delta)
	for i in _audio.size():
		_audio[i].volume_db = _volumes[i] - _attenuation

func advance(delta: float, player: Vector3) -> void:
	if root == null:
		return
	if _moving:
		_moving = false
		var changed := false
		for door: SwingDoor in _doors.values():
			if door.moving() and door.advance(delta, player, _radius):
				changed = true
			_moving = _moving or door.moving()
		if changed and not OS.has_feature("web"):
			var state := {"bedroom": bedroom.settled, "bathroom": bath.settled, "kitchen": cook.settled}
			if not Store.set_room_state(Store.ROOM_PROGRESS, SAVE_KEY, state, ".hall.tmp"):
				push_warning("Could not persist door state; previous room save retained.")
	_sync_visibility(player)
	_mix_ambience(delta, player)
