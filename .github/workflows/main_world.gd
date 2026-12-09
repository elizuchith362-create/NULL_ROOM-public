extends Node3D

signal computer_requested

@export var interaction_distance: float = 3.8
@export var door_open_angle: float = -92.0
@export var walk_speed: float = 3.2
@export var mouse_sensitivity: float = 0.0025
@export var touch_sensitivity: float = 0.004

@onready var player: CharacterBody3D = $Player
@onready var view_camera: Camera3D = $Player/Head/Camera3D
@onready var head: Node3D = $Player/Head
@onready var door_hinge: Node3D = $BedroomFurniture/RearDoor/Hinge
@onready var bedside_lamp_light: OmniLight3D = $BedsideLampLight
@onready var lamp_shade_material: StandardMaterial3D = $BedroomFurniture/LampShade.material_override as StandardMaterial3D

const LAMP_ON_ENERGY: float = 5.2
const LAMP_GLOW_ON_ENERGY: float = 0.32
const BOOK_STACK_MODEL_PATH: String = "res://assets/furniture/antique_book_stack_mobile_optimized.glb"
const BOOK_STACK_MODEL_SCALE := Vector3(0.85, 0.75, 0.32)
const BOOK_STACK_MAX_TRIANGLES: int = 110000
const BOOKSHELF_MODEL_PATH: String = "res://assets/furniture/bookshelf_optimized_mobile.glb"
const BOOKSHELF_MAX_TRIANGLES: int = 170000
const BOOKSHELF_TARGET_SIZE := Vector3(1.85, 1.22, 0.48)
const BED_MODEL_PATH: String = "res://assets/bed/20261203170524_b269ac59.glb"
# The imported GLB is centered on X/Z with its base at Y=0.
# Scaled beneath BedroomFurniture/Bed, this fits the existing bed footprint.
const BED_MODEL_SCALE := Vector3(3.425, 2.0, 3.5)
# WARDROBE HANDOFF: see WARDROBE_AI_HANDOFF.md; replace only the model adapter when the new GLB arrives.
# Expected structure and hinge contract are documented there. The previous GLB is removed.
const WARDROBE_MODEL_PATH: String = "res://assets/furniture/Operable_Double_Door_Wardrobe.glb"
# The uploaded carcass is 1.011084 m tall. Combined with the wardrobe's 0.96 Y scale,
# this produces a 1.96 m carcass in the room; the paired doors are fitted to 1.70 m.
const WARDROBE_MODEL_SCALE := Vector3(1.90, 2.0193, 1.70)
# Door leaves occupy 1.70 m of the measured 1.96 m carcass, leaving 60 mm below and 200 mm above.
const WARDROBE_DOOR_HEIGHT_RATIO: float = 1.70 / 1.96
const NIGHTSTAND_MODEL_PATH: String = "res://assets/furniture/bedside_cabinet.glb"
# Source model is about 100 x 96 x 93 units. Under BedroomFurniture's 0.8 scale,
# this gives a compact bedside cabinet of roughly 0.60 x 0.58 x 0.53 metres.
const NIGHTSTAND_MODEL_SCALE := Vector3(0.0075, 0.0060, 0.0071)
const BEDSIDE_LAMP_MODEL_PATH: String = "res://assets/furniture/bedside_lamp.glb"
# 63.45 x 100 x 62.87 source units become about 30.4 x 48 x 30.2 cm in the room.
const BEDSIDE_LAMP_MODEL_SCALE := Vector3(0.006, 0.006, 0.006)
const DESK_CHAIR_SET_MODEL_PATH: String = "res://assets/furniture/desk_chair_set.glb"
# A genuinely simplified mobile export is kept separate from the desktop source.
# The optimized mobile asset is required for mobile/Web; missing imports are reported.
const DESK_CHAIR_SET_MOBILE_MODEL_PATH: String = "res://assets/furniture/desk_chair_set_mobile_optimized.glb"
# Parent Desk scale 0.85 and BedroomFurniture X/Z scale 0.8 are included in these dimensions.
const DESK_CHAIR_SET_SCALE := Vector3(2.60, 1.45, 2.68)
# The combined GLB is stretched to fit the larger desktop. The animated chair
# gets its own isotropic world scale after it is split away from that desktop.
const COMPUTER_CHAIR_VISUAL_TARGET_WORLD_SCALE: float = 1.55
const DESK_CHAIR_SET_TOP_ALIGNMENT_Z := 0.573
# The room floor is a 0.30 m box centred at Y=0; its walkable top is Y=0.15.
const BEDROOM_FLOOR_TOP_Y: float = 0.15
const DESK_CHAIR_REGION_MAX_SOURCE_X: float = -0.08
const DESK_CHAIR_COMPONENT_X_TOLERANCE: float = 0.025
const DESK_CHAIR_POSITION_WELD_SCALE: float = 100000.0
const DESK_REGION_HORIZONTAL_SCALE: float = 1.18
const COMPUTER_SET_MODEL_PATH: String = "res://assets/furniture/vintage_computer_set_20261206.glb"
# New upload bounds: X[-0.4062, 0.5416], Y[0, 0.5415], Z[-0.2752, 0.3224].
# Desk world scale is (0.68, 0.85, 0.68); these enlarged local factors yield a
# uniform 0.85 world scale. The model base is at Y=0 and the CRT faces +Z.
const COMPUTER_SET_SCALE := Vector3(1.43, 1.15, 1.43)
const COMPUTER_SET_TABLETOP_Y: float = 0.82
# Re-centred for the 8% larger uploaded computer using its measured source bounds.
const COMPUTER_SET_ALIGNMENT_X: float = -0.0780
const COMPUTER_SET_DEPTH_ALIGNMENT_Z: float = -0.0272

const REAR_DOOR_MODEL_PATH: String = "res://assets/furniture/rear_door.glb"
const WALL_CLOCK_MODEL_PATH: String = "res://assets/furniture/optimized_wall_clock.glb"
const WINDOW_FRAME_MODEL_PATH: String = "res://assets/furniture/20261203203413_990d241e.glb"
const WINDOW_EXTERIOR_GENERATOR = preload("res://window_exterior.gd")
const FULL_LENGTH_MIRROR_MODEL_PATH: String = "res://assets/furniture/full_length_mirror_optimized.glb"
const FULL_LENGTH_MIRROR_TARGET_HEIGHT: float = 2.04
# The optimized door is centred at X=0 with its base at Y=0. These dimensions
# match the existing 1.28 x 2.58 m frame while leaving the hinge at local X=0.
const REAR_DOOR_MODEL_SCALE := Vector3(2.46, 1.90, 1.40)
const REAR_DOOR_FRAME_CENTER_X: float = 0.525
const REAR_DOOR_FRAME_CENTER_Y: float = -1.025
var clock_hour_base_degrees: float = 25.0
var clock_minute_base_degrees: float = -60.0
var clock_second_base_degrees: float = 0.0

var door_is_open := false
var bedside_lamp_is_on := true
var wardrobe_is_open := false
var wardrobe_left_door_pivot: Node3D
var wardrobe_right_door_pivot: Node3D
var wardrobe_tween: Tween
var wardrobe_imported_closed_model: Node3D
var wardrobe_animated_interior: Node3D
var window_blind_is_raised := false
var window_blind_mesh: MeshInstance3D
var window_blind_collision: CollisionShape3D
var window_blind_collision_full_height: float = 0.0
var window_blind_tween: Tween
var window_blind_lowered_position := Vector3.ZERO
var window_blind_raised_position := Vector3.ZERO
var door_frame_local_center := Vector3(0.525, 0.0, 0.0)
var clock_checked_count := 0
var clock_event_active := false
var clock_event_page := 0
var clock_event_completed := false
@onready var clock_hour_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/HourHandPivot
@onready var clock_minute_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/MinuteHandPivot
@onready var clock_second_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/SecondHandPivot
var lamp_tween: Tween
var imported_lamp_material: BaseMaterial3D
var subtitle_tween: Tween
var subtitle_time_remaining: float = 0.0
var subtitle_panel: PanelContainer
var subtitle_heading: Label
var subtitle_body: Label
var interaction_hint_tween: Tween
var current_hint_key := ""
var prompt_label: Label
var crosshair_label: Label
var computer_panel: PanelContainer
var computer_launch_button: Button
var computer_screen_material: BaseMaterial3D
var computer_screen_light: OmniLight3D
var computer_screen_tween: Tween
var computer_screen_light_tween: Tween
var computer_screen_shader_material: ShaderMaterial
var computer_screen_is_on := false
var touch_move := Vector2.ZERO
var touch_look := Vector2.ZERO
var computer_transition_active := false
var computer_transition_tween: Tween
var player_is_seated_at_computer := false
var computer_return_pending := false
var computer_seat_pose_valid := false
var computer_seated_position := Vector3.ZERO
var computer_seated_rotation := Vector3.ZERO
var computer_seated_head_position := Vector3.ZERO
var computer_seated_pitch := 0.0
var pre_computer_seat_position := Vector3.ZERO
var pre_computer_seat_rotation := Vector3.ZERO
var pre_computer_seat_head_position := Vector3.ZERO
var pre_computer_seat_pitch := 0.0
var computer_chair: Node3D
var computer_chair_visual: Node3D
var computer_chair_motion_root: Node3D
var computer_chair_pulled_position := Vector3.ZERO
var computer_chair_stowed_position := Vector3.ZERO
var computer_chair_visual_pulled_position := Vector3.ZERO
var computer_chair_visual_stowed_position := Vector3.ZERO
var computer_chair_ground_correction_source: float = 0.0
var computer_chair_is_pulled := false
var computer_chair_motion_active := false
var computer_seat_phase := "idle"
var computer_seat_phase_history: Array[String] = []
var joystick_touch_index := -1
var look_touch_index := -1
var look_last_position := Vector2.ZERO
var mobile_touch_roles: Dictionary = {}
var mobile_interaction_touch_start_positions: Dictionary = {}
var mobile_interaction_touch_last_positions: Dictionary = {}
var mobile_controls_active := false
var e2e_telemetry_enabled := false
var force_mobile_asset_budget_for_tests := false
var look_target_refresh_timer := 0.0
var cached_look_target: Node
var interaction_request_pending := false
var pending_interaction_target: Node
var interaction_attempt_count: int = 0
var interaction_button_touch_count: int = 0
var interaction_last_target_name := ""
var curtain_interaction_area: Area3D
var window_glass_interaction_area: Area3D
var window_interaction_count: int = 0
var window_blind_toggle_count: int = 0
var interaction_aim_shape: CapsuleShape3D
var interaction_aim_query: PhysicsShapeQueryParameters3D
var e2e_telemetry_elapsed := 0.0
var startup_started_at_msec: int = 0
var interface_theme: Theme
var joystick_base: Panel
var joystick_knob: Panel
var interaction_button: Button
const JOYSTICK_RADIUS: float = 58.0
const INTERACTION_AIM_DISTANCE: float = 4.1
const MOBILE_COMPUTER_AIM_DISTANCE: float = 3.6
const MAX_MOBILE_LOOK_STEP_PIXELS: float = 112.0
const CJK_UI_FONT_PATH: String = "res://assets/fonts/null_room_cjk_ui_subset.ttf"
const COMPUTER_SEAT_TRANSITION_SECONDS: float = 0.72
const COMPUTER_CHAIR_STOW_DISTANCE: float = 0.42
const COMPUTER_CHAIR_PULL_SECONDS: float = 0.56
const COMPUTER_CHAIR_RETURN_SECONDS: float = 0.58
const FOOTSTEP_INTERVAL_MIN: float = 0.42
const FOOTSTEP_INTERVAL_MAX: float = 0.56
const MOBILE_COMPUTER_TRIANGLE_BUDGET: int = 550000
const MOBILE_DESK_CHAIR_TRIANGLE_BUDGET: int = 180000
const MOBILE_MIRROR_TRIANGLE_BUDGET: int = 200000
const LOOK_TARGET_REFRESH_INTERVAL: float = 0.08
const MOBILE_TAP_MAX_DRIFT_PIXELS: float = 32.0
const CURTAIN_RAISED_HOTSPOT_HEIGHT: float = 0.30
const ROOM_SFX_MAX_DURATION := {
	"wardrobe": 0.95,
	"door_lock": 0.75,
	"lamp_switch": 0.22,
	"clock": 0.22
}
# The capsule centre sits half a capsule above the seat; this places the camera eye 0.74 m above the seat.
const COMPUTER_SEATED_HEAD_Y: float = -0.61
var pitch := deg_to_rad(-3.0)
var room_audio_players: Dictionary = {}
var room_audio_unlocked := false
var footstep_timer := 0.0
var room_sfx_cutoff_timer: Timer
var active_room_sfx_name := ""
var footstep_variant := 0
var safe_spawn_position := Vector3.ZERO
const FALL_RECOVERY_Y := -3.0

# Runtime effects use short clips matched to their interactions. The original
# long MP3 recordings remain in the project as source material, not one-shot SFX.
const ROOM_AUDIO_FILES := {
	# Keep the long room recording as ambience, but use the two supplied short
	# wooden-step recordings as alternating one-shots. Slicing a long MP3 at
	# fixed offsets made every step sound clipped and mechanically repetitive.
	"ambient": "res://Audio/NULL_ROOM_Audio/freesound_community-room-tone-with-computer-noise-33598.mp3",
	"footsteps_a": "res://footstep_wood_01.wav",
	"footsteps_b": "res://footstep_wood_02.wav",
	"wardrobe": "res://Audio/NULL_ROOM_Audio/kuzu420-opening-closing-wardrobe-v1-402296.mp3",
	"door_lock": "res://Audio/NULL_ROOM_Audio/sfxmint-keys-jingling-01.mp3",
	"lamp_switch": "res://lamp_switch_soft.wav",
	"clock": "res://Audio/NULL_ROOM_Audio/koiroylers-classic-clock-ticking-351986.mp3"
}

func _setup_imported_bed_visual() -> void:
	# The uploaded bed GLB is the active visual source. Hide obsolete bed
	# meshes immediately while preserving its StaticBody3D and collision shape.
	var bed := get_node_or_null("BedroomFurniture/Bed") as StaticBody3D
	if bed == null:
		push_error("Bed model exists, but BedroomFurniture/Bed is missing.")
		return
	for child in bed.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = false
	if not ResourceLoader.exists(BED_MODEL_PATH):
		push_error("Required bed model is missing: " + BED_MODEL_PATH + ". Legacy bed visuals remain disabled.")
		return
	var bed_scene := load(BED_MODEL_PATH) as PackedScene
	if bed_scene == null:
		push_error("Required bed model could not be loaded: " + BED_MODEL_PATH)
		return
	var imported_model := bed_scene.instantiate() as Node3D
	if imported_model == null:
		push_error("Required bed model has no Node3D root: " + BED_MODEL_PATH)
		return
	imported_model.name = "OptimizedBedModel"
	imported_model.position = Vector3.ZERO
	imported_model.scale = BED_MODEL_SCALE
	# Replace visible geometry only. The StaticBody3D, collision shape, and
	# sibling BedInteraction Area3D remain untouched.
	bed.add_child(imported_model)


func _setup_imported_nightstand_visual() -> void:
	# The uploaded bedside cabinet is the active visual source. Do not silently
	# fall back to the obsolete hand-built cabinet when this asset is unavailable.
	# Hide obsolete cabinet meshes before any resource checks. Preserve
	# BedsideTableCollision and NightstandInteraction nodes.
	var furniture := get_node_or_null("BedroomFurniture") as Node3D
	if furniture != null:
		for child in furniture.get_children():
			if child is MeshInstance3D:
				var child_name := str(child.name)
				if child_name.begins_with("BedsideTable") or child_name.begins_with("Nightstand"):
					(child as MeshInstance3D).visible = false
	if not ResourceLoader.exists(NIGHTSTAND_MODEL_PATH):
		push_error("Required bedside cabinet model is missing: " + NIGHTSTAND_MODEL_PATH)
		return
	var collision_body := get_node_or_null("BedroomFurniture/BedsideTableCollision") as StaticBody3D
	if furniture == null or collision_body == null:
		push_error("Bedside cabinet model exists, but its furniture/collision nodes are missing.")
		return
	var cabinet_scene := load(NIGHTSTAND_MODEL_PATH) as PackedScene
	if cabinet_scene == null:
		push_error("Required bedside cabinet model could not be loaded: " + NIGHTSTAND_MODEL_PATH)
		return
	var cabinet := cabinet_scene.instantiate() as Node3D
	if cabinet == null:
		push_error("Required bedside cabinet model has no Node3D root: " + NIGHTSTAND_MODEL_PATH)
		return
	cabinet.name = "OptimizedNightstandModel"
	cabinet.position = Vector3(-1.55, 0.0, -0.3125)
	cabinet.scale = NIGHTSTAND_MODEL_SCALE
	furniture.add_child(cabinet)

	# Refit the existing solid collider to the imported cabinet's exact footprint.
	collision_body.position.y = 0.289
	var body_shape := collision_body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_shape != null and body_shape.shape is BoxShape3D:
		var resized_body_shape := (body_shape.shape as BoxShape3D).duplicate() as BoxShape3D
		resized_body_shape.size = Vector3(0.95, 0.68, 0.78)
		body_shape.shape = resized_body_shape

	# Keep the existing nightstand interaction target and ray-pick group.
	var nightstand_area := get_node_or_null("BedroomFurniture/NightstandInteraction") as Area3D
	if nightstand_area != null:
		nightstand_area.position.y = 0.34
		var area_shape := nightstand_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if area_shape != null and area_shape.shape is BoxShape3D:
			var resized_area_shape := (area_shape.shape as BoxShape3D).duplicate() as BoxShape3D
			resized_area_shape.size = Vector3(0.95, 0.75, 0.85)
			area_shape.shape = resized_area_shape

	# Raise the bedside lamp and book to the new tabletop height (about 0.58 m).
	for prop_name in ["LampBase", "LampStem", "LampShade", "BedsideBook"]:
		var prop := furniture.get_node_or_null(prop_name) as Node3D
		if prop != null:
			prop.position.y += 0.08
	var bedside_book := furniture.get_node_or_null("BedsideBook") as Node3D
	if bedside_book != null:
		bedside_book.position.x = -1.26
	var lamp_light := get_node_or_null("BedsideLampLight") as OmniLight3D
	if lamp_light != null:
		lamp_light.position.y += 0.08

func _setup_imported_bookshelf_visual() -> void:
	var bookshelf := get_node_or_null("BedroomFurniture/Bookshelf") as StaticBody3D
	if bookshelf == null:
		push_error("Optimized bookshelf model exists, but the original StaticBody3D/collider is missing.")
		return
	# Do not let old placeholder geometry survive a failed optimized import.
	_set_bookshelf_structure_visibility_except(bookshelf, false, null)
	_hide_procedural_bookshelf_book_visuals(bookshelf)
	if not ResourceLoader.exists(BOOKSHELF_MODEL_PATH):
		push_error("Required optimized bookshelf model is missing: " + BOOKSHELF_MODEL_PATH)
		return
	var bookshelf_scene := load(BOOKSHELF_MODEL_PATH) as PackedScene
	if bookshelf_scene == null:
		push_error("Required optimized bookshelf GLB could not be loaded: " + BOOKSHELF_MODEL_PATH)
		return
	var imported_bookshelf := bookshelf_scene.instantiate() as Node3D
	if imported_bookshelf == null:
		push_error("Required optimized bookshelf scene has no Node3D root: " + BOOKSHELF_MODEL_PATH)
		return
	imported_bookshelf.name = "BookshelfOptimizedSource"

	var mesh_nodes: Array[Node] = []
	if imported_bookshelf is MeshInstance3D:
		mesh_nodes.append(imported_bookshelf)
	mesh_nodes.append_array(imported_bookshelf.find_children("*", "MeshInstance3D", true, false))
	var triangle_count := 0
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			if arrays.size() <= Mesh.ARRAY_VERTEX:
				continue
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices is PackedInt32Array and not indices.is_empty():
				triangle_count += int(indices.size() / 3)
			else:
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				triangle_count += int(vertices.size() / 3)
	if triangle_count <= 0 or triangle_count > BOOKSHELF_MAX_TRIANGLES:
		imported_bookshelf.free()
		push_error("Optimized bookshelf exceeds mobile geometry budget (%d / %d triangles)." % [
			triangle_count, BOOKSHELF_MAX_TRIANGLES
		])
		return

	var fitted_bookshelf := _attach_fitted_imported_scene(
		bookshelf,
		imported_bookshelf,
		BOOKSHELF_TARGET_SIZE,
		"OptimizedBookshelfModel",
		false
	)
	if fitted_bookshelf == null:
		imported_bookshelf.free()
		push_error("Optimized bookshelf has invalid mesh bounds; refusing legacy visual fallback.")
		return

	var material_count := 0
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if source_material == null:
				continue
			var warm_wood_material := source_material.duplicate() as BaseMaterial3D
			if warm_wood_material == null:
				continue
			# Retain all PBR maps, but use a dielectric response for readable timber.
			warm_wood_material.metallic = 0.0
			warm_wood_material.roughness = maxf(warm_wood_material.roughness, 0.84)
			warm_wood_material.metallic_specular = 0.18
			warm_wood_material.albedo_color = warm_wood_material.albedo_color * Color(1.06, 1.03, 0.98, 1.0)
			mesh_instance.set_surface_override_material(surface_index, warm_wood_material)
			material_count += 1
	if material_count == 0:
		fitted_bookshelf.queue_free()
		push_error("Optimized bookshelf has no compatible PBR materials; refusing legacy visual fallback.")
		return

	var shelf_collision := bookshelf.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shelf_collision == null or not (shelf_collision.shape is BoxShape3D):
		fitted_bookshelf.queue_free()
		push_error("Original bookshelf BoxShape3D collider is missing; cannot safely attach optimized visual.")
		return
	var fitted_collision := (shelf_collision.shape as BoxShape3D).duplicate() as BoxShape3D
	fitted_collision.size = BOOKSHELF_TARGET_SIZE
	shelf_collision.shape = fitted_collision

	# Only hide the old visual meshes. StaticBody3D, resized collider and interaction stay.
	_set_bookshelf_structure_visibility_except(bookshelf, false, fitted_bookshelf)
	print("Optimized bookshelf accepted: %d triangles, %d material surfaces." % [
		triangle_count, material_count
	])


func _hide_procedural_bookshelf_book_visuals(bookshelf: Node3D) -> void:
	if bookshelf == null:
		return
	for mesh_node in bookshelf.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null:
			continue
		var mesh_name := str(mesh_instance.name)
		if mesh_name.begins_with("Book") or mesh_name.begins_with("LowerBook") or mesh_name.begins_with("UpperBook"):
			mesh_instance.visible = false
	var standalone_decor_book := get_node_or_null("BedroomFurniture/BookshelfDecorBook") as MeshInstance3D
	if standalone_decor_book != null:
		standalone_decor_book.visible = false


func _set_bookshelf_structure_visibility_except(node: Node, is_visible: bool, preserved_subtree: Node) -> void:
	if node == preserved_subtree:
		return
	if node is MeshInstance3D:
		var mesh_name := str(node.name)
		var is_procedural_book := (
			mesh_name.begins_with("Book")
			or mesh_name.begins_with("LowerBook")
			or mesh_name.begins_with("UpperBook")
		)
		if not is_procedural_book:
			(node as MeshInstance3D).visible = is_visible
	for child in node.get_children():
		_set_bookshelf_structure_visibility_except(child, is_visible, preserved_subtree)


func _setup_imported_bookshelf_book_stack() -> void:
	# The bookcase remains attached to its existing collision/interaction body;
	# all hand-built book placeholders are hidden so only the supplied GLB is shown.
	var bookshelf := get_node_or_null("BedroomFurniture/Bookshelf") as StaticBody3D
	if bookshelf == null:
		push_error("Antique book stack cannot be fitted because the original bookshelf body is missing.")
		return
	# Hide hand-built book placeholders before loading; a failed GLB must not
	# leave the old books visible as if the uploaded asset had been integrated.
	_hide_procedural_bookshelf_book_visuals(bookshelf)
	if not ResourceLoader.exists(BOOK_STACK_MODEL_PATH):
		push_error("Required optimized antique book stack is missing: " + BOOK_STACK_MODEL_PATH)
		return
	var packed_scene := load(BOOK_STACK_MODEL_PATH) as PackedScene
	if packed_scene == null:
		push_error("Required optimized antique book stack could not be loaded: " + BOOK_STACK_MODEL_PATH)
		return
	var book_stack := packed_scene.instantiate() as Node3D
	if book_stack == null:
		push_error("Required optimized antique book stack has no Node3D root: " + BOOK_STACK_MODEL_PATH)
		return
	var source_mesh := _find_imported_array_mesh(book_stack)
	if source_mesh == null:
		book_stack.free()
		push_error("Required optimized antique book stack has no triangle ArrayMesh: " + BOOK_STACK_MODEL_PATH)
		return

	# Include the GLB root as well as descendants. Some single-mesh exports
	# place the only MeshInstance3D directly on the scene root.
	var book_mesh_nodes: Array[Node] = []
	if book_stack is MeshInstance3D:
		book_mesh_nodes.append(book_stack)
	book_mesh_nodes.append_array(book_stack.find_children("*", "MeshInstance3D", true, false))

	# Keep this small mobile prop within a predictable geometry budget. An
	# unoptimized source export can exceed 400k triangles and is rejected safely.
	var book_stack_triangle_count := 0
	for mesh_node in book_mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var surface_arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			if surface_arrays.size() <= Mesh.ARRAY_VERTEX:
				continue
			var surface_indices = surface_arrays[Mesh.ARRAY_INDEX]
			if surface_indices is PackedInt32Array and not surface_indices.is_empty():
				book_stack_triangle_count += int(surface_indices.size() / 3)
			else:
				var surface_vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
				book_stack_triangle_count += int(surface_vertices.size() / 3)
	if book_stack_triangle_count <= 0 or book_stack_triangle_count > BOOK_STACK_MAX_TRIANGLES:
		book_stack.free()
		push_error("Antique book stack exceeds the mobile geometry budget (%d / %d triangles)." % [
			book_stack_triangle_count, BOOK_STACK_MAX_TRIANGLES
		])
		return
	print("Antique book stack accepted: %d triangles (mobile budget %d)." % [
		book_stack_triangle_count, BOOK_STACK_MAX_TRIANGLES
	])
	book_stack.name = "ImportedBookStack"
	var has_imported_bookshelf := bookshelf.get_node_or_null("OptimizedBookshelfModel") != null
	book_stack.position = Vector3(0.0, -0.06 if has_imported_bookshelf else -0.445, 0.02)
	book_stack.scale = BOOK_STACK_MODEL_SCALE

	# Its source uses metallicFactor=1 for worn leather and paper. In the room,
	# remap that to a mostly dielectric book surface while retaining all textures.
	var material_count := 0
	for mesh_node in book_mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if source_material == null:
				continue
			var book_material := source_material.duplicate() as BaseMaterial3D
			if book_material == null:
				continue
			book_material.metallic = 0.0
			book_material.roughness = maxf(book_material.roughness, 0.84)
			mesh_instance.set_surface_override_material(surface_index, book_material)
			material_count += 1
	if material_count == 0:
		book_stack.free()
		push_error("Antique book stack has no compatible PBR materials; refusing legacy book fallback.")
		return

	bookshelf.add_child(book_stack)
	# Do not leave the old procedural upper/lower books visible behind the GLB.
	_hide_procedural_bookshelf_book_visuals(bookshelf)
	print("Imported antique book stack fitted to the original bookshelf body.")


func _transform_to_imported_root(node: Node3D, imported_root: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var cursor: Node = node
	while cursor != imported_root:
		var cursor_3d := cursor as Node3D
		if cursor_3d == null:
			push_error("Desk/chair split encountered a non-Node3D ancestor.")
			return Transform3D.IDENTITY
		result = cursor_3d.transform * result
		cursor = cursor.get_parent()
		if cursor == null:
			push_error("Desk/chair mesh is no longer beneath its imported root.")
			return Transform3D.IDENTITY
	return result


func _transform_split_surface_arrays(
	source_arrays: Array,
	mesh_to_root: Transform3D,
	root_edit_basis: Basis,
	root_edit_origin: Vector3,
	root_translation: Vector3
) -> Array:
	var result := source_arrays.duplicate(true)
	var root_to_mesh := mesh_to_root.affine_inverse()
	var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
	var transformed_vertices := PackedVector3Array()
	transformed_vertices.resize(source_vertices.size())
	for index in range(source_vertices.size()):
		var root_vertex := mesh_to_root * source_vertices[index]
		root_vertex = root_edit_origin + root_edit_basis * (root_vertex - root_edit_origin) + root_translation
		transformed_vertices[index] = root_to_mesh * root_vertex
	result[Mesh.ARRAY_VERTEX] = transformed_vertices

	if source_arrays.size() > Mesh.ARRAY_NORMAL and source_arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		var source_normals: PackedVector3Array = source_arrays[Mesh.ARRAY_NORMAL]
		var transformed_normals := source_normals.duplicate()
		var normal_transform := (
			mesh_to_root.basis.transposed() *
			root_edit_basis.inverse().transposed() *
			mesh_to_root.basis.inverse().transposed()
		)
		for index in range(source_normals.size()):
			var normal := normal_transform * source_normals[index]
			if normal.length_squared() > 0.0001:
				transformed_normals[index] = normal.normalized()
		result[Mesh.ARRAY_NORMAL] = transformed_normals

	if source_arrays.size() > Mesh.ARRAY_TANGENT and source_arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
		var source_tangents: PackedFloat32Array = source_arrays[Mesh.ARRAY_TANGENT]
		var transformed_tangents := source_tangents.duplicate()
		var tangent_transform := mesh_to_root.basis.inverse() * root_edit_basis * mesh_to_root.basis
		for index in range(int(source_tangents.size() / 4)):
			var offset := index * 4
			var tangent := tangent_transform * Vector3(
				source_tangents[offset],
				source_tangents[offset + 1],
				source_tangents[offset + 2]
			)
			if tangent.length_squared() > 0.0001:
				tangent = tangent.normalized()
			transformed_tangents[offset] = tangent.x
			transformed_tangents[offset + 1] = tangent.y
			transformed_tangents[offset + 2] = tangent.z
		result[Mesh.ARRAY_TANGENT] = transformed_tangents
	return result


func _get_desk_chair_component_root(parents: PackedInt32Array, vertex_index: int) -> int:
	# Read-only lookup. Parent/rank mutations stay in the caller's local arrays,
	# avoiding copy-on-write surprises at a GDScript function boundary.
	var root_index := vertex_index
	while int(parents[root_index]) != root_index:
		root_index = int(parents[root_index])
	return root_index


func _adjust_imported_desk_chair_regions(imported_root: Node3D) -> bool:
	# The merged GLB is a single optimized mesh. UV seams duplicate vertex
	# records, so first weld coincident positions, then build triangle-connected
	# components. Each complete component is assigned to desk OR chair; no leg
	# can be sliced at the old fixed-X plane.
	var mesh_nodes: Array[MeshInstance3D] = []
	if imported_root is MeshInstance3D:
		mesh_nodes.append(imported_root as MeshInstance3D)
	mesh_nodes.append_array(imported_root.find_children("*", "MeshInstance3D", true, false))
	if mesh_nodes.is_empty():
		return false

	var mesh_to_root_by_path: Dictionary = {}
	var surface_component_assignments: Dictionary = {}
	var chair_vertex_count := 0
	var desk_vertex_count := 0
	var chair_region_min_y := INF
	var chair_region_min := Vector3(INF, INF, INF)
	var chair_region_max := Vector3(-INF, -INF, -INF)
	var desk_region_min := Vector2(INF, INF)
	var desk_region_max := Vector2(-INF, -INF)
	var connected_component_count := 0
	var chair_component_count := 0
	var desk_component_count := 0
	var chair_split_threshold_x := DESK_CHAIR_REGION_MAX_SOURCE_X + DESK_CHAIR_COMPONENT_X_TOLERANCE

	for mesh_instance in mesh_nodes:
		var source_mesh := mesh_instance.mesh as ArrayMesh
		if source_mesh == null:
			push_error("Desk/chair split requires ArrayMesh data at " + str(imported_root.get_path_to(mesh_instance)))
			return false
		var mesh_to_root := _transform_to_imported_root(mesh_instance, imported_root)
		if absf(mesh_to_root.basis.determinant()) < 0.000001:
			push_error("Desk/chair source mesh has a singular transform.")
			return false
		var mesh_path := str(imported_root.get_path_to(mesh_instance))
		mesh_to_root_by_path[mesh_path] = mesh_to_root

		for surface_index in range(source_mesh.get_surface_count()):
			var arrays: Array = source_mesh.surface_get_arrays(surface_index)
			if arrays.size() <= Mesh.ARRAY_VERTEX or not (arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var source_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if source_indices.is_empty():
				for vertex_index in range(vertices.size()):
					source_indices.append(vertex_index)
			if source_mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var usable_count := source_indices.size() - source_indices.size() % 3
			var triangle_count := int(usable_count / 3)
			if triangle_count <= 0:
				continue

			var component_parents := PackedInt32Array()
			component_parents.resize(vertices.size())
			var component_ranks := PackedInt32Array()
			component_ranks.resize(vertices.size())
			for vertex_index in range(vertices.size()):
				component_parents[vertex_index] = vertex_index
				component_ranks[vertex_index] = 0

			# glTF optimization splits vertices at UV/normal seams. Weld only
			# positions matching within 0.00001 m before connecting triangle edges.
			var coincident_vertex_by_position: Dictionary = {}
			for vertex_index in range(vertices.size()):
				var vertex_position := vertices[vertex_index]
				var position_key := Vector3i(
					roundi(vertex_position.x * DESK_CHAIR_POSITION_WELD_SCALE),
					roundi(vertex_position.y * DESK_CHAIR_POSITION_WELD_SCALE),
					roundi(vertex_position.z * DESK_CHAIR_POSITION_WELD_SCALE)
				)
				if coincident_vertex_by_position.has(position_key):
					var first_root := _get_desk_chair_component_root(component_parents, vertex_index)
					var second_root := _get_desk_chair_component_root(
						component_parents,
						int(coincident_vertex_by_position[position_key])
					)
					if first_root != second_root:
						if component_ranks[first_root] < component_ranks[second_root]:
							var swap_root := first_root
							first_root = second_root
							second_root = swap_root
						component_parents[second_root] = first_root
						if component_ranks[first_root] == component_ranks[second_root]:
							component_ranks[first_root] += 1
				else:
					coincident_vertex_by_position[position_key] = vertex_index

			for triangle_start in range(0, usable_count, 3):
				var first_vertex := int(source_indices[triangle_start])
				var second_vertex := int(source_indices[triangle_start + 1])
				var third_vertex := int(source_indices[triangle_start + 2])
				if (
					first_vertex < 0 or first_vertex >= vertices.size()
					or second_vertex < 0 or second_vertex >= vertices.size()
					or third_vertex < 0 or third_vertex >= vertices.size()
				):
					push_error("Desk/chair source mesh contains an out-of-range triangle index.")
					return false
				var first_root := _get_desk_chair_component_root(component_parents, first_vertex)
				var second_root := _get_desk_chair_component_root(component_parents, second_vertex)
				if first_root != second_root:
					if component_ranks[first_root] < component_ranks[second_root]:
						var swap_root := first_root
						first_root = second_root
						second_root = swap_root
					component_parents[second_root] = first_root
					if component_ranks[first_root] == component_ranks[second_root]:
						component_ranks[first_root] += 1

				first_root = _get_desk_chair_component_root(component_parents, second_vertex)
				second_root = _get_desk_chair_component_root(component_parents, third_vertex)
				if first_root != second_root:
					if component_ranks[first_root] < component_ranks[second_root]:
						var swap_root := first_root
						first_root = second_root
						second_root = swap_root
					component_parents[second_root] = first_root
					if component_ranks[first_root] == component_ranks[second_root]:
						component_ranks[first_root] += 1

			var triangle_component_roots := PackedInt32Array()
			triangle_component_roots.resize(triangle_count)
			var component_x_sums: Dictionary = {}
			var component_triangle_counts: Dictionary = {}
			for triangle_index in range(triangle_count):
				var triangle_start := triangle_index * 3
				var first_root_vertex := mesh_to_root * vertices[source_indices[triangle_start]]
				var second_root_vertex := mesh_to_root * vertices[source_indices[triangle_start + 1]]
				var third_root_vertex := mesh_to_root * vertices[source_indices[triangle_start + 2]]
				var triangle_center_x := (first_root_vertex.x + second_root_vertex.x + third_root_vertex.x) / 3.0
				var component_root := _get_desk_chair_component_root(
					component_parents,
					int(source_indices[triangle_start])
				)
				triangle_component_roots[triangle_index] = component_root
				component_x_sums[component_root] = float(component_x_sums.get(component_root, 0.0)) + triangle_center_x
				component_triangle_counts[component_root] = int(component_triangle_counts.get(component_root, 0)) + 1

			var component_is_chair: Dictionary = {}
			for component_key in component_x_sums.keys():
				var component_root := int(component_key)
				var component_center_x := float(component_x_sums[component_root]) / float(component_triangle_counts[component_root])
				var is_chair_component := component_center_x <= chair_split_threshold_x
				component_is_chair[component_root] = is_chair_component
				if is_chair_component:
					chair_component_count += 1
				else:
					desk_component_count += 1
			connected_component_count += component_is_chair.size()

			var triangle_is_chair := PackedByteArray()
			triangle_is_chair.resize(triangle_count)
			for triangle_index in range(triangle_count):
				var triangle_start := triangle_index * 3
				var component_root := int(triangle_component_roots[triangle_index])
				var is_chair_component := bool(component_is_chair[component_root])
				triangle_is_chair[triangle_index] = 1 if is_chair_component else 0
				for corner in range(3):
					var root_vertex := mesh_to_root * vertices[source_indices[triangle_start + corner]]
					if is_chair_component:
						chair_region_min.x = minf(chair_region_min.x, root_vertex.x)
						chair_region_min.y = minf(chair_region_min.y, root_vertex.y)
						chair_region_min.z = minf(chair_region_min.z, root_vertex.z)
						chair_region_max.x = maxf(chair_region_max.x, root_vertex.x)
						chair_region_max.y = maxf(chair_region_max.y, root_vertex.y)
						chair_region_max.z = maxf(chair_region_max.z, root_vertex.z)
						chair_region_min_y = minf(chair_region_min_y, root_vertex.y)
						chair_vertex_count += 1
					else:
						desk_region_min.x = minf(desk_region_min.x, root_vertex.x)
						desk_region_min.y = minf(desk_region_min.y, root_vertex.z)
						desk_region_max.x = maxf(desk_region_max.x, root_vertex.x)
						desk_region_max.y = maxf(desk_region_max.y, root_vertex.z)
						desk_vertex_count += 1
			surface_component_assignments[mesh_path + "::" + str(surface_index)] = triangle_is_chair

	if chair_vertex_count <= 0 or desk_vertex_count <= 0 or not is_finite(chair_region_min_y):
		push_error("Desk/chair GLB did not contain distinct connected chair and desktop components.")
		return false

	var chair_ground_offset := -chair_region_min_y
	var desk_region_center := Vector3(
		(desk_region_min.x + desk_region_max.x) * 0.5,
		0.0,
		(desk_region_min.y + desk_region_max.y) * 0.5
	)
	var chair_visual_root := imported_root.duplicate() as Node3D
	if chair_visual_root == null:
		return false
	chair_visual_root.name = "AnimatedChairVisualRoot"
	chair_visual_root.transform = Transform3D.IDENTITY

	var rebuilt_mesh_count := 0
	var desk_triangle_count := 0
	var chair_triangle_count := 0
	for mesh_instance in mesh_nodes:
		var source_mesh := mesh_instance.mesh as ArrayMesh
		var mesh_path := str(imported_root.get_path_to(mesh_instance))
		var mesh_to_root: Transform3D = mesh_to_root_by_path[mesh_path]
		var desk_mesh := ArrayMesh.new()
		var chair_mesh := ArrayMesh.new()

		for surface_index in range(source_mesh.get_surface_count()):
			var source_arrays: Array = source_mesh.surface_get_arrays(surface_index)
			if source_arrays.size() <= Mesh.ARRAY_VERTEX or not (source_arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
				continue
			var vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
			var source_indices: PackedInt32Array = source_arrays[Mesh.ARRAY_INDEX]
			if source_indices.is_empty():
				for vertex_index in range(vertices.size()):
					source_indices.append(vertex_index)
			var primitive_type := source_mesh.surface_get_primitive_type(surface_index)
			if primitive_type != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var triangle_is_chair: PackedByteArray = surface_component_assignments.get(
				mesh_path + "::" + str(surface_index),
				PackedByteArray()
			)
			var usable_count := source_indices.size() - source_indices.size() % 3
			var triangle_count := int(usable_count / 3)
			if triangle_is_chair.size() != triangle_count:
				chair_visual_root.free()
				push_error("Desk/chair connected-component assignment did not match the source surface.")
				return false
			var desk_indices := PackedInt32Array()
			var chair_indices := PackedInt32Array()
			for triangle_index in range(triangle_count):
				var triangle_start := triangle_index * 3
				if triangle_is_chair[triangle_index] == 1:
					for corner in range(3):
						chair_indices.append(source_indices[triangle_start + corner])
					chair_triangle_count += 1
				else:
					for corner in range(3):
						desk_indices.append(source_indices[triangle_start + corner])
					desk_triangle_count += 1

			if not desk_indices.is_empty():
				var desk_arrays := _transform_split_surface_arrays(
					source_arrays,
					mesh_to_root,
					Basis.from_scale(Vector3(DESK_REGION_HORIZONTAL_SCALE, 1.0, DESK_REGION_HORIZONTAL_SCALE)),
					desk_region_center,
					Vector3.ZERO
				)
				desk_arrays[Mesh.ARRAY_INDEX] = desk_indices
				desk_mesh.add_surface_from_arrays(primitive_type, desk_arrays)
				var desk_surface_material := source_mesh.surface_get_material(surface_index)
				if desk_surface_material != null:
					desk_mesh.surface_set_material(desk_mesh.get_surface_count() - 1, desk_surface_material)

			if not chair_indices.is_empty():
				# Preserve the uploaded chair geometry exactly. The isolated chair is
				# grounded by moving its visual root, not by rewriting vertex buffers.
				var chair_arrays := source_arrays.duplicate(true)
				chair_arrays[Mesh.ARRAY_INDEX] = chair_indices
				chair_mesh.add_surface_from_arrays(primitive_type, chair_arrays)
				var chair_surface_material := source_mesh.surface_get_material(surface_index)
				if chair_surface_material != null:
					chair_mesh.surface_set_material(chair_mesh.get_surface_count() - 1, chair_surface_material)

		var relative_path := imported_root.get_path_to(mesh_instance)
		var copied_node: Node = chair_visual_root
		if str(relative_path) != ".":
			copied_node = chair_visual_root.get_node_or_null(relative_path)
		var copied_mesh_instance := copied_node as MeshInstance3D
		if copied_mesh_instance == null:
			chair_visual_root.free()
			push_error("Desk/chair split could not mirror imported node path: " + str(relative_path))
			return false
		mesh_instance.mesh = desk_mesh if desk_mesh.get_surface_count() > 0 else null
		copied_mesh_instance.mesh = chair_mesh if chair_mesh.get_surface_count() > 0 else null
		if mesh_instance.mesh != null or copied_mesh_instance.mesh != null:
			rebuilt_mesh_count += 1

	if rebuilt_mesh_count <= 0 or desk_triangle_count <= 0 or chair_triangle_count <= 0:
		chair_visual_root.free()
		return false

	imported_root.add_child(chair_visual_root)
	chair_visual_root.position = Vector3(0.0, chair_ground_offset, 0.0)
	imported_root.set_meta("chair_region_ground_offset", chair_ground_offset)
	imported_root.set_meta("chair_region_source_min_y", chair_region_min_y)
	imported_root.set_meta("chair_region_min_source", chair_region_min)
	imported_root.set_meta("chair_region_max_source", chair_region_max)
	imported_root.set_meta("chair_region_center_source", (chair_region_min + chair_region_max) * 0.5)
	imported_root.set_meta("chair_region_affected_vertices", chair_vertex_count)
	imported_root.set_meta("desk_region_horizontal_scale", DESK_REGION_HORIZONTAL_SCALE)
	imported_root.set_meta("desk_region_center_source", desk_region_center)
	imported_root.set_meta("chair_region_vertex_count", chair_vertex_count)
	imported_root.set_meta("desk_region_vertex_count", desk_vertex_count)
	imported_root.set_meta("chair_region_triangle_count", chair_triangle_count)
	imported_root.set_meta("desk_region_triangle_count", desk_triangle_count)
	imported_root.set_meta("chair_region_transform_aware", true)
	imported_root.set_meta("desk_chair_component_aware", true)
	imported_root.set_meta("desk_chair_connected_component_count", connected_component_count)
	imported_root.set_meta("desk_chair_chair_component_count", chair_component_count)
	imported_root.set_meta("desk_chair_desk_component_count", desk_component_count)
	imported_root.set_meta("desk_chair_split_threshold_x", chair_split_threshold_x)
	imported_root.set_meta("desk_chair_position_weld_tolerance", 0.00001)
	imported_root.set_meta("desk_chair_component_x_tolerance", DESK_CHAIR_COMPONENT_X_TOLERANCE)
	print("Desk/chair connected-component split: chair=%d triangles, desk=%d triangles, welded components=%d, chair_ground_offset=%.4f" % [
		chair_triangle_count,
		desk_triangle_count,
		connected_component_count,
		chair_ground_offset
	])
	return true


func _setup_imported_desk_chair_set_visual() -> void:
	# Never load the 402k-triangle desktop source on mobile/Web. A separate,
	# explicitly simplified export must exist before the imported set is enabled there.
	var use_mobile_asset := _should_use_mobile_asset_budget()
	var selected_model_path := DESK_CHAIR_SET_MOBILE_MODEL_PATH if use_mobile_asset else DESK_CHAIR_SET_MODEL_PATH
	# Keep physics and seat interaction nodes, but disable every obsolete visual
	# before checking the replacement. A failed import must never masquerade as success.
	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var chair := get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
	if desk == null or chair == null:
		push_error("Desk/chair integration requires the original desk and chair physics bodies.")
		return
	# Replace only the desk/chair furniture geometry. The computer is a
	# separate gameplay object mounted on the desk, not part of the desk model.
	# Hiding every MeshInstance3D below Desk also hid ComputerMonitor/Screen and
	# Keyboard; on mobile the high-poly computer GLB is intentionally skipped,
	# which left the tabletop completely empty.
	for desk_visual_name in ["Top", "LegFrontLeft", "LegFrontRight", "LegBackLeft", "LegBackRight"]:
		var desk_visual := desk.get_node_or_null(desk_visual_name) as MeshInstance3D
		if desk_visual != null:
			desk_visual.visible = false
	# Also hide all remaining direct procedural desk meshes (including the old front-edge trim).
	# Computer widgets live under wrapper nodes and remain controlled by their own setup.
	for desk_child in desk.get_children():
		if desk_child is MeshInstance3D:
			(desk_child as MeshInstance3D).visible = false
	# Chair visuals are replaced by the combined desk/chair export. Keep the
	# Seat marker hidden, but preserve all physics and interaction nodes.
	for chair_visual in chair.find_children("*", "MeshInstance3D", true, false):
		(chair_visual as MeshInstance3D).visible = false
	for chair_child in chair.get_children():
		if chair_child is MeshInstance3D:
			(chair_child as MeshInstance3D).visible = false
	if not ResourceLoader.exists(selected_model_path):
		push_error("Required desk/chair model is missing: " + selected_model_path + ". Legacy visuals remain disabled.")
		return
	# Keep the existing desk/chair physics/interactions and validate the selected export.
	var set_scene := load(selected_model_path) as PackedScene
	if set_scene == null:
		push_error("Required desk/chair model could not be loaded: " + selected_model_path)
		return
	var imported_set := set_scene.instantiate() as Node3D
	if imported_set == null:
		push_error("Required desk/chair model has no Node3D root: " + selected_model_path)
		return
	if use_mobile_asset:
		var mobile_triangle_count := 0
		var mobile_mesh_nodes: Array[Node] = []
		if imported_set is MeshInstance3D:
			mobile_mesh_nodes.append(imported_set)
		mobile_mesh_nodes.append_array(imported_set.find_children("*", "MeshInstance3D", true, false))
		for mesh_node in mobile_mesh_nodes:
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null:
				continue
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
				if arrays.size() <= Mesh.ARRAY_VERTEX:
					continue
				var indices = arrays[Mesh.ARRAY_INDEX]
				if indices is PackedInt32Array and not indices.is_empty():
					mobile_triangle_count += int(indices.size() / 3)
				else:
					var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					mobile_triangle_count += int(vertices.size() / 3)
		if mobile_triangle_count <= 0 or mobile_triangle_count > MOBILE_DESK_CHAIR_TRIANGLE_BUDGET:
			imported_set.free()
			push_error("Simplified mobile desk/chair export rejected by geometry budget (%d / %d triangles); legacy visuals remain disabled." % [
				mobile_triangle_count, MOBILE_DESK_CHAIR_TRIANGLE_BUDGET
			])
			return
	var seat_node := chair.get_node_or_null("Seat")
	var seat_marker := seat_node as Marker3D
	if seat_marker == null:
		var legacy_seat_mesh := seat_node as MeshInstance3D
		if legacy_seat_mesh == null or legacy_seat_mesh.mesh == null:
			push_error("Original chair seat anchor is missing; legacy visuals remain disabled.")
			return
		# Replace the old renderable cushion placeholder with a real non-rendering
		# Marker3D at exactly the same local transform. Sit animation reads this
		# anchor; it must never leave a second static seat visible during pull-out.
		var seat_marker_transform := legacy_seat_mesh.transform
		var seat_marker_index := legacy_seat_mesh.get_index()
		chair.remove_child(legacy_seat_mesh)
		legacy_seat_mesh.free()
		seat_marker = Marker3D.new()
		seat_marker.name = "Seat"
		seat_marker.transform = seat_marker_transform
		seat_marker.set_meta("non_visual_seat_anchor", true)
		chair.add_child(seat_marker)
		chair.move_child(seat_marker, mini(seat_marker_index, chair.get_child_count() - 1))
	else:
		seat_marker.set_meta("non_visual_seat_anchor", true)

	if not _adjust_imported_desk_chair_regions(imported_set):
		imported_set.free()
		push_error("Desk/chair GLB does not expose the expected desk/chair regions; refusing an unadjusted furniture set.")
		return

	imported_set.name = "ImportedDeskChairSet"
	imported_set.position = Vector3(0.0, 0.0, DESK_CHAIR_SET_TOP_ALIGNMENT_Z)
	imported_set.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	imported_set.scale = DESK_CHAIR_SET_SCALE
	# Parent before calculating the animated visual's local travel vector. Using
	# its unparented basis here ignored the desk's 0.85 scale and desynchronized
	# the imported chair mesh from the sibling physics body during pull/return.
	desk.add_child(imported_set)

	computer_chair_visual = imported_set.get_node_or_null("AnimatedChairVisualRoot") as Node3D
	if computer_chair_visual == null:
		push_error("Desk/chair split did not create its animated chair-only visual root.")
		return

	# The desktop intentionally uses a non-uniform scale to match its larger
	# footprint. Do not let that squash or widen the independent chair: cancel
	# the inherited model/desk scale and give the chair a uniform world-space size.
	var desk_world_scale := desk.global_transform.basis.get_scale()
	var inherited_chair_world_scale := Vector3(
		absf(DESK_CHAIR_SET_SCALE.x * desk_world_scale.x),
		absf(DESK_CHAIR_SET_SCALE.y * desk_world_scale.y),
		absf(DESK_CHAIR_SET_SCALE.z * desk_world_scale.z)
	)
	var chair_scale_compensation := Vector3(
		COMPUTER_CHAIR_VISUAL_TARGET_WORLD_SCALE / maxf(inherited_chair_world_scale.x, 0.001),
		COMPUTER_CHAIR_VISUAL_TARGET_WORLD_SCALE / maxf(inherited_chair_world_scale.y, 0.001),
		COMPUTER_CHAIR_VISUAL_TARGET_WORLD_SCALE / maxf(inherited_chair_world_scale.z, 0.001)
	)
	computer_chair_visual.scale = chair_scale_compensation
	computer_chair_visual.set_meta("source_axis_scale_compensation", chair_scale_compensation)
	var chair_source_min_y := float(imported_set.get_meta("chair_region_source_min_y", 0.0))
	var compensated_chair_ground_offset := -chair_source_min_y * chair_scale_compensation.y
	computer_chair_visual.position.y = compensated_chair_ground_offset
	imported_set.set_meta("chair_region_ground_offset", compensated_chair_ground_offset)
	imported_set.set_meta("chair_visual_world_scale_target", COMPUTER_CHAIR_VISUAL_TARGET_WORLD_SCALE)
	print("Chair visual scale compensation: inherited=%s compensation=%s target=%.3f" % [
		str(inherited_chair_world_scale),
		str(chair_scale_compensation),
		COMPUTER_CHAIR_VISUAL_TARGET_WORLD_SCALE
	])

	# Raise the chair as a rigid assembly rather than stretching its geometry.
	# The merged GLB's chair vertices live under Desk/ImportedDeskChairSet, while
	# seat/back/leg collision nodes live under the sibling DeskChair body. Convert
	# the visual lift into the chair body's local space so both tracks stay aligned.
	desk.position.y = BEDROOM_FLOOR_TOP_Y
	chair.position.x = desk.position.x - 0.13
	var desk_global_scale_y := desk.global_transform.basis.get_scale().y
	var chair_parent := chair.get_parent() as Node3D
	var chair_parent_global_scale_y := chair_parent.global_transform.basis.get_scale().y if chair_parent != null else 1.0
	computer_chair_ground_correction_source = float(imported_set.get_meta("chair_region_ground_offset", 0.0))
	var chair_world_lift := computer_chair_ground_correction_source * DESK_CHAIR_SET_SCALE.y * desk_global_scale_y
	# The chair body's origin is expressed in its parent's coordinates. Do not
	# divide by the chair's own scale: that scales its children, not its origin.
	chair.position.y = BEDROOM_FLOOR_TOP_Y + chair_world_lift / maxf(absf(chair_parent_global_scale_y), 0.001)
	# The chair body rises with the cushion, but its four leg colliders must
	# extend back down to the floor just like the selectively stretched GLB legs.
	var chair_global_scale_y := maxf(absf(chair.global_transform.basis.get_scale().y), 0.001)
	var leg_collider_drop := chair_world_lift / chair_global_scale_y
	for leg_path in ["LegFrontLeftCollision", "LegFrontRightCollision", "LegRearLeftCollision", "LegRearRightCollision"]:
		var leg_collision := chair.get_node_or_null(leg_path) as CollisionShape3D
		if leg_collision != null:
			leg_collision.position.y -= leg_collider_drop
	seat_marker.position.y = 0.547

	# Keep the seat/back colliders aligned with the raised cushion; leg colliders
	# are separately lowered above so their feet remain in contact with the floor.
	var seat_collision := chair.get_node_or_null("SeatCollision") as CollisionShape3D
	if seat_collision != null and seat_collision.shape is BoxShape3D:
		seat_collision.position.y = 0.547
		var fitted_seat_shape := (seat_collision.shape as BoxShape3D).duplicate() as BoxShape3D
		fitted_seat_shape.size.y = 0.13
		seat_collision.shape = fitted_seat_shape

	# The imported GLB is now the only chair render. Keep the hidden Seat mesh as
	# a height marker for the sit animation, but remove every old procedural chair
	# visual so a stationary seat/back/leg assembly cannot ghost through the tween.
	chair.visible = false
	var legacy_chair_visuals_removed := _remove_legacy_chair_visuals(chair, seat_marker)
	chair.set_meta("legacy_visual_meshes_removed", legacy_chair_visuals_removed)
	var remaining_legacy_chair_visuals := chair.find_children("*", "VisualInstance3D", true, false)
	if not remaining_legacy_chair_visuals.is_empty():
		push_error("Legacy chair visual purge left %d renderable nodes; refusing to start with a duplicate chair." % remaining_legacy_chair_visuals.size())
		return
	var verified_seat_anchor := chair.get_node_or_null("Seat") as Marker3D
	if verified_seat_anchor == null or not bool(verified_seat_anchor.get_meta("non_visual_seat_anchor", false)):
		push_error("Chair sit anchor must be a non-rendering Marker3D before the imported chair can be animated.")
		return
	chair.set_meta("legacy_visual_instances_remaining", 0)

	# Replace the legacy desk furniture meshes. Preserve the nested computer
	# monitor, keyboard and all interaction/physics nodes.
	for desk_visual_name in ["Top", "LegFrontLeft", "LegFrontRight", "LegBackLeft", "LegBackRight", "DeskDrawerLeft", "DeskDrawerRight", "DrawerHandleLeft", "DrawerHandleRight", "DeskDrawerEscutcheonLeft", "DeskDrawerEscutcheonRight"]:
		var desk_visual := desk.get_node_or_null(desk_visual_name) as MeshInstance3D
		if desk_visual != null:
			desk_visual.visible = false

	# Use one motion root for both the chair body/colliders and the isolated
	# chair-only GLB visual. They retain their relative transforms and move as a
	# single rigid assembly, eliminating independent-tween drift and twitching.
	computer_chair = chair
	# Align the transformed chair centre, not the unsplit desktop root. This
	# keeps the visual centred over the collision body after scale compensation.
	var chair_region_center_source: Vector3 = imported_set.get_meta("chair_region_center_source", Vector3.ZERO)
	var chair_region_center_world := computer_chair_visual.to_global(chair_region_center_source)
	var chair_visual_alignment := Vector3(
		chair.global_position.x - chair_region_center_world.x,
		0.0,
		chair.global_position.z - chair_region_center_world.z
	)
	computer_chair_visual.global_position += chair_visual_alignment
	imported_set.set_meta("chair_visual_horizontal_alignment", chair_visual_alignment)
	print("Chair visual aligned to collision body: horizontal correction=%s" % str(chair_visual_alignment))
	var furniture_root := get_node_or_null("BedroomFurniture") as Node3D
	if furniture_root == null:
		push_error("BedroomFurniture root is missing; cannot create the chair motion assembly.")
		return
	var chair_origin_global := chair.global_position
	computer_chair_motion_root = Node3D.new()
	computer_chair_motion_root.name = "ComputerChairMotionRoot"
	furniture_root.add_child(computer_chair_motion_root)
	computer_chair_motion_root.global_transform = Transform3D(Basis.IDENTITY, chair_origin_global)
	chair.reparent(computer_chair_motion_root, true)
	computer_chair_visual.reparent(computer_chair_motion_root, true)

	var desk_outward := desk.global_transform.basis.z.normalized()
	if desk_outward.length_squared() < 0.001:
		desk_outward = Vector3.BACK
	var stow_world_delta := -desk_outward * COMPUTER_CHAIR_STOW_DISTANCE
	computer_chair_pulled_position = computer_chair_motion_root.global_position
	computer_chair_stowed_position = computer_chair_pulled_position + stow_world_delta
	computer_chair_visual_pulled_position = computer_chair_visual.position
	computer_chair_visual_stowed_position = computer_chair_visual.position
	computer_chair_motion_root.global_position = computer_chair_stowed_position
	computer_chair_is_pulled = false
	computer_chair_motion_active = false
	print("Desk chair rigid motion root ready: stowed=%s pulled=%s visual_split_triangles=%d" % [
		str(computer_chair_stowed_position),
		str(computer_chair_pulled_position),
		int(imported_set.get_meta("chair_region_triangle_count", 0))
	])


func _remove_legacy_chair_visuals(
	chair_body: StaticBody3D,
	retained_seat_marker: Marker3D
) -> int:
	if chair_body == null:
		return 0
	var removed_count := 0
	var legacy_visual_nodes := chair_body.find_children("*", "VisualInstance3D", true, false)
	for legacy_visual_node in legacy_visual_nodes:
		var legacy_visual := legacy_visual_node as VisualInstance3D
		if legacy_visual == null or not is_instance_valid(legacy_visual):
			continue
		legacy_visual.free()
		removed_count += 1
	if retained_seat_marker != null and is_instance_valid(retained_seat_marker):
		retained_seat_marker.set_meta("non_visual_seat_anchor", true)
	return removed_count


# Collect the imported mesh bounds in the GLB scene-root coordinate space.
# This lets optional furniture assets fit the existing visual footprint without
# hard-coding a source-export scale that may change when the model is re-exported.
func _get_imported_scene_bounds(root: Node3D) -> AABB:
	var mesh_nodes: Array[Node] = []
	if root is MeshInstance3D:
		mesh_nodes.append(root)
	mesh_nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))

	var has_bounds := false
	var combined_bounds := AABB()
	for candidate in mesh_nodes:
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var local_bounds := mesh_instance.get_aabb()
		if local_bounds.size.length_squared() <= 0.000001:
			continue

		var transform_chain: Array[Node3D] = []
		var cursor: Node3D = mesh_instance
		while cursor != null:
			transform_chain.push_front(cursor)
			if cursor == root:
				break
			cursor = cursor.get_parent() as Node3D
		if transform_chain.is_empty() or transform_chain[0] != root:
			continue

		var root_relative_transform := Transform3D.IDENTITY
		for part in transform_chain:
			root_relative_transform = root_relative_transform * part.transform
		for corner_index in range(8):
			var point := root_relative_transform * local_bounds.get_endpoint(corner_index)
			if not has_bounds:
				combined_bounds = AABB(point, Vector3.ZERO)
				has_bounds = true
			else:
				combined_bounds = combined_bounds.expand(point)

	return combined_bounds if has_bounds else AABB()


func _get_global_mesh_bounds(root: Node3D) -> AABB:
	var has_bounds := false
	var combined_bounds := AABB()
	var mesh_nodes: Array[Node] = []
	if root is MeshInstance3D:
		mesh_nodes.append(root)
	mesh_nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for candidate in mesh_nodes:
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var local_bounds := mesh_instance.get_aabb()
		for corner_index in range(8):
			var point := mesh_instance.global_transform * local_bounds.get_endpoint(corner_index)
			if not has_bounds:
				combined_bounds = AABB(point, Vector3.ZERO)
				has_bounds = true
			else:
				combined_bounds = combined_bounds.expand(point)
	return combined_bounds if has_bounds else AABB()


# Fit an imported model inside its measured furniture envelope. Proportional
# uniform scaling is the default; a specifically measured asset may request
# per-axis fitting when its source aspect ratio does not match its host opening.
# The imported root's native orientation/materials remain untouched.
func _attach_fitted_imported_scene(
	parent: Node3D,
	imported_root: Node3D,
	target_size: Vector3,
	wrapper_name: String,
	preserve_proportions: bool = true,
	preserve_xy_proportions: bool = false
) -> Node3D:
	var source_bounds := _get_imported_scene_bounds(imported_root)
	if (
		source_bounds.size.x <= 0.001
		or source_bounds.size.y <= 0.001
		or target_size.x <= 0.001
		or target_size.y <= 0.001
		or target_size.z <= 0.001
	):
		return null

	var fit_x := target_size.x / source_bounds.size.x
	var fit_y := target_size.y / source_bounds.size.y
	var fit_z := INF
	if source_bounds.size.z > 0.001:
		fit_z = target_size.z / source_bounds.size.z
	var uniform_scale := minf(fit_x, minf(fit_y, fit_z))
	if uniform_scale <= 0.000001:
		return null

	var fitted_scale := Vector3.ONE * uniform_scale
	if preserve_xy_proportions:
		# Window frames must retain their authored width/height ratio. Depth is
		# a separate wall-clearance dimension and may be fitted independently.
		var xy_scale := minf(fit_x, fit_y)
		var depth_scale := target_size.z / source_bounds.size.z if source_bounds.size.z > 0.001 else xy_scale
		fitted_scale = Vector3(xy_scale, xy_scale, depth_scale)
	elif not preserve_proportions:
		var axis_fit_z := target_size.z / source_bounds.size.z if source_bounds.size.z > 0.001 else uniform_scale
		fitted_scale = Vector3(fit_x, fit_y, axis_fit_z)
	if fitted_scale.x <= 0.000001 or fitted_scale.y <= 0.000001 or fitted_scale.z <= 0.000001:
		return null

	var source_center := source_bounds.position + source_bounds.size * 0.5
	var fit_wrapper := Node3D.new()
	fit_wrapper.name = wrapper_name
	fit_wrapper.scale = fitted_scale
	fit_wrapper.position = -source_center * fitted_scale
	parent.add_child(fit_wrapper)
	fit_wrapper.add_child(imported_root)

	print("%s source bounds=%s, fitted scale=%s, target envelope=%s, preserve proportions=%s" % [
		wrapper_name,
		str(source_bounds.size),
		str(fitted_scale),
		str(target_size),
		str(preserve_proportions)
	])
	return fit_wrapper


func _set_mesh_visibility_recursive_except(node: Node, is_visible: bool, preserved_subtree: Node) -> void:
	if node == preserved_subtree:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).visible = is_visible
	for child in node.get_children():
		_set_mesh_visibility_recursive_except(child, is_visible, preserved_subtree)


func _set_mesh_visibility_recursive_except_many(node: Node, is_visible: bool, preserved_subtrees: Array) -> void:
	if preserved_subtrees.has(node):
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).visible = is_visible
	for child in node.get_children():
		_set_mesh_visibility_recursive_except_many(child, is_visible, preserved_subtrees)


func _should_use_mobile_asset_budget() -> bool:
	return force_mobile_asset_budget_for_tests or OS.has_feature("web") or OS.has_feature("mobile")


func _setup_imported_full_length_mirror_visual() -> void:
	# Disable the obsolete placeholder first. Keep the mirror root, interaction
	# area and reflection probe; only the visual meshes are replaced.
	var mirror_root := get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	var legacy_frame := get_node_or_null("BedroomFurniture/FullLengthMirror/Frame") as MeshInstance3D
	var legacy_glass := get_node_or_null("BedroomFurniture/FullLengthMirror/Glass") as MeshInstance3D
	if mirror_root == null or legacy_frame == null or legacy_glass == null:
		push_error("Optimized mirror integration requires the original mirror root, frame and glass nodes.")
		return
	# Keep the original mirror visible until the replacement has passed every
	# load/budget/geometry check. A mobile-budget rejection must never leave a
	# blank wall where the mirror used to be.
	if _should_use_mobile_asset_budget() and 191950 > MOBILE_MIRROR_TRIANGLE_BUDGET:
		push_warning("Optimized mirror exceeds the mobile mirror ceiling; keeping the original mirror visible.")
		return
	if not ResourceLoader.exists(FULL_LENGTH_MIRROR_MODEL_PATH):
		push_error("Required optimized full-length mirror model is missing: " + FULL_LENGTH_MIRROR_MODEL_PATH)
		return
	var mirror_scene := load(FULL_LENGTH_MIRROR_MODEL_PATH) as PackedScene
	if mirror_scene == null:
		push_error("Optimized full-length mirror could not be loaded; original mirror visuals remain visible.")
		return
	var imported_mirror := mirror_scene.instantiate() as Node3D
	if imported_mirror == null:
		push_error("Optimized full-length mirror has no Node3D root; obsolete mirror visuals remain disabled.")
		return
	var ornate_frame := imported_mirror.find_child("OrnateFrame", true, false) as MeshInstance3D
	var mirror_surface := imported_mirror.find_child("MirrorGlassSurface", true, false) as MeshInstance3D
	if ornate_frame == null or ornate_frame.mesh == null:
		imported_mirror.free()
		push_error("Optimized mirror has no valid OrnateFrame mesh; original mirror visuals remain visible.")
		return
	var source_bounds := _get_imported_scene_bounds(imported_mirror)
	if source_bounds.size.y <= 0.1 or source_bounds.size.x <= 0.1:
		imported_mirror.free()
		push_error("Optimized mirror has invalid mesh bounds; obsolete mirror visuals remain disabled.")
		return
	var source_mirror_material := legacy_glass.material_override as StandardMaterial3D
	if source_mirror_material == null:
		imported_mirror.free()
		push_error("Original mirror surface material is missing; obsolete mirror visuals remain disabled.")
		return
	var fitted_mirror_material := source_mirror_material.duplicate() as StandardMaterial3D
	if fitted_mirror_material == null:
		imported_mirror.free()
		push_error("Mirror surface material could not be duplicated; original mirror visuals remain visible.")
		return

	# Some supplied mirror GLBs contain only the ornate frame. In that case,
	# generate a shallow glass pane from the measured frame envelope instead of
	# rejecting the complete model and reverting to the old placeholder frame.
	if mirror_surface == null or mirror_surface.mesh == null:
		var generated_glass_mesh := BoxMesh.new()
		var glass_depth := maxf(0.008, minf(0.025, source_bounds.size.z * 0.08))
		generated_glass_mesh.size = Vector3(
			source_bounds.size.x * 0.84,
			source_bounds.size.y * 0.92,
			glass_depth
		)
		mirror_surface = MeshInstance3D.new()
		mirror_surface.name = "GeneratedMirrorGlassSurface"
		mirror_surface.mesh = generated_glass_mesh
		mirror_surface.position = Vector3(
			source_bounds.position.x + source_bounds.size.x * 0.5,
			source_bounds.position.y + source_bounds.size.y * 0.5,
			source_bounds.position.z + source_bounds.size.z - glass_depth * 0.75
		)
		imported_mirror.add_child(mirror_surface)

	# Fit by height without stretching the ornate frame. Center the source bounds
	# while preserving its local +Z mirror-facing direction.
	var uniform_scale := FULL_LENGTH_MIRROR_TARGET_HEIGHT / source_bounds.size.y
	var source_center := source_bounds.position + source_bounds.size * 0.5
	var fit_wrapper := Node3D.new()
	fit_wrapper.name = "OptimizedMirrorFit"
	fit_wrapper.scale = Vector3.ONE * uniform_scale
	fit_wrapper.position = -source_center * uniform_scale
	imported_mirror.name = "OptimizedFullLengthMirrorModel"
	mirror_root.add_child(fit_wrapper)
	fit_wrapper.add_child(imported_mirror)

	# Only retire the placeholder after the imported replacement is complete.
	legacy_frame.visible = false
	legacy_glass.visible = false
	# The pane's +Z normal faces into the room after the mirror's existing
	# -90 degree Y rotation. Layer 2 is sampled by BedroomReflectionProbe.
	mirror_surface.material_override = fitted_mirror_material
	mirror_surface.layers = 2
	mirror_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	legacy_frame.visible = false
	legacy_glass.visible = false

	print("Optimized full-length mirror loaded: source bounds=%s, uniform scale=%.4f, frame triangles=%d, mirror triangles=%d, generated_glass=%s" % [
		str(source_bounds.size),
		uniform_scale,
		ornate_frame.mesh.get_faces().size() / 3,
		mirror_surface.mesh.get_faces().size() / 3,
		str(mirror_surface.name == "GeneratedMirrorGlassSurface")
	])


func _bake_imported_mesh_to_root_space(
	source_mesh: ArrayMesh,
	source_instance: MeshInstance3D,
	imported_root: Node3D
) -> ArrayMesh:
	if source_mesh == null or source_instance == null or imported_root == null:
		return source_mesh

	var transform_chain: Array[Node3D] = []
	var cursor: Node3D = source_instance
	while cursor != null:
		transform_chain.push_front(cursor)
		if cursor == imported_root:
			break
		cursor = cursor.get_parent() as Node3D
	if transform_chain.is_empty() or transform_chain[0] != imported_root:
		push_error("Wardrobe mesh is not a descendant of its imported GLB root.")
		return source_mesh.duplicate() as ArrayMesh

	var root_relative_transform := Transform3D.IDENTITY
	for part in transform_chain:
		root_relative_transform = root_relative_transform * part.transform
	if root_relative_transform.is_equal_approx(Transform3D.IDENTITY):
		return source_mesh.duplicate() as ArrayMesh

	var normal_transform := root_relative_transform.basis.inverse().transposed()
	var tangent_handedness := -1.0 if root_relative_transform.basis.determinant() < 0.0 else 1.0
	var baked_mesh := ArrayMesh.new()
	for surface_index in range(source_mesh.get_surface_count()):
		var arrays: Array = source_mesh.surface_get_arrays(surface_index).duplicate()
		if arrays.size() > Mesh.ARRAY_VERTEX and typeof(arrays[Mesh.ARRAY_VERTEX]) == TYPE_PACKED_VECTOR3_ARRAY:
			var source_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var baked_vertices := PackedVector3Array()
			baked_vertices.resize(source_vertices.size())
			for vertex_index in range(source_vertices.size()):
				baked_vertices[vertex_index] = root_relative_transform * source_vertices[vertex_index]
			arrays[Mesh.ARRAY_VERTEX] = baked_vertices

		if arrays.size() > Mesh.ARRAY_NORMAL and typeof(arrays[Mesh.ARRAY_NORMAL]) == TYPE_PACKED_VECTOR3_ARRAY:
			var source_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var baked_normals := PackedVector3Array()
			baked_normals.resize(source_normals.size())
			for normal_index in range(source_normals.size()):
				baked_normals[normal_index] = (normal_transform * source_normals[normal_index]).normalized()
			arrays[Mesh.ARRAY_NORMAL] = baked_normals

		if arrays.size() > Mesh.ARRAY_TANGENT and typeof(arrays[Mesh.ARRAY_TANGENT]) == TYPE_PACKED_FLOAT32_ARRAY:
			var source_tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			if source_tangents.size() % 4 == 0:
				var baked_tangents := PackedFloat32Array()
				baked_tangents.resize(source_tangents.size())
				for tangent_index in range(int(source_tangents.size() / 4)):
					var offset := tangent_index * 4
					var tangent := Vector3(
						source_tangents[offset],
						source_tangents[offset + 1],
						source_tangents[offset + 2]
					)
					var baked_tangent := (root_relative_transform.basis * tangent).normalized()
					baked_tangents[offset] = baked_tangent.x
					baked_tangents[offset + 1] = baked_tangent.y
					baked_tangents[offset + 2] = baked_tangent.z
					baked_tangents[offset + 3] = source_tangents[offset + 3] * tangent_handedness
				arrays[Mesh.ARRAY_TANGENT] = baked_tangents

		baked_mesh.add_surface_from_arrays(source_mesh.surface_get_primitive_type(surface_index), arrays)
		var surface_material := source_mesh.surface_get_material(surface_index)
		if surface_material == null:
			surface_material = source_instance.get_active_material(surface_index)
		if baked_mesh.get_surface_count() > surface_index and surface_material != null:
			baked_mesh.surface_set_material(surface_index, surface_material)

	return baked_mesh


func _activate_animated_wardrobe_fallback(wardrobe: StaticBody3D, reason: String) -> void:
	# If the imported rig fails after being attached, retire it and restore the
	# scene-authored door leaves before building the articulated fallback.
	push_warning("Using articulated wardrobe fallback: " + reason)
	if wardrobe_imported_closed_model != null and is_instance_valid(wardrobe_imported_closed_model):
		wardrobe_imported_closed_model.visible = false
		wardrobe_imported_closed_model.queue_free()
	wardrobe_imported_closed_model = null
	wardrobe_left_door_pivot = null
	wardrobe_right_door_pivot = null
	for child in wardrobe.get_children():
		if child is MeshInstance3D:
			var mesh_child := child as MeshInstance3D
			var child_name := str(mesh_child.name)
			if (
				child_name.begins_with("WardrobeDoor")
				or child_name.begins_with("WardrobeHandle")
				or child_name == "WardrobeTopTrim"
			):
				mesh_child.visible = true
	_setup_animated_wardrobe_cabinet(wardrobe)


func _find_wardrobe_meshes(root: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if root == null:
		return meshes
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		meshes.append(root as MeshInstance3D)
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			meshes.append(mesh_instance)
	return meshes


func _wardrobe_node_mesh_bounds_in_model(model_root: Node3D, mesh_root: Node) -> AABB:
	var combined := AABB()
	var has_bounds := false
	for mesh_instance in _find_wardrobe_meshes(mesh_root):
		var mesh_bounds := _wardrobe_mesh_bounds_in_model(model_root, mesh_instance)
		if not has_bounds:
			combined = mesh_bounds
			has_bounds = true
		else:
			combined = combined.merge(mesh_bounds)
	return combined if has_bounds else AABB()


func _find_named_glb_node(root: Node, node_name: String) -> Node:
	if root.name == node_name:
		return root
	return root.find_child(node_name, true, false)


func _find_named_glb_mesh(root: Node, node_name: String, mesh_name: String) -> MeshInstance3D:
	var named_node := _find_named_glb_node(root, node_name)
	if named_node is MeshInstance3D:
		return named_node as MeshInstance3D
	if named_node != null:
		for candidate in named_node.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := candidate as MeshInstance3D
			if mesh_instance != null and mesh_instance.mesh != null:
				return mesh_instance
	var named_mesh := _find_named_glb_node(root, mesh_name)
	if named_mesh is MeshInstance3D:
		return named_mesh as MeshInstance3D
	return null


func _wardrobe_transform_in_model(model_root: Node3D, node: Node3D) -> Transform3D:
	# Compose every imported glTF parent transform into one model-root space.
	var result := Transform3D.IDENTITY
	var cursor: Node = node
	while cursor != model_root:
		var cursor_3d := cursor as Node3D
		if cursor_3d == null:
			return Transform3D.IDENTITY
		result = cursor_3d.transform * result
		cursor = cursor_3d.get_parent()
		if cursor == null:
			return Transform3D.IDENTITY
	return result


func _wardrobe_mesh_bounds_in_model(model_root: Node3D, mesh_instance: MeshInstance3D) -> AABB:
	if mesh_instance == null or mesh_instance.mesh == null:
		return AABB()
	var mesh_transform := _wardrobe_transform_in_model(model_root, mesh_instance)
	var local_bounds := mesh_instance.get_aabb()
	var combined := AABB()
	var has_bounds := false
	for corner_index in range(8):
		var point := mesh_transform * local_bounds.get_endpoint(corner_index)
		if not has_bounds:
			combined = AABB(point, Vector3.ZERO)
			has_bounds = true
		else:
			combined = combined.expand(point)
	return combined if has_bounds else AABB()


func _wardrobe_mesh_bounds_in_world(mesh_instance: MeshInstance3D) -> AABB:
	if mesh_instance == null or mesh_instance.mesh == null:
		return AABB()
	var local_bounds := mesh_instance.get_aabb()
	var world_bounds := AABB()
	var has_bounds := false
	for corner_index in range(8):
		var point := mesh_instance.global_transform * local_bounds.get_endpoint(corner_index)
		if not has_bounds:
			world_bounds = AABB(point, Vector3.ZERO)
			has_bounds = true
		else:
			world_bounds = world_bounds.expand(point)
	return world_bounds if has_bounds else AABB()


func _wardrobe_node_bounds_in_world(root: Node) -> AABB:
	if root == null:
		return AABB()
	var combined := AABB()
	var has_bounds := false
	var meshes: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		meshes.append(root as MeshInstance3D)
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			meshes.append(mesh_instance)
	for mesh_instance in meshes:
		var bounds := _wardrobe_mesh_bounds_in_world(mesh_instance)
		if bounds.size.length_squared() <= 0.000001:
			continue
		if not has_bounds:
			combined = bounds
			has_bounds = true
		else:
			combined = combined.merge(bounds)
	return combined if has_bounds else AABB()


func _fit_wardrobe_doors_to_carcass(
	model_root: Node3D,
	carcass_bounds: AABB,
	left_pivot: Node3D,
	right_pivot: Node3D,
	world_y_scale: float
) -> bool:
	# Fitting deltas are measured in model-root space. Keep both hinges directly
	# under that root so local offsets cannot be misinterpreted through a parent.
	if left_pivot == null or right_pivot == null or left_pivot.get_parent() != model_root or right_pivot.get_parent() != model_root:
		push_error("Wardrobe door hinges must be direct children of the imported model root.")
		return false
	var left_leaf := left_pivot.get_node_or_null("WardrobeDoorLeft") as MeshInstance3D
	var right_leaf := right_pivot.get_node_or_null("WardrobeDoorRight") as MeshInstance3D
	if carcass_bounds.size.length_squared() <= 0.0001 or left_leaf == null or right_leaf == null:
		return false
	var left_bounds := _wardrobe_mesh_bounds_in_model(model_root, left_leaf)
	var right_bounds := _wardrobe_mesh_bounds_in_model(model_root, right_leaf)
	if carcass_bounds.size.length_squared() <= 0.0001 or left_bounds.size.x <= 0.01 or right_bounds.size.x <= 0.01:
		push_error("Wardrobe closed-fit alignment received empty carcass or door bounds.")
		return false
	# Width fitting scales each leaf along its local X axis. That operation is
	# valid in model space only when the imported leaf X axes are parallel to
	# the wardrobe root X axis; reject rotated/skewed source transforms rather
	# than silently creating a door whose measured width cannot be corrected.
	var left_transform_in_model := _wardrobe_transform_in_model(model_root, left_leaf)
	var right_transform_in_model := _wardrobe_transform_in_model(model_root, right_leaf)
	var left_axis_x := left_transform_in_model.basis.x.normalized()
	var right_axis_x := right_transform_in_model.basis.x.normalized()
	var left_axis_y := left_transform_in_model.basis.y.normalized()
	var right_axis_y := right_transform_in_model.basis.y.normalized()
	if absf(absf(left_axis_x.dot(Vector3.RIGHT)) - 1.0) > 0.001 or absf(absf(right_axis_x.dot(Vector3.RIGHT)) - 1.0) > 0.001:
		push_error("Wardrobe door model-space X axes must be parallel to model-root X before width fitting.")
		return false
	if absf(absf(left_axis_y.dot(Vector3.UP)) - 1.0) > 0.001 or absf(absf(right_axis_y.dot(Vector3.UP)) - 1.0) > 0.001:
		push_error("Wardrobe door model-space Y axes must be parallel to model-root Y before height fitting.")
		return false

	# The source leaves are narrower than the carcass. Fit each complete leaf
	# to one half of the carcass before closing the centre seam; the old code
	# only closed the seam and left a 27.5 mm uncovered strip on each outer side.
	var target_seam_gap := -0.012
	var target_leaf_width := (carcass_bounds.size.x - target_seam_gap) * 0.5
	var left_width_ratio := target_leaf_width / left_bounds.size.x
	var right_width_ratio := target_leaf_width / right_bounds.size.x
	if left_width_ratio < 0.85 or left_width_ratio > 1.20 or right_width_ratio < 0.85 or right_width_ratio > 1.20:
		push_error("Wardrobe door width correction is outside safe bounds: %.3f / %.3f" % [left_width_ratio, right_width_ratio])
		return false

	left_leaf.scale.x *= left_width_ratio
	right_leaf.scale.x *= right_width_ratio

	# Explicitly shorten both leaves to the target proportion of the measured carcass.
	# This fixes the over-tall panels while retaining the cabinet width and centre seam.
	var target_leaf_height := carcass_bounds.size.y * WARDROBE_DOOR_HEIGHT_RATIO
	var left_height_ratio := target_leaf_height / left_bounds.size.y
	var right_height_ratio := target_leaf_height / right_bounds.size.y
	if left_height_ratio < 0.55 or left_height_ratio > 1.20 or right_height_ratio < 0.55 or right_height_ratio > 1.20:
		push_error("Wardrobe door height correction is outside safe bounds: %.3f / %.3f" % [left_height_ratio, right_height_ratio])
		return false
	left_leaf.scale.y *= left_height_ratio
	right_leaf.scale.y *= right_height_ratio

	# Move the scaled leaves by their measured model-space outer edges. This
	# keeps both doors centred on the carcass even when imported pivots differ.
	var scaled_left := _wardrobe_mesh_bounds_in_model(model_root, left_leaf)
	var scaled_right := _wardrobe_mesh_bounds_in_model(model_root, right_leaf)
	var left_model_delta := Vector3(carcass_bounds.position.x - scaled_left.position.x, 0.0, 0.0)
	var right_model_delta := Vector3(carcass_bounds.end.x - scaled_right.end.x, 0.0, 0.0)
	left_leaf.position += left_pivot.transform.basis.inverse() * left_model_delta
	right_leaf.position += right_pivot.transform.basis.inverse() * right_model_delta

	# Positive Z is the cabinet front. Recess the complete door panel 80 mm
	# behind the carcass front plane so it reads as part of the cabinet body.
	var fitted_left := _wardrobe_mesh_bounds_in_model(model_root, left_leaf)
	var fitted_right := _wardrobe_mesh_bounds_in_model(model_root, right_leaf)
	var target_door_back_z_left := carcass_bounds.end.z - fitted_left.size.z - 0.080
	var target_door_back_z_right := carcass_bounds.end.z - fitted_right.size.z - 0.080
	left_leaf.position += left_pivot.transform.basis.inverse() * Vector3(0.0, 0.0, target_door_back_z_left - fitted_left.position.z)
	right_leaf.position += right_pivot.transform.basis.inverse() * Vector3(0.0, 0.0, target_door_back_z_right - fitted_right.position.z)

	# Put the hinge axes on the carcass outer edges. Preserve each leaf's
	# current model-space pose while moving its pivot, so the closed silhouette
	# stays fixed but the door now swings from the true cabinet edge.
	var old_left_pivot_position := left_pivot.position
	var old_right_pivot_position := right_pivot.position
	left_pivot.position.x = carcass_bounds.position.x
	right_pivot.position.x = carcass_bounds.end.x
	left_leaf.position += left_pivot.transform.basis.inverse() * (old_left_pivot_position - left_pivot.position)
	right_leaf.position += right_pivot.transform.basis.inverse() * (old_right_pivot_position - right_pivot.position)

	# Convert the requested 60 mm in-room lower reveal back into model-root
	# units using the final inherited Y scale. The same world-space target is
	# checked again after parenting, so non-unit root/furniture scales stay correct.
	var target_bottom_reveal_model := 0.06 / maxf(world_y_scale, 0.001)
	var target_door_bottom_y := carcass_bounds.position.y + target_bottom_reveal_model
	var prefit_left_vertical := _wardrobe_mesh_bounds_in_model(model_root, left_leaf)
	var prefit_right_vertical := _wardrobe_mesh_bounds_in_model(model_root, right_leaf)
	left_pivot.position.y += target_door_bottom_y - prefit_left_vertical.position.y
	right_pivot.position.y += target_door_bottom_y - prefit_right_vertical.position.y

	# Refit the moving collision boxes after scaling/repositioning the visual
	# leaves. Their transforms inherit the leaf scale so the collider follows
	# the complete animated panel rather than the narrower source mesh.
	for leaf in [left_leaf, right_leaf]:
		var collision := leaf.get_parent().get_node_or_null("DoorLeafCollision") as CollisionShape3D
		if collision == null or not (collision.shape is BoxShape3D):
			push_error("Wardrobe door %s is missing its fitted moving BoxShape3D collider." % leaf.name)
			return false
		var leaf_bounds: AABB = leaf.get_aabb()
		if leaf_bounds.size.x <= 0.04 or leaf_bounds.size.y <= 0.04 or leaf_bounds.size.z <= 0.035:
			push_error("Wardrobe door %s has invalid bounds for collision fitting: %s" % [leaf.name, leaf_bounds])
			return false
		var fitted_leaf_shape := collision.shape as BoxShape3D
		fitted_leaf_shape.size = leaf_bounds.size
		collision.transform = leaf.transform * Transform3D(Basis.IDENTITY, leaf_bounds.get_center())

	var fitted_left_bounds := _wardrobe_mesh_bounds_in_model(model_root, left_leaf)
	var fitted_right_bounds := _wardrobe_mesh_bounds_in_model(model_root, right_leaf)
	var fitted_gap := fitted_right_bounds.position.x - fitted_left_bounds.end.x
	var left_outer_gap := fitted_left_bounds.position.x - carcass_bounds.position.x
	var right_outer_gap := carcass_bounds.end.x - fitted_right_bounds.end.x
	var left_bottom_reveal := fitted_left_bounds.position.y - carcass_bounds.position.y
	var right_bottom_reveal := fitted_right_bounds.position.y - carcass_bounds.position.y
	var left_top_reveal := carcass_bounds.end.y - fitted_left_bounds.end.y
	var right_top_reveal := carcass_bounds.end.y - fitted_right_bounds.end.y
	var expected_top_reveal := carcass_bounds.size.y - target_bottom_reveal_model - target_leaf_height
	# Require the complete door panel to sit 80 mm behind the carcass front.
	var fitted_front_alignment_left := fitted_left_bounds.end.z - carcass_bounds.end.z
	var fitted_front_alignment_right := fitted_right_bounds.end.z - carcass_bounds.end.z
	print("Wardrobe fit: seam=%.4f outer_gaps=%.4f/%.4f vertical_reveals bottom=%.4f/%.4f top=%.4f/%.4f front_alignment=%.4f/%.4f scale=%.4f/%.4f" % [
		fitted_gap, left_outer_gap, right_outer_gap,
		left_bottom_reveal, right_bottom_reveal, left_top_reveal, right_top_reveal,
		fitted_front_alignment_left, fitted_front_alignment_right,
		left_width_ratio, right_width_ratio
	])
	return (
		absf(fitted_gap - target_seam_gap) <= 0.0015
		and absf(left_outer_gap) <= 0.0015
		and absf(right_outer_gap) <= 0.0015
		and absf(left_bottom_reveal - target_bottom_reveal_model) <= 0.0015
		and absf(right_bottom_reveal - target_bottom_reveal_model) <= 0.0015
		and absf(left_top_reveal - right_top_reveal) <= 0.0015
		and absf(left_top_reveal - expected_top_reveal) <= 0.002
		and absf(right_top_reveal - expected_top_reveal) <= 0.002
		and left_top_reveal > 0.08
		and absf(fitted_front_alignment_left + 0.080) <= 0.0015
		and absf(fitted_front_alignment_right + 0.080) <= 0.0015
	)

func _replace_native_wardrobe_hinge(
	model_root: Node3D,
	source_node_name: String,
	source_mesh_name: String,
	pivot_node_name: String,
	leaf_node_name: String
) -> Node3D:
	var hinge_source := _find_named_glb_node(model_root, source_node_name) as Node3D
	var source := _find_named_glb_mesh(model_root, source_node_name, source_mesh_name)
	if hinge_source == null or source == null or source.mesh == null or source.mesh.get_surface_count() <= 0:
		return null
	if hinge_source.get_parent() == null:
		return null

	# The authored pivot nodes in this GLB are both at the model origin.
	# Measure each complete door mesh after applying its entire imported
	# Node3D parent chain, then derive the hinge from the outer vertical edge.
	var hinge_transform_in_model := _wardrobe_transform_in_model(model_root, hinge_source)
	var mesh_transform_in_model := _wardrobe_transform_in_model(model_root, source)
	if hinge_transform_in_model == Transform3D.IDENTITY and hinge_source != model_root:
		# Identity can be legitimate, so only reject a detached node below.
		var ancestor: Node = hinge_source
		while ancestor != model_root and ancestor != null:
			ancestor = ancestor.get_parent()
		if ancestor == null:
			return null
	var source_mesh := source.mesh
	var source_bounds := source.get_aabb()
	var bounds_in_model := AABB()
	var has_bounds := false
	for corner_index in range(8):
		var model_corner := mesh_transform_in_model * source_bounds.get_endpoint(corner_index)
		if not has_bounds:
			bounds_in_model = AABB(model_corner, Vector3.ZERO)
			has_bounds = true
		else:
			bounds_in_model = bounds_in_model.expand(model_corner)
	if not has_bounds or bounds_in_model.size.x <= 0.01 or bounds_in_model.size.y <= 0.01:
		push_error("Wardrobe %s has invalid model-space bounds: %s" % [source_node_name, str(bounds_in_model)])
		return null

	var hinge_x := 0.0
	if source_node_name == "Door_Left_Pivot":
		# The imported left leaf occupies the negative-X half; hinge at its outer -X edge.
		hinge_x = bounds_in_model.position.x
	elif source_node_name == "Door_Right_Pivot":
		# The imported right leaf occupies the positive-X half; hinge at its outer +X edge.
		hinge_x = bounds_in_model.position.x + bounds_in_model.size.x
	else:
		return null
	var hinge_position_in_model := Vector3(
		hinge_x,
		bounds_in_model.position.y + bounds_in_model.size.y * 0.5,
		bounds_in_model.get_center().z
	)

	# Put both procedural hinges directly under the imported model root.
	# This avoids mixing transforms from the two separate GLB parent branches.
	# The controller animates local Y. Keep the procedural hinge aligned to
	# wardrobe-root axes instead of inheriting any authored glTF pivot rotation;
	# preserve the source mesh's complete pose in the child transform below.
	var pivot_transform_in_model := Transform3D(Basis.IDENTITY, hinge_position_in_model)
	var leaf_transform_under_pivot := pivot_transform_in_model.affine_inverse() * mesh_transform_in_model

	var source_material_override := source.material_override
	var surface_overrides: Array[Material] = []
	for surface_index in range(source_mesh.get_surface_count()):
		surface_overrides.append(source.get_surface_override_material(surface_index))

	var source_parent := hinge_source.get_parent()
	source_parent.remove_child(hinge_source)
	# Each animated leaf is a moving physics body. Keep transform ownership on
	# the Node3D/Tween side; sync_to_physics can restore the pre-fit physics pose
	# after the model is parented under BedroomFurniture's scaled transform.
	var pivot := AnimatableBody3D.new()
	pivot.name = pivot_node_name
	pivot.collision_layer = 1
	pivot.collision_mask = 0
	# Enable physics sync only after the fitted assembly enters the live scene tree.
	# Otherwise AnimatableBody3D may restore its pre-parenting physics pose.
	pivot.sync_to_physics = false
	model_root.add_child(pivot)
	pivot.transform = pivot_transform_in_model
	print("Wardrobe hinge stage=create %s local=%s (global transform deferred until scene-tree entry)" % [pivot_node_name, pivot.position])

	var leaf := MeshInstance3D.new()
	leaf.name = leaf_node_name
	leaf.mesh = source_mesh
	leaf.material_override = source_material_override
	leaf.transform = leaf_transform_under_pivot
	pivot.add_child(leaf)

	# Match a simple box collider to the actual imported leaf bounds. Parenting
	# it beneath the mesh preserves the complete imported leaf transform while
	# keeping the collider attached to the moving AnimatableBody3D hinge.
	var leaf_bounds := source_mesh.get_aabb()
	var leaf_shape := BoxShape3D.new()
	leaf_shape.size = Vector3(
		maxf(leaf_bounds.size.x, 0.04),
		maxf(leaf_bounds.size.y, 0.04),
		maxf(leaf_bounds.size.z, 0.035)
	)
	var leaf_collision := CollisionShape3D.new()
	leaf_collision.name = "DoorLeafCollision"
	leaf_collision.shape = leaf_shape
	leaf_collision.transform = leaf.transform * Transform3D(Basis.IDENTITY, leaf_bounds.get_center())
	pivot.add_child(leaf_collision)

	for surface_index in range(surface_overrides.size()):
		if surface_overrides[surface_index] != null:
			leaf.set_surface_override_material(surface_index, surface_overrides[surface_index])
	hinge_source.free()
	print("Wardrobe %s model-space bounds=%s hinge=%s" % [
		source_node_name, bounds_in_model, hinge_position_in_model
	])
	return pivot

func _setup_native_wardrobe_model(wardrobe: StaticBody3D) -> bool:
	if not ResourceLoader.exists(WARDROBE_MODEL_PATH):
		return false
	var wardrobe_scene := load(WARDROBE_MODEL_PATH) as PackedScene
	if wardrobe_scene == null:
		push_error("Operable wardrobe GLB could not be loaded: " + WARDROBE_MODEL_PATH)
		return false
	var imported_root := wardrobe_scene.instantiate() as Node3D
	if imported_root == null:
		push_error("Operable wardrobe GLB root is not Node3D.")
		return false

	# Resolve the source glTF transform nodes first, then locate their actual
	# MeshInstance3D descendants. Godot may import each glTF node as Node3D with
	# the rendered mesh nested below it.
	var body_node := imported_root.find_child("Wardrobe_Body", true, false)
	var body_meshes := _find_wardrobe_meshes(body_node)
	# The measured centre-gap correction is calibrated against one complete
	# carcass mesh. Applying it to only the first of several meshes would leave
	# the remaining body geometry untouched and could preserve a visible seam.
	if body_meshes.size() != 1:
		push_error("Operable wardrobe must contain exactly one complete Wardrobe_Body mesh for stable carcass bounds; found %d." % body_meshes.size())
		imported_root.free()
		return false
	var body := body_meshes[0]
	var left_source := imported_root.find_child("Door_Left_Pivot", true, false)
	var right_source := imported_root.find_child("Door_Right_Pivot", true, false)
	if body == null or body.mesh == null or left_source == null or right_source == null:
		push_error("Operable wardrobe GLB must contain a Wardrobe_Body mesh and two native door pivot nodes with mesh descendants.")
		imported_root.free()
		return false
	var left_source_mesh := _find_named_glb_mesh(imported_root, "Door_Left_Pivot", "Door_Left_Mesh")
	var right_source_mesh := _find_named_glb_mesh(imported_root, "Door_Right_Pivot", "Door_Right_Mesh")
	if left_source_mesh == null or right_source_mesh == null:
		push_error("Operable wardrobe GLB is missing one of the complete door-leaf meshes.")
		imported_root.free()
		return false
	var carcass_model_bounds := _wardrobe_node_mesh_bounds_in_model(imported_root, body_node)
	print("Wardrobe carcass mesh count=%d; aggregate bounds=%s" % [body_meshes.size(), carcass_model_bounds])
	var left_model_bounds := _wardrobe_mesh_bounds_in_model(imported_root, left_source_mesh)
	var right_model_bounds := _wardrobe_mesh_bounds_in_model(imported_root, right_source_mesh)
	print("Wardrobe closed-fit source bounds: carcass=%s left=%s right=%s seam_gap=%.4f front_alignment=%.4f/%.4f" % [
		carcass_model_bounds, left_model_bounds, right_model_bounds,
		right_model_bounds.position.x - left_model_bounds.end.x,
		left_model_bounds.position.z - carcass_model_bounds.end.z,
		right_model_bounds.position.z - carcass_model_bounds.end.z
	])

	var left_pivot := _replace_native_wardrobe_hinge(
		imported_root, "Door_Left_Pivot", "Door_Left_Mesh", "WardrobeLeftDoorPivot", "WardrobeDoorLeft"
	)
	var right_pivot := _replace_native_wardrobe_hinge(
		imported_root, "Door_Right_Pivot", "Door_Right_Mesh", "WardrobeRightDoorPivot", "WardrobeDoorRight"
	)
	if left_pivot == null or right_pivot == null:
		push_error("Operable wardrobe GLB has an invalid left or right hinge mesh.")
		imported_root.free()
		return false
	var wardrobe_world_y_scale := WARDROBE_MODEL_SCALE.y * wardrobe.global_transform.basis.y.length()
	if not _fit_wardrobe_doors_to_carcass(imported_root, carcass_model_bounds, left_pivot, right_pivot, wardrobe_world_y_scale):
		push_error("Operable wardrobe door leaves could not be fitted flush to the carcass.")
		imported_root.free()
		return false
	print("Wardrobe hinge stage=fit left_local=%s right_local=%s" % [left_pivot.position, right_pivot.position])

	body_node.name = "ImportedWardrobeCarcass"
	imported_root.name = "OptimizedWardrobeModel"
	imported_root.scale = WARDROBE_MODEL_SCALE
	var controller := load("res://WardrobeDoorController.gd") as Script
	if controller == null:
		push_error("WardrobeDoorController.gd could not be loaded.")
		imported_root.free()
		return false
	imported_root.set_script(controller)

	# Retire only the old placeholder visuals. Preserve the StaticBody,
	# collision, WardrobeInteraction and its ray-pick group.
	for child in wardrobe.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = false

	wardrobe.add_child(imported_root)
	# All three imported meshes share a floor-level Y=0 base. Apply this final
	# parent-space adjustment BEFORE enabling physics sync on the hinge bodies.
	# Otherwise AnimatableBody3D captures the temporary pre-flooring world pose.
	imported_root.global_position.y = 0.0
	# Revalidate and correct the actual world-space leaf placement after the
	# imported root inherits BedroomFurniture's non-uniform parent transform.
	# The source-space fit alone is insufficient when physics bodies are
	# reparented under the scaled/rotated furniture hierarchy.
	var carcass_world_bounds := _wardrobe_mesh_bounds_in_world(body)
	var target_leaf_bottom_y := carcass_world_bounds.position.y + 0.06
	for leaf_name in ["WardrobeDoorLeft", "WardrobeDoorRight"]:
		var leaf := imported_root.find_child(leaf_name, true, false) as MeshInstance3D
		var hinge := leaf.get_parent() as Node3D if leaf != null else null
		if leaf == null or hinge == null:
			push_error("Wardrobe world-space fit could not resolve leaf/hinge: " + leaf_name)
			imported_root.queue_free()
			return false
		var leaf_world_bounds := _wardrobe_mesh_bounds_in_world(leaf)
		hinge.global_position.y += target_leaf_bottom_y - leaf_world_bounds.position.y
		leaf_world_bounds = _wardrobe_mesh_bounds_in_world(leaf)
		if absf(leaf_world_bounds.position.y - target_leaf_bottom_y) > 0.002 or leaf_world_bounds.end.y >= carcass_world_bounds.end.y:
			push_error("Wardrobe world-space door fit failed for %s: leaf=%s carcass=%s target_bottom=%.4f" % [leaf_name, leaf_world_bounds, carcass_world_bounds, target_leaf_bottom_y])
			imported_root.queue_free()
			return false
		print("Wardrobe world-space fit: %s leaf=%s carcass=%s" % [leaf_name, leaf_world_bounds, carcass_world_bounds])
	print("Wardrobe hinge stage=parented_before_sync root_local=%s root_global=%s left_local=%s left_global=%s right_local=%s right_global=%s" % [imported_root.position, imported_root.global_position, left_pivot.position, left_pivot.global_position, right_pivot.position, right_pivot.global_position])
	# Door hinges are animated by Tween through Node3D transforms. Keep
	# sync_to_physics disabled: enabling it makes AnimatableBody3D restore the
	# physics-side pose captured before the final world-space door correction,
	# which lifts both leaves above the carcass on the next physics tick.
	for hinge in [left_pivot, right_pivot]:
		if hinge is AnimatableBody3D:
			(hinge as AnimatableBody3D).sync_to_physics = false
			hinge.force_update_transform()
	print("Wardrobe hinge stage=node_driven left_local=%s left_global=%s right_local=%s right_global=%s" % [left_pivot.position, left_pivot.global_position, right_pivot.position, right_pivot.global_position])
	# The legacy wardrobe box was authored for the placeholder dimensions.
	# Refit that permanent blocker to the imported carcass only, so it cannot
	# occupy the moving door panels' swept area or leave the carcass unprotected.
	var carcass_collision := wardrobe.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if carcass_collision == null:
		push_error("Wardrobe is missing its permanent carcass CollisionShape3D; refusing to load an unblocked cabinet.")
		imported_root.queue_free()
		return false
	var carcass_bounds_in_wardrobe := AABB()
	var has_carcass_bounds := false
	for corner_index in range(8):
		var corner_in_wardrobe := imported_root.transform * carcass_model_bounds.get_endpoint(corner_index)
		if not has_carcass_bounds:
			carcass_bounds_in_wardrobe = AABB(corner_in_wardrobe, Vector3.ZERO)
			has_carcass_bounds = true
		else:
			carcass_bounds_in_wardrobe = carcass_bounds_in_wardrobe.expand(corner_in_wardrobe)
	if has_carcass_bounds and carcass_bounds_in_wardrobe.size.length_squared() > 0.0001:
		var fitted_carcass_shape := BoxShape3D.new()
		fitted_carcass_shape.size = carcass_bounds_in_wardrobe.size
		carcass_collision.shape = fitted_carcass_shape
		carcass_collision.position = carcass_bounds_in_wardrobe.get_center()
		carcass_collision.rotation = Vector3.ZERO
	else:
		push_error("Imported wardrobe carcass collision could not be fitted to its measured bounds.")
		imported_root.queue_free()
		return false
	wardrobe_imported_closed_model = imported_root
	wardrobe_left_door_pivot = left_pivot
	wardrobe_right_door_pivot = right_pivot
	wardrobe_animated_interior = null
	_set_wardrobe_visual_state(wardrobe_is_open, false)
	print("Operable wardrobe loaded with native hinge pivots; scale=%s." % str(WARDROBE_MODEL_SCALE))
	return true


func _setup_imported_wardrobe_visual() -> void:
	var wardrobe := get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
	if wardrobe == null:
		push_warning("Wardrobe body is missing; imported wardrobe setup was skipped.")
		return
	if _setup_native_wardrobe_model(wardrobe):
		return
	if ResourceLoader.exists(WARDROBE_MODEL_PATH):
		push_error("Operable wardrobe GLB exists but failed validation: " + WARDROBE_MODEL_PATH)
		_activate_animated_wardrobe_fallback(wardrobe, "native operable wardrobe GLB failed validation")
	else:
		push_warning("Wardrobe GLB intentionally removed for replacement; keeping the temporary articulated placeholder.")
		_activate_animated_wardrobe_fallback(wardrobe, "waiting for replacement wardrobe model")

func _add_wardrobe_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	local_position: Vector3,
	material: Material
) -> MeshInstance3D:
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = box_mesh
	visual.position = local_position
	visual.material_override = material
	parent.add_child(visual)
	return visual


func _move_wardrobe_component(component_name: String, pivot: Node3D, local_position: Vector3) -> void:
	var wardrobe := get_node_or_null("BedroomFurniture/Wardrobe") as Node3D
	if wardrobe == null or pivot == null:
		return
	var component := wardrobe.get_node_or_null(component_name) as Node3D
	if component == null:
		push_warning("Wardrobe animation component is missing: " + component_name)
		return
	var old_parent := component.get_parent()
	if old_parent != null:
		old_parent.remove_child(component)
	pivot.add_child(component)
	component.position = local_position
	component.rotation = Vector3.ZERO


func _setup_animated_wardrobe_cabinet(wardrobe: StaticBody3D) -> void:
	var old_body := wardrobe.get_node_or_null("Body") as MeshInstance3D
	if old_body != null:
		old_body.visible = false
	var old_seam := wardrobe.get_node_or_null("DoorSeam") as MeshInstance3D
	if old_seam != null:
		old_seam.visible = false

	var interior := wardrobe.get_node_or_null("WardrobeAnimatedInterior") as Node3D
	if interior != null:
		interior.queue_free()
	interior = Node3D.new()
	interior.name = "WardrobeAnimatedInterior"
	wardrobe_animated_interior = interior
	wardrobe.add_child(interior)

	var walnut := StandardMaterial3D.new()
	walnut.albedo_color = Color(0.30, 0.19, 0.115, 1.0)
	walnut.roughness = 0.88
	walnut.metallic = 0.0
	var interior_back := StandardMaterial3D.new()
	interior_back.albedo_color = Color(0.16, 0.105, 0.067, 1.0)
	interior_back.roughness = 0.94
	interior_back.metallic = 0.0
	var shelf_material := StandardMaterial3D.new()
	shelf_material.albedo_color = Color(0.38, 0.255, 0.155, 1.0)
	shelf_material.roughness = 0.86
	shelf_material.metallic = 0.0

	_add_wardrobe_box(interior, "InteriorBack", Vector3(1.54, 2.54, 0.045), Vector3(0.0, 0.0, -0.337), interior_back)
	_add_wardrobe_box(interior, "InteriorLeftSide", Vector3(0.075, 2.58, 0.68), Vector3(-0.787, 0.0, 0.0), walnut)
	_add_wardrobe_box(interior, "InteriorRightSide", Vector3(0.075, 2.58, 0.68), Vector3(0.787, 0.0, 0.0), walnut)
	_add_wardrobe_box(interior, "InteriorTop", Vector3(1.56, 0.075, 0.68), Vector3(0.0, 1.285, 0.0), walnut)
	_add_wardrobe_box(interior, "InteriorBottom", Vector3(1.56, 0.075, 0.68), Vector3(0.0, -1.285, 0.0), walnut)
	# Visible front carcass rails remain fixed while the two door leaves swing away.
	_add_wardrobe_box(interior, "FrontFrameLeftStile", Vector3(0.075, 2.56, 0.075), Vector3(-0.772, 0.0, 0.335), walnut)
	_add_wardrobe_box(interior, "FrontFrameCenterStile", Vector3(0.065, 2.56, 0.075), Vector3(0.0, 0.0, 0.335), walnut)
	_add_wardrobe_box(interior, "FrontFrameRightStile", Vector3(0.075, 2.56, 0.075), Vector3(0.772, 0.0, 0.335), walnut)
	_add_wardrobe_box(interior, "FrontFrameTopRail", Vector3(1.56, 0.075, 0.075), Vector3(0.0, 1.245, 0.335), walnut)
	_add_wardrobe_box(interior, "FrontFrameBottomRail", Vector3(1.56, 0.075, 0.075), Vector3(0.0, -1.245, 0.335), walnut)
	_add_wardrobe_box(interior, "InteriorShelfLower", Vector3(1.48, 0.035, 0.55), Vector3(0.0, -0.57, 0.035), shelf_material)
	_add_wardrobe_box(interior, "InteriorShelfMiddle", Vector3(1.48, 0.035, 0.55), Vector3(0.0, 0.12, 0.035), shelf_material)
	_add_wardrobe_box(interior, "InteriorShelfUpper", Vector3(1.48, 0.035, 0.55), Vector3(0.0, 0.82, 0.035), shelf_material)

	var hanging_rail_mesh := CylinderMesh.new()
	hanging_rail_mesh.top_radius = 0.018
	hanging_rail_mesh.bottom_radius = 0.018
	hanging_rail_mesh.height = 1.34
	hanging_rail_mesh.radial_segments = 16
	var hanging_rail := MeshInstance3D.new()
	hanging_rail.name = "InteriorHangingRail"
	hanging_rail.mesh = hanging_rail_mesh
	hanging_rail.rotation_degrees.z = 90.0
	hanging_rail.position = Vector3(0.0, 1.03, 0.20)
	hanging_rail.material_override = shelf_material
	interior.add_child(hanging_rail)

	wardrobe_left_door_pivot = Node3D.new()
	wardrobe_left_door_pivot.name = "WardrobeLeftDoorPivot"
	wardrobe_left_door_pivot.position = Vector3(-0.805, 0.0, 0.385)
	wardrobe.add_child(wardrobe_left_door_pivot)
	wardrobe_right_door_pivot = Node3D.new()
	wardrobe_right_door_pivot.name = "WardrobeRightDoorPivot"
	wardrobe_right_door_pivot.position = Vector3(0.805, 0.0, 0.385)
	wardrobe.add_child(wardrobe_right_door_pivot)

	_move_wardrobe_component("WardrobeDoorLeft", wardrobe_left_door_pivot, Vector3(0.39, 0.0, 0.0))
	_move_wardrobe_component("WardrobeDoorInlayTopLeft", wardrobe_left_door_pivot, Vector3(0.39, 0.96, 0.046))
	_move_wardrobe_component("WardrobeDoorInlayBottomLeft", wardrobe_left_door_pivot, Vector3(0.39, -0.96, 0.046))
	_move_wardrobe_component("WardrobeHandleLeft", wardrobe_left_door_pivot, Vector3(0.73, -0.02, 0.045))
	_move_wardrobe_component("WardrobeDoorRight", wardrobe_right_door_pivot, Vector3(-0.39, 0.0, 0.0))
	_move_wardrobe_component("WardrobeDoorInlayTopRight", wardrobe_right_door_pivot, Vector3(-0.39, 0.96, 0.046))
	_move_wardrobe_component("WardrobeDoorInlayBottomRight", wardrobe_right_door_pivot, Vector3(-0.39, -0.96, 0.046))
	_move_wardrobe_component("WardrobeHandleRight", wardrobe_right_door_pivot, Vector3(-0.73, -0.02, 0.045))
	_set_wardrobe_visual_state(wardrobe_is_open, false)


func _set_wardrobe_visual_state(is_open: bool, animate: bool = true) -> void:
	if (
		wardrobe_imported_closed_model != null
		and is_instance_valid(wardrobe_imported_closed_model)
		and wardrobe_imported_closed_model.has_method("set_both_open")
	):
		wardrobe_tween = wardrobe_imported_closed_model.call("set_both_open", is_open, animate) as Tween
		return
	# A failed GLB partition must never leave the wardrobe permanently static.
	# Rebuild the articulated fallback on demand if setup did not produce pivots.
	if (
		wardrobe_left_door_pivot == null
		or wardrobe_right_door_pivot == null
		or not is_instance_valid(wardrobe_left_door_pivot)
		or not is_instance_valid(wardrobe_right_door_pivot)
	):
		var wardrobe := get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
		if wardrobe != null:
			_activate_animated_wardrobe_fallback(wardrobe, "door pivots were unavailable when interaction started")
	if (
		wardrobe_left_door_pivot == null
		or wardrobe_right_door_pivot == null
		or not is_instance_valid(wardrobe_left_door_pivot)
		or not is_instance_valid(wardrobe_right_door_pivot)
	):
		push_error("Wardrobe interaction aborted: articulated door pivots could not be created.")
		return
	if wardrobe_tween != null and is_instance_valid(wardrobe_tween):
		wardrobe_tween.kill()
	wardrobe_tween = null
	# Stop just short of a right angle. The previous 118-degree swing turned
	# the door fronts away from the player, made the leaves disappear edge-on,
	# and exposed their very dark backs when viewed from the side.
	var left_target := -82.0 if is_open else 0.0
	var right_target := 82.0 if is_open else 0.0
	# Keep both extracted leaves visible in both states; only their hinge angles change.
	wardrobe_left_door_pivot.visible = true
	wardrobe_right_door_pivot.visible = true
	if wardrobe_animated_interior != null:
		wardrobe_animated_interior.visible = is_open
	if not animate:
		wardrobe_left_door_pivot.rotation_degrees.y = left_target
		wardrobe_right_door_pivot.rotation_degrees.y = right_target
		return
	# A slower, wider swing makes the opening legible on a phone screen and
	# exposes the shelves instead of looking like a tiny twitch.
	wardrobe_tween = create_tween()
	wardrobe_tween.set_parallel(true)
	wardrobe_tween.set_trans(Tween.TRANS_CUBIC)
	wardrobe_tween.set_ease(Tween.EASE_IN_OUT)
	wardrobe_tween.tween_property(wardrobe_left_door_pivot, "rotation_degrees:y", left_target, 0.78)
	wardrobe_tween.tween_property(wardrobe_right_door_pivot, "rotation_degrees:y", right_target, 0.78)


func _remove_window_moon_geometry() -> void:
	# The generated rural exterior owns its 3D moon. Remove only obsolete
	# moon-like placeholders from the legacy window frame and curtain hierarchy.
	var scan_roots: Array[Node] = []
	var window_root := get_node_or_null("BedroomFurniture/Window") as Node3D
	var curtains_root := get_node_or_null("BedroomFurniture/Curtains") as Node3D
	if window_root != null:
		scan_roots.append(window_root)
	if curtains_root != null:
		scan_roots.append(curtains_root)
	var remove_nodes: Array[Node] = []
	for scan_root in scan_roots:
		for candidate in scan_root.find_children("*", "Node3D", true, false):
			if str(candidate.name).to_lower().contains("moon") and not remove_nodes.has(candidate):
				remove_nodes.append(candidate)
		for mesh_node in scan_root.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null:
				continue
			var mesh_name := str(mesh_instance.name).to_lower()
			if (mesh_name.contains("moon") or mesh_name.contains("sphere") or mesh_instance.mesh is SphereMesh) and not remove_nodes.has(mesh_instance):
				remove_nodes.append(mesh_instance)
		for sphere_node in scan_root.find_children("*", "CSGSphere3D", true, false):
			if not remove_nodes.has(sphere_node):
				remove_nodes.append(sphere_node)
	for unwanted_node in remove_nodes:
		if is_instance_valid(unwanted_node):
			print("Removed moon-like window prop: " + str(unwanted_node.name))
			unwanted_node.queue_free()


func _build_pleated_curtain_mesh(width: float, height: float, amplitude: float, fold_count: int = 14) -> ArrayMesh:
	var cloth_mesh := ArrayMesh.new()
	if width <= 0.01 or height <= 0.01 or amplitude <= 0.0:
		return cloth_mesh

	const HORIZONTAL_SEGMENTS := 84
	const VERTICAL_SEGMENTS := 18
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in range(VERTICAL_SEGMENTS + 1):
		var v := float(row) / float(VERTICAL_SEGMENTS)
		var edge_envelope := 0.94 + 0.06 * sin(PI * v)
		var y := (0.5 - v) * height
		for column in range(HORIZONTAL_SEGMENTS + 1):
			var u := float(column) / float(HORIZONTAL_SEGMENTS)
			var phase := u * TAU * float(fold_count)
			var z := cos(phase) * amplitude * edge_envelope
			var slope := -sin(phase) * TAU * float(fold_count) * amplitude * edge_envelope / width
			vertices.append(Vector3((u - 0.5) * width, y, z))
			normals.append(Vector3(-slope, 0.0, 1.0).normalized())
			uvs.append(Vector2(u, v))

	for row in range(VERTICAL_SEGMENTS):
		for column in range(HORIZONTAL_SEGMENTS):
			var top_left := row * (HORIZONTAL_SEGMENTS + 1) + column
			var top_right := top_left + 1
			var bottom_left := top_left + HORIZONTAL_SEGMENTS + 1
			var bottom_right := bottom_left + 1
			# The local front faces +Z; the curtain wrapper rotates this toward the room.
			indices.append_array(PackedInt32Array([
				top_left, bottom_left, top_right,
				top_right, bottom_left, bottom_right
			]))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	cloth_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return cloth_mesh


func _setup_window_exterior_3d() -> void:
	# The old scene used opaque grey pane boxes and distant city blocks as a
	# placeholder. Keep the authored window frame/glass, but put a real 3D suburban
	# residential streetscape behind the measured wall aperture instead.
	var rear_wall_collision := get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
	var front_wall_collision := get_node_or_null("Room/LeftWallFront/Collision") as CollisionShape3D
	var sill_collision := get_node_or_null("Room/LeftWallSill/Collision") as CollisionShape3D
	var header_collision := get_node_or_null("Room/LeftWallHeader/Collision") as CollisionShape3D
	if rear_wall_collision == null or front_wall_collision == null or sill_collision == null or header_collision == null:
		push_error("3D window exterior could not measure the four wall aperture supports.")
		return

	var rear_shape := rear_wall_collision.shape as BoxShape3D
	var front_shape := front_wall_collision.shape as BoxShape3D
	var sill_shape := sill_collision.shape as BoxShape3D
	var header_shape := header_collision.shape as BoxShape3D
	if rear_shape == null or front_shape == null or sill_shape == null or header_shape == null:
		push_error("3D window exterior requires BoxShape3D aperture supports.")
		return

	var rear_scale := rear_wall_collision.global_transform.basis.get_scale()
	var front_scale := front_wall_collision.global_transform.basis.get_scale()
	var sill_scale := sill_collision.global_transform.basis.get_scale()
	var header_scale := header_collision.global_transform.basis.get_scale()
	var wall_near_z := rear_wall_collision.global_position.z + rear_shape.size.z * absf(rear_scale.z) * 0.5
	var wall_far_z := front_wall_collision.global_position.z - front_shape.size.z * absf(front_scale.z) * 0.5
	var sill_near_z := sill_collision.global_position.z - sill_shape.size.z * absf(sill_scale.z) * 0.5
	var sill_far_z := sill_collision.global_position.z + sill_shape.size.z * absf(sill_scale.z) * 0.5
	var header_near_z := header_collision.global_position.z - header_shape.size.z * absf(header_scale.z) * 0.5
	var header_far_z := header_collision.global_position.z + header_shape.size.z * absf(header_scale.z) * 0.5
	var opening_near_z := maxf(sill_near_z, header_near_z)
	var opening_far_z := minf(sill_far_z, header_far_z)
	var opening_bottom_y := sill_collision.global_position.y + sill_shape.size.y * absf(sill_scale.y) * 0.5
	var opening_top_y := header_collision.global_position.y - header_shape.size.y * absf(header_scale.y) * 0.5
	var opening_width := opening_far_z - opening_near_z
	var opening_height := opening_top_y - opening_bottom_y
	var edge_mismatch := maxf(absf(opening_near_z - wall_near_z), absf(opening_far_z - wall_far_z))
	if opening_width <= 0.25 or opening_height <= 0.25 or edge_mismatch > 0.02:
		push_error("3D window exterior rejected an invalid wall opening (edge mismatch %.3f m)." % edge_mismatch)
		return

	var opening_center_world := Vector3(
		rear_wall_collision.global_position.x,
		(opening_bottom_y + opening_top_y) * 0.5,
		(opening_near_z + opening_far_z) * 0.5
	)
	var wall_thickness_world := rear_shape.size.x * absf(rear_scale.x)
	var outside_wall_face_x := rear_wall_collision.global_position.x - wall_thickness_world * 0.5

	var window_root := get_node_or_null("BedroomFurniture/Window") as Node3D
	if window_root != null:
		var legacy_night_view := window_root.get_node_or_null("DistantNightView") as Node3D
		if legacy_night_view != null:
			legacy_night_view.visible = false

	var previous_exterior := get_node_or_null("WindowExterior3D")
	if previous_exterior != null:
		previous_exterior.queue_free()
	var exterior_root := WINDOW_EXTERIOR_GENERATOR.new() as Node3D
	if exterior_root == null:
		push_error("Could not instantiate the 3D suburban window exterior generator.")
		return
	exterior_root.name = "WindowExterior3D"
	add_child(exterior_root)
	exterior_root.call(
		"configure",
		opening_width,
		opening_height,
		opening_center_world,
		outside_wall_face_x,
		BEDROOM_FLOOR_TOP_Y
	)
	print("3D suburban window exterior: aperture=%s x %s, outside wall face x=%s" % [
		opening_width,
		opening_height,
		outside_wall_face_x
	])


func _setup_imported_window_visual() -> void:
	var curtains := get_node_or_null("BedroomFurniture/Curtains") as Node3D
	var window_root := get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_area := get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if curtains == null or window_root == null or window_area == null:
		push_error("Optimized independent window frame exists, but the original window/curtain/interaction nodes are missing.")
		return
	var window_glass := window_root.get_node_or_null("Glass") as MeshInstance3D
	var night_view := window_root.get_node_or_null("DistantNightView") as Node3D
	if window_glass == null or night_view == null:
		push_error("Optimized independent window frame requires the preserved glass and night-view layers.")
		return

	# Keep the previous window and curtain visible until the replacement has
	# loaded, passed geometry fitting, and been attached successfully.
	if not ResourceLoader.exists(WINDOW_FRAME_MODEL_PATH):
		push_error("Required independent window frame model is missing: " + WINDOW_FRAME_MODEL_PATH)
		return

	# The imported frame has a deeper sill. Hide old block-shaped city props that
	# otherwise poke through its lower panes.
	for scenery_node in night_view.find_children("*", "MeshInstance3D", true, false):
		var scenery_mesh := scenery_node as MeshInstance3D
		if scenery_mesh != null and (
			str(scenery_mesh.name).begins_with("Building")
			or str(scenery_mesh.name).begins_with("WindowLit")
			or str(scenery_mesh.name) == "Moon"
		):
			scenery_mesh.visible = false

	var window_scene := load(WINDOW_FRAME_MODEL_PATH) as PackedScene
	if window_scene == null:
		push_error("Optimized independent window frame could not be loaded; obsolete window and curtain visuals remain disabled.")
		return
	var imported_window := window_scene.instantiate() as Node3D
	if imported_window == null:
		push_error("Optimized window scene has no Node3D root; obsolete window and curtain visuals remain disabled.")
		return
	imported_window.name = "ImportedWindowFrameSource"
	# Do not assume the GLB root's authored scale is the only transform that
	# affects its imported mesh. The final fit is verified against the actual
	# world-space mesh bounds after the model has entered the scene tree.
	# Prevent harsh white mobile specular hotspots while retaining source textures.
	for mesh_node in imported_window.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if source_material == null:
				continue
			var matte_material := source_material.duplicate() as BaseMaterial3D
			if matte_material == null:
				continue
			matte_material.metallic = 0.0
			matte_material.roughness = maxf(matte_material.roughness, 0.88)
			matte_material.metallic_specular = 0.16
			mesh_instance.set_surface_override_material(surface_index, matte_material)


	# Measure the real wall aperture from the four collision solids. The old
	# fixed 2.62 x 1.87 fit was unrelated to the opening and caused the frame to
	# overlap the wall or float beyond it whenever the wall layout changed.
	var rear_wall_collision := get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
	var front_wall_collision := get_node_or_null("Room/LeftWallFront/Collision") as CollisionShape3D
	var sill_collision := get_node_or_null("Room/LeftWallSill/Collision") as CollisionShape3D
	var header_collision := get_node_or_null("Room/LeftWallHeader/Collision") as CollisionShape3D
	if rear_wall_collision == null or front_wall_collision == null or sill_collision == null or header_collision == null:
		imported_window.free()
		push_error("Window aperture collision solids are incomplete; obsolete window visuals remain disabled.")
		return
	var rear_shape := rear_wall_collision.shape as BoxShape3D
	var front_shape := front_wall_collision.shape as BoxShape3D
	var sill_shape := sill_collision.shape as BoxShape3D
	var header_shape := header_collision.shape as BoxShape3D
	if rear_shape == null or front_shape == null or sill_shape == null or header_shape == null:
		imported_window.free()
		push_error("Window aperture collision solids are not BoxShape3D; obsolete window visuals remain disabled.")
		return
	# The room shell and furniture intentionally use different parent scales.
	# Transform every collision half-extent into world space before measuring the
	# opening. The side-wall segments and the sill/header must describe the same
	# span; use the common sill/header span and reject a mismatch instead of
	# stretching the uploaded frame to fit inconsistent wall geometry.
	var rear_world_scale := rear_wall_collision.global_transform.basis.get_scale()
	var front_world_scale := front_wall_collision.global_transform.basis.get_scale()
	var sill_world_scale := sill_collision.global_transform.basis.get_scale()
	var header_world_scale := header_collision.global_transform.basis.get_scale()
	var wall_cutout_near_z := rear_wall_collision.global_position.z + rear_shape.size.z * absf(rear_world_scale.z) * 0.5
	var wall_cutout_far_z := front_wall_collision.global_position.z - front_shape.size.z * absf(front_world_scale.z) * 0.5
	var sill_near_z := sill_collision.global_position.z - sill_shape.size.z * absf(sill_world_scale.z) * 0.5
	var sill_far_z := sill_collision.global_position.z + sill_shape.size.z * absf(sill_world_scale.z) * 0.5
	var header_near_z := header_collision.global_position.z - header_shape.size.z * absf(header_world_scale.z) * 0.5
	var header_far_z := header_collision.global_position.z + header_shape.size.z * absf(header_world_scale.z) * 0.5
	# Use the common span of sill and header so a mismatch cannot stretch the
	# frame beyond either support. Verify that this span remains inside the
	# larger opening left by the two side-wall collision solids.
	var opening_near_z := maxf(sill_near_z, header_near_z)
	var opening_far_z := minf(sill_far_z, header_far_z)
	var opening_bottom_y := sill_collision.global_position.y + sill_shape.size.y * absf(sill_world_scale.y) * 0.5
	var opening_top_y := header_collision.global_position.y - header_shape.size.y * absf(header_world_scale.y) * 0.5
	var opening_width := opening_far_z - opening_near_z
	var opening_height := opening_top_y - opening_bottom_y
	var aperture_edge_mismatch := maxf(
		absf(opening_near_z - wall_cutout_near_z),
		absf(opening_far_z - wall_cutout_far_z)
	)
	if opening_width <= 0.25 or opening_height <= 0.25 or aperture_edge_mismatch > 0.02:
		imported_window.free()
		push_error("Measured window supports do not align with the wall cut-out (%.3f m edge mismatch; aperture %s x %s); obsolete window visuals remain disabled." % [aperture_edge_mismatch, opening_width, opening_height])
		return
	var opening_center_world := Vector3(
		rear_wall_collision.global_position.x,
		(opening_bottom_y + opening_top_y) * 0.5,
		(opening_near_z + opening_far_z) * 0.5
	)
	var window_frame_parent := curtains.get_parent() as Node3D
	if window_frame_parent == null:
		imported_window.free()
		push_error("Window assembly parent is missing; obsolete window visuals remain disabled.")
		return
	# The room shell is scaled to 0.68 on X, while furniture is scaled to
	# 0.8. The wall's centre is therefore not the visible window plane. Put the
	# glass at the inner wall face and move the frame/curtains into the room;
	# centring the whole assembly inside the wall buries the frame in plaster.
	var wall_thickness_world := rear_shape.size.x * absf(rear_world_scale.x)
	var wall_inner_face_x := rear_wall_collision.global_position.x + wall_thickness_world * 0.5
	# Resize the preserved glass and night-sky backdrop to the measured opening.
	var legacy_window_frame := window_root.get_node_or_null("Frame") as MeshInstance3D
	var window_root_parent := window_root.get_parent() as Node3D
	if legacy_window_frame != null and legacy_window_frame.mesh != null and window_root_parent != null:
		var legacy_frame_bounds := legacy_window_frame.get_aabb()
		var window_parent_scale := window_root_parent.global_transform.basis.get_scale()
		if legacy_frame_bounds.size.x > 0.001 and legacy_frame_bounds.size.y > 0.001:
			window_root.scale.x = opening_width / maxf(legacy_frame_bounds.size.x * absf(window_parent_scale.x), 0.0001)
			window_root.scale.y = opening_height / maxf(legacy_frame_bounds.size.y * absf(window_parent_scale.y), 0.0001)
	var glass_offset_world := 0.055 * absf(window_root.global_transform.basis.get_scale().z)
	var glass_center_world := opening_center_world
	glass_center_world.x = wall_inner_face_x - glass_offset_world
	window_root.global_position = glass_center_world

	# The legacy frame mesh is larger than its glass insert. Scaling only the
	# parent to the outer frame left a visible plaster gap around the pane.
	# Expand the glass and night-sky layer independently so both cover the full
	# measured aperture, with a tiny overlap hidden beneath the wooden frame.
	var glass_mesh_bounds := window_glass.get_aabb()
	var glass_world_width := glass_mesh_bounds.size.x * window_glass.global_transform.basis.x.length()
	var glass_world_height := glass_mesh_bounds.size.y * window_glass.global_transform.basis.y.length()
	if glass_world_width > 0.001 and glass_world_height > 0.001:
		window_glass.scale.x *= opening_width * 1.02 / glass_world_width
		window_glass.scale.y *= opening_height * 1.02 / glass_world_height
	var night_sky := night_view.get_node_or_null("Sky") as MeshInstance3D
	if night_sky != null and night_sky.mesh != null:
		var sky_mesh_bounds := night_sky.get_aabb()
		var sky_world_width := sky_mesh_bounds.size.x * night_sky.global_transform.basis.x.length()
		var sky_world_height := sky_mesh_bounds.size.y * night_sky.global_transform.basis.y.length()
		if sky_world_width > 0.001 and sky_world_height > 0.001:
			night_view.scale.x *= opening_width * 1.02 / sky_world_width
			night_view.scale.y *= opening_height * 1.02 / sky_world_height

	# Fit the imported frame to the opening, but position its depth envelope on
	# the room side of the wall instead of burying it at the wall centre.
	var fitted_window_height := opening_height
	var aperture_depth_world := minf(0.065, maxf(0.04, wall_thickness_world * 0.14))
	var fitted_window_center := opening_center_world
	# Keep the imported wooden frame aligned to the wall aperture. The movable
	# cloth is offset independently below, beyond the frame and plaster face.
	fitted_window_center.x = wall_inner_face_x - aperture_depth_world * 0.30
	curtains.global_position = fitted_window_center
	curtains.global_rotation = window_root.global_rotation

	# The ray target begins at the room-side wall face and extends inward.
	var window_area_shape_node := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if window_area_shape_node == null or not (window_area_shape_node.shape is BoxShape3D):
		push_error("WindowInteraction requires a BoxShape3D ray-pick volume.")
		return
	var room_side_window_shape := (window_area_shape_node.shape as BoxShape3D).duplicate() as BoxShape3D
	room_side_window_shape.size.z = 0.72
	window_area_shape_node.shape = room_side_window_shape
	var area_depth_world: float = (window_area_shape_node.shape as BoxShape3D).size.z * absf(window_area_shape_node.global_transform.basis.get_scale().z)
	var window_area_center := opening_center_world
	# Put the complete aim target just inside the room instead of on the wall plane.
	window_area_center.x = wall_inner_face_x + area_depth_world * 0.5 + 0.06
	window_area.global_position = window_area_center
	window_area.global_rotation = window_root.global_rotation
	var furniture_parent_scale := window_frame_parent.global_transform.basis.get_scale()
	# Curtains is rotated 90 degrees around Y: its local X axis maps to
	# world Z (the opening width), while local Z maps to world X (wall depth).
	# Fit in the parent's local axes, not the imported GLB's assumed world axes;
	# swapping these dimensions makes the frame turn into a deep, oversized slab.
	var window_frame_size_local := Vector3(
		opening_width / maxf(absf(furniture_parent_scale.x), 0.0001),
		fitted_window_height / maxf(absf(furniture_parent_scale.y), 0.0001),
		aperture_depth_world / maxf(absf(furniture_parent_scale.z), 0.0001)
	)
	var fitted_window_frame := _attach_fitted_imported_scene(
		curtains,
		imported_window,
		window_frame_size_local,
		"OptimizedWindowFrameModel",
		false,
		false
	)
	print("Window aperture fit: world centre=%s world size=%s local fit size=%s" % [opening_center_world, Vector3(opening_width, fitted_window_height, aperture_depth_world), window_frame_size_local])
	if fitted_window_frame == null:
		imported_window.free()
		push_error("Optimized independent window frame has no valid mesh bounds; obsolete window and curtain visuals remain disabled.")
		return

	# Verify the imported mesh after attachment. Correct depth, width and height
	# independently from the actual world-space bounds; imported scene transforms
	# can differ from the raw GLB accessor bounds.
	var source_window_bounds := _get_imported_scene_bounds(imported_window)
	var fitted_window_world_bounds := _get_global_mesh_bounds(fitted_window_frame)
	if (
		source_window_bounds.size.y <= 0.001
		or fitted_window_world_bounds.size.x <= 0.001
		or fitted_window_world_bounds.size.y <= 0.001
		or fitted_window_world_bounds.size.z <= 0.001
	):
		fitted_window_frame.queue_free()
		push_error("Optimized window frame produced invalid post-import world bounds.")
		return
	# Curtains is rotated 90 degrees around Y: wrapper X maps to world Z
	# (opening width), wrapper Y remains world Y, and wrapper Z maps to world X
	# (wall depth). Correct all three measured world dimensions; fitting only
	# width/height allowed a wrongly transformed GLB to become a huge slab.
	var runtime_width_correction := opening_width / fitted_window_world_bounds.size.z
	var runtime_height_correction := fitted_window_height / fitted_window_world_bounds.size.y
	var runtime_depth_correction := aperture_depth_world / fitted_window_world_bounds.size.x
	if (
		absf(runtime_width_correction - 1.0) > 0.005
		or absf(runtime_height_correction - 1.0) > 0.005
		or absf(runtime_depth_correction - 1.0) > 0.005
	):
		fitted_window_frame.scale.x *= runtime_width_correction
		fitted_window_frame.scale.y *= runtime_height_correction
		fitted_window_frame.scale.z *= runtime_depth_correction
		var source_window_center := source_window_bounds.position + source_window_bounds.size * 0.5
		fitted_window_frame.position.x = -source_window_center.x * fitted_window_frame.scale.x
		fitted_window_frame.position.y = -source_window_center.y * fitted_window_frame.scale.y
		fitted_window_frame.position.z = -source_window_center.z * fitted_window_frame.scale.z
		fitted_window_frame.force_update_transform()
		var corrected_window_bounds := _get_global_mesh_bounds(fitted_window_frame)
		print("Window runtime fit correction width=%s height=%s depth=%s, corrected world bounds=%s" % [
			runtime_width_correction,
			runtime_height_correction,
			runtime_depth_correction,
			str(corrected_window_bounds.size)
		])
		if (
			absf(corrected_window_bounds.size.z - opening_width) > 0.02
			or absf(corrected_window_bounds.size.y - fitted_window_height) > 0.02
			or absf(corrected_window_bounds.size.x - aperture_depth_world) > 0.02
		):
			fitted_window_frame.queue_free()
			push_error("Optimized window frame failed 3D aperture correction (expected depth/width/height %.3f/%.3f/%.3f, got %.3f/%.3f/%.3f)." % [
				aperture_depth_world, opening_width, fitted_window_height,
				corrected_window_bounds.size.x, corrected_window_bounds.size.z, corrected_window_bounds.size.y
			])
			return
		# Downstream roller placement must use the corrected bounds, not the
		# pre-correction envelope captured before the scale adjustment.
		fitted_window_world_bounds = corrected_window_bounds

	# Do not generate additional wooden side fillers. The imported frame itself
	# is fitted to the measured aperture so it cannot receive doubled edge bars.
	# The uploaded GLB is the independent wooden window frame. Keep it separate
	# from the roller blind; the latter is generated as a simple mobile-friendly
	# cylinder and a lowered cloth panel.
	_set_mesh_visibility_recursive_except(curtains, false, fitted_window_frame)
	_set_mesh_visibility_recursive_except_many(window_root, false, [window_glass, night_view])
	var roller_root := Node3D.new()
	roller_root.name = "NewRollerBlind"
	# Place the blind from the imported frame's measured world-space edge, not
	# from the requested aperture depth. GLB import transforms can make those
	# differ; using the aperture estimate let the roller clip through the wood.
	# Curtains local +Z maps to world +X (room side).
	var curtains_width_scale := maxf(curtains.global_transform.basis.x.length(), 0.0001)
	var curtains_height_scale := maxf(curtains.global_transform.basis.y.length(), 0.0001)
	var curtains_depth_scale := maxf(curtains.global_transform.basis.z.length(), 0.0001)
	var frame_room_side_x := maxf(fitted_window_world_bounds.end.x, wall_inner_face_x + aperture_depth_world)
	var roller_radius_world := 0.035
	# Attach first, then place the assembly in world space. This avoids relying
	# on the imported frame's local axis/handedness to decide which side of the
	# plaster wall is "inside" the room.
	curtains.add_child(roller_root)
	# Sit the fabric just beyond the imported frame's room-facing edge.
	# A large offset made the blind float away from the window; this small,
	# measured clearance is enough to keep it in front of the plaster surface.
	var curtain_plane_x := maxf(
		frame_room_side_x,
		wall_inner_face_x + aperture_depth_world
	) + 0.035
	roller_root.global_position = Vector3(
		curtain_plane_x,
		opening_center_world.y,
		opening_center_world.z
	)
	roller_root.global_rotation = curtains.global_rotation
	var roller := MeshInstance3D.new()
	roller.name = "RollerCylinder"
	var roller_mesh := CylinderMesh.new()
	roller_mesh.top_radius = roller_radius_world / curtains_depth_scale
	roller_mesh.bottom_radius = roller_radius_world / curtains_depth_scale
	roller_mesh.height = maxf(opening_width * 0.92, 0.3) / curtains_width_scale
	roller.mesh = roller_mesh
	var roller_material := StandardMaterial3D.new()
	roller_material.albedo_color = Color(0.32, 0.25, 0.19)
	roller_material.roughness = 0.82
	roller.material_override = roller_material
	roller.rotation.z = PI * 0.5
	# Local X is the window width axis. Convert requested world dimensions
	# through the actual parent scale so the roller and cloth retain their size.
	roller.position = Vector3(0.0, opening_height * 0.46 / curtains_height_scale, 0.0)
	roller_root.add_child(roller)
	var blind := MeshInstance3D.new()
	blind.name = "DroppedBlindCloth"
	var blind_width := maxf(opening_width * 0.94, 0.25) / curtains_width_scale
	var blind_height := opening_height * 0.94 / curtains_height_scale
	var blind_mesh := _build_pleated_curtain_mesh(
		blind_width,
		blind_height,
		0.018 / curtains_depth_scale,
		14
	)
	blind.mesh = blind_mesh
	var blind_material := StandardMaterial3D.new()
	blind_material.albedo_color = Color(0.58, 0.53, 0.46, 1.0)
	blind_material.roughness = 1.0
	blind_material.metallic = 0.0
	blind_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	blind.material_override = blind_material
	blind.position = Vector3.ZERO
	roller_root.add_child(blind)

	# Physical curtain blocker follows the visible cloth instead of remaining
	# as a full-height invisible wall after the blind is raised.
	var blind_body := StaticBody3D.new()
	blind_body.name = "AnimatedCurtainCollision"
	blind_body.collision_layer = 1
	blind_body.collision_mask = 1
	roller_root.add_child(blind_body)
	var blind_collision := CollisionShape3D.new()
	blind_collision.name = "CurtainClothCollider"
	var blind_box := BoxShape3D.new()
	blind_box.size = Vector3(blind_width * 0.94, blind_height * 0.94, 0.055 / curtains_depth_scale)
	blind_collision.shape = blind_box
	blind_body.add_child(blind_collision)
	window_blind_collision = blind_collision
	window_blind_collision_full_height = blind_box.size.y

	# The pleats are built into the cloth surface itself. A continuous wave mesh
	# avoids the old paper-board silhouette and the detached dark box ridges.
	var hem_material := StandardMaterial3D.new()
	hem_material.albedo_color = Color(0.39, 0.35, 0.30, 1.0)
	hem_material.roughness = 1.0
	var curtain_hem := MeshInstance3D.new()
	curtain_hem.name = "CurtainBottomHem"
	var curtain_hem_mesh := BoxMesh.new()
	curtain_hem_mesh.size = Vector3(blind_width * 0.98, 0.025 / curtains_height_scale, 0.035 / curtains_depth_scale)
	curtain_hem.mesh = curtain_hem_mesh
	curtain_hem.position.y = -blind_height * 0.48
	curtain_hem.material_override = hem_material
	blind.add_child(curtain_hem)
	window_blind_mesh = blind
	window_blind_lowered_position = blind.position
	window_blind_raised_position = Vector3(0.0, opening_height * 0.46 / curtains_height_scale, 0.0)
	_configure_window_glass_interaction_area(
		window_area,
		window_glass,
		opening_width,
		opening_height,
		window_root.global_rotation
	)
	curtain_interaction_area = _create_curtain_interaction_area(
		roller_root,
		blind,
		blind_width,
		blind_height,
		0.16 / curtains_depth_scale
	)
	var roller_world_bounds := _get_global_mesh_bounds(roller_root)
	print("Window blind clearance: frame room edge=%s, blind near edge=%s, gap=%s" % [
		frame_room_side_x,
		roller_world_bounds.position.x,
		roller_world_bounds.position.x - frame_room_side_x
	])
	# Do not add a second set of dark edge bars over the uploaded frame.
	# The imported frame already closes the aperture; extra boxes were producing
	# a visibly doubled, nearly black border on top of the wooden mullions.
	var old_blockers := window_root.get_node_or_null("WindowDarkEdgeBlockers")
	if old_blockers != null:
		old_blockers.queue_free()


func _setup_legacy_computer_screen() -> void:
	# Keep a controllable fallback screen for scene variants without the imported GLB.
	var legacy_screen := get_node_or_null("BedroomFurniture/Desk/ComputerMonitor/Screen") as MeshInstance3D
	if legacy_screen != null:
		var source_material := legacy_screen.get_active_material(0) as BaseMaterial3D
		if source_material != null:
			computer_screen_material = source_material.duplicate() as BaseMaterial3D
			computer_screen_material.emission_enabled = true
			computer_screen_material.emission = Color(0.06, 0.42, 0.64, 1.0)
			computer_screen_material.emission_energy_multiplier = 0.0
			legacy_screen.material_override = computer_screen_material

	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	if desk == null:
		return
	computer_screen_light = OmniLight3D.new()
	computer_screen_light.name = "ComputerScreenLight"
	computer_screen_light.position = Vector3(0.0, 1.34, -0.04)
	computer_screen_light.light_color = Color(0.28, 0.52, 0.78, 1.0)
	computer_screen_light.light_energy = 0.0
	computer_screen_light.omni_range = 0.82
	computer_screen_light.shadow_enabled = false
	desk.add_child(computer_screen_light)


func _setup_mobile_computer_screen_overlay(imported_set: Node3D) -> bool:
	# The mobile/Web path uses a single pre-fitted CRT cap. The current uploaded
	# computer GLB contains 497,250 triangles, but the full-screen cap already
	# covers the curved glass. Scanning every source triangle at runtime added
	# no visible benefit and could stall startup on phones.
	var cap_min_x := -0.17
	var cap_max_x := 0.455
	var cap_min_y := 0.194
	var cap_max_y := 0.543
	# Measured from the uploaded 2026-12-06 GLB's front-facing CRT triangles,
	# including the same 3 mm clearance used by the desktop extraction path.
	var cap_z := -0.11168717
	var cap_vertices := PackedVector3Array([
		Vector3(cap_min_x, cap_min_y, cap_z),
		Vector3(cap_max_x, cap_min_y, cap_z),
		Vector3(cap_min_x, cap_max_y, cap_z),
		Vector3(cap_max_x, cap_min_y, cap_z),
		Vector3(cap_max_x, cap_max_y, cap_z),
		Vector3(cap_min_x, cap_max_y, cap_z)
	])
	var cap_uvs := PackedVector2Array([
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 0.0),
		Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)
	])
	var overlay_arrays: Array = []
	overlay_arrays.resize(Mesh.ARRAY_MAX)
	overlay_arrays[Mesh.ARRAY_VERTEX] = cap_vertices
	overlay_arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([
		Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0)
	])
	overlay_arrays[Mesh.ARRAY_TEX_UV] = cap_uvs
	var overlay_mesh := ArrayMesh.new()
	overlay_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, overlay_arrays)
	if overlay_mesh.get_surface_count() == 0:
		push_error("Mobile CRT cap mesh could not be created.")
		return false
	var crt_shader := Shader.new()
	crt_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float crt_power : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float scanline = 0.975 + 0.025 * sin(UV.y * 480.0);
	vec3 off_color = vec3(0.003, 0.007, 0.010);
	vec3 live_color = vec3(0.08, 0.28, 0.52) * scanline;
	ALBEDO = mix(off_color, live_color, crt_power);
	EMISSION = vec3(0.05, 0.20, 0.42) * crt_power;
}
"""
	computer_screen_shader_material = ShaderMaterial.new()
	computer_screen_shader_material.shader = crt_shader
	computer_screen_shader_material.set_shader_parameter("crt_power", 0.0)
	var screen_overlay := MeshInstance3D.new()
	screen_overlay.name = "ImportedCRTGlassOverlay"
	screen_overlay.mesh = overlay_mesh
	screen_overlay.material_override = computer_screen_shader_material
	screen_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	imported_set.add_child(screen_overlay)
	print("Mobile CRT fast path: created fitted screen cap without scanning 497,250 source triangles.")
	return true

func _setup_imported_computer_screen_surface(imported_set: Node3D, use_new_model_profile: bool = false) -> bool:
	if _should_use_mobile_asset_budget() and use_new_model_profile:
		return _setup_mobile_computer_screen_overlay(imported_set)
	# Extract the actual CRT glass triangles from the imported high-poly computer mesh.
	# The mesh is densely tessellated, so use a small degeneracy threshold rather than
	# discarding valid sub-millimeter triangles from the screen surface.
	var mesh_nodes: Array[Node] = []
	if imported_set is MeshInstance3D:
		mesh_nodes.append(imported_set)
	mesh_nodes.append_array(imported_set.find_children("*", "MeshInstance3D", true, false))

	for mesh_node in mesh_nodes:
		var source_mesh := mesh_node as MeshInstance3D
		if source_mesh == null or not (source_mesh.mesh is ArrayMesh):
			continue
		# All screen-region measurements are expressed in imported_set local space.
		# The old code filtered root-space coordinates against mesh-local vertices,
		# then parented the overlay under that transformed mesh; this displaced the
		# blue cap off the CRT glass on the phone build.
		var mesh_to_imported := Transform3D.IDENTITY
		var transform_cursor: Node = source_mesh
		while transform_cursor != imported_set:
			if not (transform_cursor is Node3D):
				break
			mesh_to_imported = (transform_cursor as Node3D).transform * mesh_to_imported
			transform_cursor = transform_cursor.get_parent()
		if transform_cursor != imported_set:
			continue
		var source_array_mesh := source_mesh.mesh as ArrayMesh
		for surface_index in range(source_array_mesh.get_surface_count()):
			if source_array_mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var source_arrays: Array = source_array_mesh.surface_get_arrays(surface_index)
			var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
			var source_uvs: PackedVector2Array = source_arrays[Mesh.ARRAY_TEX_UV]
			var source_indices: PackedInt32Array = source_arrays[Mesh.ARRAY_INDEX]
			if source_vertices.is_empty() or source_uvs.size() != source_vertices.size():
				continue
			if not source_indices.is_empty() and source_indices.size() % 3 != 0:
				continue
			if source_indices.is_empty() and source_vertices.size() % 3 != 0:
				continue

			# Keep the two winding directions separate while scanning. A GLTF importer
			# may reverse all faces; choosing the dominant direction handles that
			# without adding the small set of back-facing edge triangles.
			var positive_vertices := PackedVector3Array()
			var positive_normals := PackedVector3Array()
			var positive_uvs := PackedVector2Array()
			var negative_vertices := PackedVector3Array()
			var negative_normals := PackedVector3Array()
			var negative_uvs := PackedVector2Array()
			var positive_triangle_count := 0
			var negative_triangle_count := 0

			var triangle_limit := source_indices.size() if not source_indices.is_empty() else source_vertices.size()
			for triangle_start in range(0, triangle_limit - 2, 3):
				var index_a := source_indices[triangle_start] if not source_indices.is_empty() else triangle_start
				var index_b := source_indices[triangle_start + 1] if not source_indices.is_empty() else triangle_start + 1
				var index_c := source_indices[triangle_start + 2] if not source_indices.is_empty() else triangle_start + 2
				if index_a < 0 or index_b < 0 or index_c < 0:
					continue
				if index_a >= source_vertices.size() or index_b >= source_vertices.size() or index_c >= source_vertices.size():
					continue

				var vertex_a := mesh_to_imported * source_vertices[index_a]
				var vertex_b := mesh_to_imported * source_vertices[index_b]
				var vertex_c := mesh_to_imported * source_vertices[index_c]
				var face_cross := (vertex_b - vertex_a).cross(vertex_c - vertex_a)
				if face_cross.length_squared() < 0.000000000000000001:
					continue
				var face_normal := face_cross.normalized()
				if absf(face_normal.z) < 0.78:
					continue
				var center := (vertex_a + vertex_b + vertex_c) / 3.0
				# The replacement is a single combined mesh. Its CRT is the broad
				# +Z-facing plane measured at Z≈-0.133; use its own glass bounds.
				if use_new_model_profile:
					if face_normal.z < 0.90:
						continue
					if center.x < -0.18 or center.x > 0.46:
						continue
					if center.y < 0.18 or center.y > 0.55:
						continue
					if center.z < -0.15 or center.z > -0.11:
						continue
				else:
					if center.x < -0.275 or center.x > 0.025:
						continue
					if center.y < 0.245 or center.y > 0.475 or center.z < 0.06:
						continue

				var outward_normal := face_normal
				if face_normal.z >= 0.0:
					positive_vertices.append(vertex_a + outward_normal * 0.001)
					positive_vertices.append(vertex_b + outward_normal * 0.001)
					positive_vertices.append(vertex_c + outward_normal * 0.001)
					positive_normals.append(outward_normal)
					positive_normals.append(outward_normal)
					positive_normals.append(outward_normal)
					positive_uvs.append(source_uvs[index_a])
					positive_uvs.append(source_uvs[index_b])
					positive_uvs.append(source_uvs[index_c])
					positive_triangle_count += 1
				else:
					outward_normal = -face_normal
					negative_vertices.append(vertex_a + outward_normal * 0.001)
					negative_vertices.append(vertex_b + outward_normal * 0.001)
					negative_vertices.append(vertex_c + outward_normal * 0.001)
					negative_normals.append(outward_normal)
					negative_normals.append(outward_normal)
					negative_normals.append(outward_normal)
					negative_uvs.append(source_uvs[index_a])
					negative_uvs.append(source_uvs[index_b])
					negative_uvs.append(source_uvs[index_c])
					negative_triangle_count += 1

			var screen_vertices := PackedVector3Array()
			var screen_normals := PackedVector3Array()
			var screen_uvs := PackedVector2Array()
			var selected_triangle_count := 0
			if positive_triangle_count >= negative_triangle_count:
				screen_vertices = positive_vertices
				screen_normals = positive_normals
				screen_uvs = positive_uvs
				selected_triangle_count = positive_triangle_count
			else:
				screen_vertices = negative_vertices
				screen_normals = negative_normals
				screen_uvs = negative_uvs
				selected_triangle_count = negative_triangle_count
			if selected_triangle_count == 0:
				continue

			# The imported CRT mesh is curved and split into several small surfaces.
			# Triangle filtering can leave pinholes or jagged missing islands on mobile.
			# Add one continuous glass cap slightly in front of the selected glass face.
			var screen_face_max_z := -INF
			for vertex in screen_vertices:
				screen_face_max_z = maxf(screen_face_max_z, vertex.z)
			var cap_z := screen_face_max_z + 0.002
			# Keep a continuous cap over the complete display so mobile rendering
			# cannot leave dark slivers at either edge of the curved glass.
			var cap_min_x := -0.278
			var cap_max_x := 0.028
			var cap_min_y := 0.242
			var cap_max_y := 0.478
			if use_new_model_profile:
				cap_min_x = -0.17
				cap_max_x = 0.455
				cap_min_y = 0.194
				cap_max_y = 0.543
			var cap_vertices := PackedVector3Array([
				Vector3(cap_min_x, cap_min_y, cap_z),
				Vector3(cap_max_x, cap_min_y, cap_z),
				Vector3(cap_min_x, cap_max_y, cap_z),
				Vector3(cap_max_x, cap_min_y, cap_z),
				Vector3(cap_max_x, cap_max_y, cap_z),
				Vector3(cap_min_x, cap_max_y, cap_z)
			])
			var cap_uvs := PackedVector2Array([
				Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 0.0),
				Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)
			])
			for cap_index in range(cap_vertices.size()):
				screen_vertices.append(cap_vertices[cap_index])
				screen_normals.append(Vector3(0.0, 0.0, 1.0))
				screen_uvs.append(cap_uvs[cap_index])

			var overlay_arrays: Array = []
			overlay_arrays.resize(Mesh.ARRAY_MAX)
			overlay_arrays[Mesh.ARRAY_VERTEX] = screen_vertices
			overlay_arrays[Mesh.ARRAY_NORMAL] = screen_normals
			overlay_arrays[Mesh.ARRAY_TEX_UV] = screen_uvs
			var overlay_mesh := ArrayMesh.new()
			overlay_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, overlay_arrays)
			if overlay_mesh.get_surface_count() == 0:
				continue

			var crt_shader := Shader.new()
			crt_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float crt_power : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float scanline = 0.975 + 0.025 * sin(UV.y * 480.0);
	vec3 off_color = vec3(0.003, 0.007, 0.010);
	vec3 live_color = vec3(0.08, 0.28, 0.52) * scanline;
	ALBEDO = mix(off_color, live_color, crt_power);
	EMISSION = vec3(0.05, 0.20, 0.42) * crt_power;
}
"""
			computer_screen_shader_material = ShaderMaterial.new()
			computer_screen_shader_material.shader = crt_shader
			computer_screen_shader_material.set_shader_parameter("crt_power", 0.0)

			var screen_overlay := MeshInstance3D.new()
			screen_overlay.name = "ImportedCRTGlassOverlay"
			screen_overlay.mesh = overlay_mesh
			screen_overlay.material_override = computer_screen_shader_material
			screen_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			imported_set.add_child(screen_overlay)
			return true

	push_warning("Imported computer CRT glass could not be isolated; the uploaded computer remains visible, but its screen surface has no interactive CRT overlay.")
	return false


func _set_crt_shader_power(value: float) -> void:
	if computer_screen_shader_material != null:
		computer_screen_shader_material.set_shader_parameter("crt_power", value)


func _set_computer_screen_power(is_on: bool, animate: bool = true) -> void:
	# Repeated animated requests must not restart an in-progress transition.
	# Non-animated calls always synchronize the material and light exactly.
	if computer_screen_is_on == is_on and animate:
		return
	computer_screen_is_on = is_on
	if computer_screen_tween != null and computer_screen_tween.is_running():
		computer_screen_tween.kill()
	if computer_screen_light_tween != null and computer_screen_light_tween.is_running():
		computer_screen_light_tween.kill()

	if computer_screen_shader_material != null:
		var current_power := clampf(float(computer_screen_shader_material.get_shader_parameter("crt_power")), 0.0, 1.0)
		if not animate:
			computer_screen_shader_material.set_shader_parameter("crt_power", 1.0 if is_on else 0.0)
		else:
			computer_screen_tween = create_tween()
			if is_on and current_power <= 0.02:
				# Play the CRT boot flicker only when waking from a genuinely dark screen.
				computer_screen_shader_material.set_shader_parameter("crt_power", 0.0)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.0, 0.72, 0.08)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.72, 0.18, 0.045)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.18, 0.92, 0.10)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.92, 1.0, 0.24)
			elif is_on:
				# Resume from the current brightness if a shutdown was interrupted.
				computer_screen_tween.tween_method(_set_crt_shader_power, current_power, 1.0, maxf(0.08, 0.24 * (1.0 - current_power)))
			else:
				# Fade from the actual current value; never flash back to full power on shutdown.
				computer_screen_tween.tween_method(_set_crt_shader_power, current_power, 0.0, maxf(0.05, 0.22 * current_power))
	elif computer_screen_material != null:
		computer_screen_material.emission_enabled = true
		var current_emission := maxf(computer_screen_material.emission_energy_multiplier, 0.0)
		var normalized_emission := clampf(current_emission / 1.15, 0.0, 1.0)
		if not animate:
			computer_screen_material.emission_energy_multiplier = 1.15 if is_on else 0.0
		else:
			computer_screen_tween = create_tween()
			if is_on and current_emission <= 0.02:
				computer_screen_material.emission_energy_multiplier = 0.0
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.72, 0.08)
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.18, 0.045)
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.92, 0.10)
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 1.15, 0.24)
			elif is_on:
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 1.15, maxf(0.08, 0.24 * (1.0 - normalized_emission)))
			else:
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.0, maxf(0.05, 0.22 * normalized_emission))

	if computer_screen_light != null:
		var target_light_energy := 0.22 if is_on else 0.0
		if not animate:
			computer_screen_light.light_energy = target_light_energy
		else:
			computer_screen_light_tween = create_tween()
			computer_screen_light_tween.tween_property(computer_screen_light, "light_energy", target_light_energy, 0.42 if is_on else 0.20)


func _setup_imported_computer_set_visual() -> void:
	# The uploaded computer is mandatory. Retire the procedural computer visuals
	# before checking/loading the GLB so a missing or broken import can never
	# silently present the obsolete monitor as though the replacement succeeded.
	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	if desk == null:
		push_error("Required uploaded computer model cannot be attached: BedroomFurniture/Desk is missing.")
		return
	var legacy_monitor := desk.get_node_or_null("ComputerMonitor") as Node3D
	if legacy_monitor != null:
		legacy_monitor.visible = false
	# Retire legacy input-device geometry at every depth. Imported desk assets
	# and older scene revisions may wrap the keyboard/mouse meshes in Node3D
	# containers, so inspecting only direct MeshInstance3D children is unsafe.
	for legacy_input in desk.find_children("*", "Node3D", true, false):
		var visual_name := str(legacy_input.name)
		if visual_name == "Keyboard" or visual_name == "Mouse" or visual_name.begins_with("Key_") or visual_name.begins_with("Mouse"):
			legacy_input.visible = false
	if not ResourceLoader.exists(COMPUTER_SET_MODEL_PATH):
		push_error("Required uploaded computer model is missing: " + COMPUTER_SET_MODEL_PATH)
		return
	var selected_computer_model_path := COMPUTER_SET_MODEL_PATH
	var use_new_model_profile := true
	var computer_scene := load(selected_computer_model_path) as PackedScene
	if computer_scene == null:
		push_error("Uploaded computer model could not be loaded: " + selected_computer_model_path)
		return
	var computer_set := computer_scene.instantiate() as Node3D
	if computer_set == null:
		push_error("Required uploaded computer model has no Node3D root: " + COMPUTER_SET_MODEL_PATH)
		return

	var computer_mesh_nodes: Array[Node] = []
	if computer_set is MeshInstance3D:
		computer_mesh_nodes.append(computer_set)
	computer_mesh_nodes.append_array(computer_set.find_children("*", "MeshInstance3D", true, false))
	var computer_triangle_count := 0
	for mesh_node in computer_mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			if mesh_instance.mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var surface_arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			if surface_arrays.size() <= Mesh.ARRAY_VERTEX:
				continue
			var surface_indices = surface_arrays[Mesh.ARRAY_INDEX]
			if surface_indices is PackedInt32Array and not surface_indices.is_empty():
				computer_triangle_count += int(surface_indices.size() / 3)
			else:
				var surface_vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
				computer_triangle_count += int(surface_vertices.size() / 3)
	if computer_triangle_count <= 0:
		computer_set.free()
		push_error("Uploaded computer model contains no triangle geometry.")
		return
	if _should_use_mobile_asset_budget() and computer_triangle_count > MOBILE_COMPUTER_TRIANGLE_BUDGET:
		# Keep the uploaded model visible on mobile. A hard budget rejection here
		# used to free the only replacement after the legacy monitor had already
		# been hidden, leaving the desk with no computer at all. Treat the budget
		# as a profiling warning; optimize the source asset only after measuring
		# an actual frame-time or memory regression on the target device.
		push_warning("Uploaded computer exceeds the preferred mobile geometry budget (%d / %d triangles); keeping the replacement visible pending device profiling." % [
			computer_triangle_count, MOBILE_COMPUTER_TRIANGLE_BUDGET
		])

	# Keep the vintage computer set visually coherent on mobile: retain authored
	# texture maps, but remove metallic hotspots and gently unify the base tint.
	for mesh_node in computer_mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if source_material == null:
				continue
			var unified_material := source_material.duplicate() as BaseMaterial3D
			if unified_material == null:
				continue
			unified_material.metallic = 0.0
			unified_material.roughness = maxf(unified_material.roughness, 0.78)
			unified_material.albedo_color = unified_material.albedo_color * Color(1.0, 0.985, 0.96, 1.0)
			mesh_instance.set_surface_override_material(surface_index, unified_material)
	print("Uploaded computer model accepted: %d triangles." % computer_triangle_count)

	computer_set.name = "ImportedVintageComputerSet"
	computer_set.set_meta("source_model_path", selected_computer_model_path)
	computer_set.set_meta("uses_new_computer_profile", true)
	computer_set.position = Vector3(COMPUTER_SET_ALIGNMENT_X, COMPUTER_SET_TABLETOP_Y, COMPUTER_SET_DEPTH_ALIGNMENT_Z)
	computer_set.scale = COMPUTER_SET_SCALE

	# Desk collision and ComputerInteraction stay active; only the old visuals were retired above.

	# ComputerInteraction is fitted to the extracted CRT glass below, after
	# the overlay mesh has been generated. Never use the whole GLB bounds here:
	# that would include the keyboard/mouse and swallow the tabletop target.

	# Keep the soft blue screen spill off until the player opens the computer.
	desk.add_child(computer_set)
	if computer_screen_light == null:
		computer_screen_light = OmniLight3D.new()
		computer_screen_light.name = "ComputerScreenLight"
		desk.add_child(computer_screen_light)
	# Repositioned from measured CRT bounds in _fit_computer_interaction_to_crt_glass().
	computer_screen_light.position = Vector3(0.02, 1.43, 0.30)
	computer_screen_light.light_color = Color(0.34, 0.66, 0.76, 1.0)
	computer_screen_light.light_energy = 0.0
	computer_screen_light.omni_range = 0.82
	computer_screen_light.shadow_enabled = false
	if not _setup_imported_computer_screen_surface(computer_set, use_new_model_profile):
		# Keep the imported computer as the single visible assembly. Restoring the
		# old scene-authored monitor here stacked two CRTs in the same position and
		# made the uploaded model appear not to have replaced the old one.
		push_warning("Imported computer screen surface was not isolated; keeping the uploaded computer visible without restoring the legacy CRT.")
	if not _fit_computer_interaction_to_crt_glass(computer_set, desk):
		push_error("Computer interaction target could not be fitted to the imported CRT glass.")
		var failed_target := desk.get_node_or_null("ComputerInteraction") as Area3D
		if failed_target != null:
			failed_target.monitoring = false


func _fit_computer_interaction_to_crt_glass(computer_set: Node3D, desk: Node3D) -> bool:
	var interaction := desk.get_node_or_null("ComputerInteraction") as Area3D
	if interaction == null:
		return false
	var overlays := computer_set.find_children("ImportedCRTGlassOverlay", "MeshInstance3D", true, false)
	if overlays.is_empty():
		return false
	var overlay := overlays[0] as MeshInstance3D
	if overlay == null or overlay.mesh == null:
		return false
	var glass_bounds := _compute_visible_mesh_bounds_in_space([overlay], desk)
	if glass_bounds.size.x <= 0.05 or glass_bounds.size.y <= 0.05:
		return false
	# The overlay is the measured glass surface itself. Centre the screen light
	# on that face so blue spill covers the display instead of one corner.
	if computer_screen_light != null:
		computer_screen_light.position = glass_bounds.get_center() + Vector3(0.0, 0.0, 0.24)
	# Add a modest border and enough depth for mobile interaction.
	return _apply_interaction_area_bounds(
		interaction,
		glass_bounds.position + glass_bounds.size * 0.5,
		glass_bounds.size,
		Vector3(0.12, 0.045, 0.18),
		3.4
	)


func _find_imported_array_mesh(root: Node3D) -> MeshInstance3D:
	if root is MeshInstance3D and (root as MeshInstance3D).mesh is ArrayMesh:
		return root as MeshInstance3D
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh is ArrayMesh:
			return mesh_instance
	return null


func _compact_imported_vertex_array(source_array: Variant, used_vertices: PackedInt32Array, source_vertex_count: int) -> Variant:
	# Compact per-vertex attributes as well as POSITION. Without this, each
	# split mesh would retain a duplicate of the whole source vertex/UV buffers.
	if source_vertex_count <= 0:
		return source_array
	match typeof(source_array):
		TYPE_PACKED_VECTOR2_ARRAY:
			var source_vector2: PackedVector2Array = source_array
			if source_vector2.size() != source_vertex_count:
				return source_array
			var compact_vector2 := PackedVector2Array()
			compact_vector2.resize(used_vertices.size())
			for i in range(used_vertices.size()):
				compact_vector2[i] = source_vector2[used_vertices[i]]
			return compact_vector2
		TYPE_PACKED_VECTOR3_ARRAY:
			var source_vector3: PackedVector3Array = source_array
			if source_vector3.size() != source_vertex_count:
				return source_array
			var compact_vector3 := PackedVector3Array()
			compact_vector3.resize(used_vertices.size())
			for i in range(used_vertices.size()):
				compact_vector3[i] = source_vector3[used_vertices[i]]
			return compact_vector3
		TYPE_PACKED_FLOAT32_ARRAY:
			var source_floats: PackedFloat32Array = source_array
			if source_floats.size() % source_vertex_count != 0:
				return source_array
			var float_stride := int(source_floats.size() / source_vertex_count)
			if float_stride <= 0:
				return source_array
			var compact_floats := PackedFloat32Array()
			compact_floats.resize(used_vertices.size() * float_stride)
			for i in range(used_vertices.size()):
				var source_offset := used_vertices[i] * float_stride
				var target_offset := i * float_stride
				for component in range(float_stride):
					compact_floats[target_offset + component] = source_floats[source_offset + component]
			return compact_floats
		TYPE_PACKED_INT32_ARRAY:
			var source_ints: PackedInt32Array = source_array
			if source_ints.size() % source_vertex_count != 0:
				return source_array
			var int_stride := int(source_ints.size() / source_vertex_count)
			if int_stride <= 0:
				return source_array
			var compact_ints := PackedInt32Array()
			compact_ints.resize(used_vertices.size() * int_stride)
			for i in range(used_vertices.size()):
				var source_offset := used_vertices[i] * int_stride
				var target_offset := i * int_stride
				for component in range(int_stride):
					compact_ints[target_offset + component] = source_ints[source_offset + component]
			return compact_ints
		TYPE_PACKED_COLOR_ARRAY:
			var source_colors: PackedColorArray = source_array
			if source_colors.size() != source_vertex_count:
				return source_array
			var compact_colors := PackedColorArray()
			compact_colors.resize(used_vertices.size())
			for i in range(used_vertices.size()):
				compact_colors[i] = source_colors[used_vertices[i]]
			return compact_colors
	return source_array

func _build_imported_mesh_partition(source_mesh: ArrayMesh, model_kind: String, partition: String) -> ArrayMesh:
	var output_mesh := ArrayMesh.new()
	var wardrobe_bounds := source_mesh.get_aabb()
	for surface_index in range(source_mesh.get_surface_count()):
		if source_mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var source_arrays: Array = source_mesh.surface_get_arrays(surface_index)
		if source_arrays.size() <= Mesh.ARRAY_INDEX or typeof(source_arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY:
			continue
		var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
		if source_vertices.is_empty():
			continue
		var source_indices := PackedInt32Array()
		if typeof(source_arrays[Mesh.ARRAY_INDEX]) == TYPE_PACKED_INT32_ARRAY:
			source_indices = source_arrays[Mesh.ARRAY_INDEX]
		var index_count := source_indices.size() if not source_indices.is_empty() else source_vertices.size()
		if index_count < 3 or index_count % 3 != 0:
			continue

		var kept_indices := PackedInt32Array()
		for triangle_start in range(0, index_count, 3):
			var index_a: int = source_indices[triangle_start] if not source_indices.is_empty() else triangle_start
			var index_b: int = source_indices[triangle_start + 1] if not source_indices.is_empty() else triangle_start + 1
			var index_c: int = source_indices[triangle_start + 2] if not source_indices.is_empty() else triangle_start + 2
			if index_a < 0 or index_b < 0 or index_c < 0 or index_a >= source_vertices.size() or index_b >= source_vertices.size() or index_c >= source_vertices.size():
				continue
			var vertex_a := source_vertices[index_a]
			var vertex_b := source_vertices[index_b]
			var vertex_c := source_vertices[index_c]
			var triangle_center := (vertex_a + vertex_b + vertex_c) / 3.0
			var selected := false
			if model_kind == "door":
				var is_leaf := absf(triangle_center.x) < 0.195 and triangle_center.y > 0.06 and triangle_center.y < 1.03
				selected = is_leaf if partition == "door_leaf" else not is_leaf
			elif model_kind == "wardrobe":
				var normalized_x := (triangle_center.x - wardrobe_bounds.position.x) / maxf(wardrobe_bounds.size.x, 0.0001)
				var normalized_y := (triangle_center.y - wardrobe_bounds.position.y) / maxf(wardrobe_bounds.size.y, 0.0001)
				var normalized_z := (triangle_center.z - wardrobe_bounds.position.z) / maxf(wardrobe_bounds.size.z, 0.0001)
				# The uploaded wardrobe is a single merged mesh. Extract the entire
				# front leaf volume, including the rear faces and bevels. The old 0.55
				# threshold omitted those back faces; they remained on the fixed body
				# and visually prevented the doors from opening.
				var in_leaf_height := normalized_y > 0.10 and normalized_y < 0.94
				var in_front_band := normalized_z > 0.50
				var is_left_leaf := in_leaf_height and in_front_band and normalized_x < 0.48
				var is_right_leaf := in_leaf_height and in_front_band and normalized_x > 0.52
				if partition == "wardrobe_left_door":
					selected = is_left_leaf
				elif partition == "wardrobe_right_door":
					selected = is_right_leaf
				else:
					selected = not (is_left_leaf or is_right_leaf)
			if selected:
				kept_indices.append(index_a)
				kept_indices.append(index_b)
				kept_indices.append(index_c)
		if kept_indices.is_empty():
			continue

		# Re-index only vertices referenced by this partition. This avoids four
		# copies of the clock's full 76k-vertex source buffer.
		var source_to_compact: Dictionary = {}
		var used_vertices := PackedInt32Array()
		var compact_indices := PackedInt32Array()
		for source_index in kept_indices:
			var compact_index: int
			if source_to_compact.has(source_index):
				compact_index = int(source_to_compact[source_index])
			else:
				compact_index = used_vertices.size()
				source_to_compact[source_index] = compact_index
				used_vertices.append(source_index)
			compact_indices.append(compact_index)

		var transformed_arrays: Array = source_arrays.duplicate()
		for array_index in range(transformed_arrays.size()):
			if array_index == Mesh.ARRAY_INDEX:
				continue
			transformed_arrays[array_index] = _compact_imported_vertex_array(source_arrays[array_index], used_vertices, source_vertices.size())
		transformed_arrays[Mesh.ARRAY_INDEX] = compact_indices

		var transformed_vertices := PackedVector3Array()
		transformed_vertices.resize(used_vertices.size())
		for compact_vertex_index in range(used_vertices.size()):
			var source_vertex := source_vertices[used_vertices[compact_vertex_index]]
			var transformed_vertex: Vector3
			if model_kind == "door":
				transformed_vertex = Vector3(
					source_vertex.x * REAR_DOOR_MODEL_SCALE.x + REAR_DOOR_FRAME_CENTER_X,
					source_vertex.y * REAR_DOOR_MODEL_SCALE.y + REAR_DOOR_FRAME_CENTER_Y,
					source_vertex.z * REAR_DOOR_MODEL_SCALE.z
				)
			else:
				transformed_vertex = source_vertex
			transformed_vertices[compact_vertex_index] = transformed_vertex
		transformed_arrays[Mesh.ARRAY_VERTEX] = transformed_vertices

		if transformed_arrays.size() > Mesh.ARRAY_NORMAL and typeof(transformed_arrays[Mesh.ARRAY_NORMAL]) == TYPE_PACKED_VECTOR3_ARRAY:
			var source_normals: PackedVector3Array = transformed_arrays[Mesh.ARRAY_NORMAL]
			if source_normals.size() == used_vertices.size():
				var transformed_normals := PackedVector3Array()
				transformed_normals.resize(source_normals.size())
				for normal_index in range(source_normals.size()):
					var source_normal := source_normals[normal_index]
					var transformed_normal: Vector3
					if model_kind == "door":
						transformed_normal = Vector3(
							source_normal.x / REAR_DOOR_MODEL_SCALE.x,
							source_normal.y / REAR_DOOR_MODEL_SCALE.y,
							source_normal.z / REAR_DOOR_MODEL_SCALE.z
						).normalized()
					else:
						transformed_normal = source_normal
					transformed_normals[normal_index] = transformed_normal
				transformed_arrays[Mesh.ARRAY_NORMAL] = transformed_normals

		if transformed_arrays.size() > Mesh.ARRAY_TANGENT and typeof(transformed_arrays[Mesh.ARRAY_TANGENT]) == TYPE_PACKED_FLOAT32_ARRAY:
			var source_tangents: PackedFloat32Array = transformed_arrays[Mesh.ARRAY_TANGENT]
			if source_tangents.size() == used_vertices.size() * 4:
				var transformed_tangents := PackedFloat32Array()
				transformed_tangents.resize(source_tangents.size())
				for tangent_index in range(used_vertices.size()):
					var tangent_offset := tangent_index * 4
					var source_tangent := Vector3(source_tangents[tangent_offset], source_tangents[tangent_offset + 1], source_tangents[tangent_offset + 2])
					var transformed_tangent: Vector3
					if model_kind == "door":
						transformed_tangent = Vector3(
							source_tangent.x * REAR_DOOR_MODEL_SCALE.x,
							source_tangent.y * REAR_DOOR_MODEL_SCALE.y,
							source_tangent.z * REAR_DOOR_MODEL_SCALE.z
						).normalized()
					else:
						transformed_tangent = source_tangent
					transformed_tangents[tangent_offset] = transformed_tangent.x
					transformed_tangents[tangent_offset + 1] = transformed_tangent.y
					transformed_tangents[tangent_offset + 2] = transformed_tangent.z
					transformed_tangents[tangent_offset + 3] = source_tangents[tangent_offset + 3]
				transformed_arrays[Mesh.ARRAY_TANGENT] = transformed_tangents

		var normals_are_valid := false
		if transformed_arrays.size() > Mesh.ARRAY_NORMAL and typeof(transformed_arrays[Mesh.ARRAY_NORMAL]) == TYPE_PACKED_VECTOR3_ARRAY:
			var final_normals: PackedVector3Array = transformed_arrays[Mesh.ARRAY_NORMAL]
			normals_are_valid = final_normals.size() == transformed_vertices.size()
		if not normals_are_valid:
			transformed_arrays[Mesh.ARRAY_NORMAL] = _generate_partition_smooth_normals(transformed_vertices, compact_indices)

		var output_surface_index := output_mesh.get_surface_count()
		output_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, transformed_arrays)
		var surface_material := source_mesh.surface_get_material(surface_index)
		if output_mesh.get_surface_count() > output_surface_index and surface_material != null:
			output_mesh.surface_set_material(output_surface_index, surface_material)
	if output_mesh.get_surface_count() > 0:
		output_mesh.regen_normal_maps()
	return output_mesh

func _brighten_imported_door_materials(mesh: ArrayMesh) -> void:
	if mesh == null:
		return
	for surface_index in range(mesh.get_surface_count()):
		var source_material := mesh.surface_get_material(surface_index) as BaseMaterial3D
		if source_material == null:
			continue
		var readable_material := source_material.duplicate() as BaseMaterial3D
		if readable_material == null:
			continue
		# The uploaded door's baked wood reads almost black in the mobile room.
		# Lift the texture and warm the material without turning the door emissive.
		var source_color := readable_material.albedo_color
		readable_material.albedo_color = Color(
			minf(1.0, maxf(source_color.r * 1.45, 0.48)),
			minf(1.0, maxf(source_color.g * 1.32, 0.30)),
			minf(1.0, maxf(source_color.b * 1.18, 0.19)),
			source_color.a
		)
		var source_texture := readable_material.albedo_texture as Texture2D
		if source_texture != null:
			var source_image := source_texture.get_image()
			if source_image != null and not source_image.is_empty():
				if source_image.is_compressed():
					source_image.decompress()
				source_image.adjust_bcs(1.55, 0.92, 1.0)
				readable_material.albedo_texture = ImageTexture.create_from_image(source_image)
		readable_material.metallic = 0.0
		readable_material.roughness = maxf(readable_material.roughness, 0.78)
		readable_material.metallic_specular = 0.12
		mesh.surface_set_material(surface_index, readable_material)


func _setup_imported_rear_door_visual() -> void:
	var door_root := get_node_or_null("BedroomFurniture/RearDoor") as Node3D
	# Hide obsolete visuals before loading; preserve collision and interaction.
	if door_root != null:
		for legacy_path in ["Frame", "Hinge/Panel", "Hinge/Handle"]:
			var legacy_visual := door_root.get_node_or_null(legacy_path) as MeshInstance3D
			if legacy_visual != null:
				legacy_visual.visible = false
	var hinge := get_node_or_null("BedroomFurniture/RearDoor/Hinge") as Node3D
	if door_root == null or hinge == null:
		push_error("Rear door hierarchy is missing; obsolete door visuals remain disabled.")
		return
	if not ResourceLoader.exists(REAR_DOOR_MODEL_PATH):
		push_error("Required rear door model is missing: " + REAR_DOOR_MODEL_PATH)
		return
	var packed_scene := load(REAR_DOOR_MODEL_PATH) as PackedScene
	if packed_scene == null:
		push_error("Rear door GLB could not be loaded; obsolete door visuals remain disabled.")
		return
	var imported_root := packed_scene.instantiate() as Node3D
	if imported_root == null:
		push_error("Rear door GLB has no Node3D root; obsolete door visuals remain disabled.")
		return
	var source_instance := _find_imported_array_mesh(imported_root)
	if source_instance == null:
		imported_root.free()
		push_error("Rear door GLB has no ArrayMesh; obsolete door visuals remain disabled.")
		return

	var source_mesh := (source_instance.mesh as ArrayMesh).duplicate() as ArrayMesh
	for surface_index in range(source_mesh.get_surface_count()):
		if source_mesh.surface_get_material(surface_index) == null:
			var active_material := source_instance.get_active_material(surface_index)
			if active_material != null:
				source_mesh.surface_set_material(surface_index, active_material)
	_brighten_imported_door_materials(source_mesh)
	var frame_mesh := _build_imported_mesh_partition(source_mesh, "door", "door_frame")
	var leaf_mesh := _build_imported_mesh_partition(source_mesh, "door", "door_leaf")
	imported_root.free()
	if frame_mesh.get_surface_count() == 0 or leaf_mesh.get_surface_count() == 0:
		push_error("Rear door mesh separation failed; obsolete door visuals remain disabled.")
		return

	# Derive the frame transform from the actual structural gap. This avoids
	# accumulated parent-scale and hand-tuned offset errors when the room changes.
	var left_wall_collision := get_node_or_null("Room/BackWallLeft/Collision") as CollisionShape3D
	var right_wall_collision := get_node_or_null("Room/BackWallRight/Collision") as CollisionShape3D
	var header_collision := get_node_or_null("Room/DoorHeader/Collision") as CollisionShape3D
	if left_wall_collision == null or right_wall_collision == null or header_collision == null:
		push_error("Door aperture wall segments are missing; obsolete door visuals remain disabled.")
		return
	var left_shape := left_wall_collision.shape as BoxShape3D
	var right_shape := right_wall_collision.shape as BoxShape3D
	var header_shape := header_collision.shape as BoxShape3D
	if left_shape == null or right_shape == null or header_shape == null:
		push_error("Door aperture collision shapes are invalid; obsolete door visuals remain disabled.")
		return
	# Collision dimensions are local to Room, which is intentionally scaled
	# differently from BedroomFurniture. Convert each half-extent to world units
	# before deriving the aperture; omitting this was the source of the door/frame
	# mismatch (the back wall is scaled 0.68 on X).
	var left_wall_world_scale := left_wall_collision.global_transform.basis.get_scale()
	var right_wall_world_scale := right_wall_collision.global_transform.basis.get_scale()
	var header_world_scale := header_collision.global_transform.basis.get_scale()
	var opening_left := left_wall_collision.global_position.x + left_shape.size.x * absf(left_wall_world_scale.x) * 0.5
	var opening_right := right_wall_collision.global_position.x - right_shape.size.x * absf(right_wall_world_scale.x) * 0.5
	var opening_top := header_collision.global_position.y - header_shape.size.y * absf(header_world_scale.y) * 0.5
	var opening_center_z := (left_wall_collision.global_position.z + right_wall_collision.global_position.z) * 0.5
	var target_size_world := Vector3(opening_right - opening_left, opening_top, 0.16)
	var target_center_world := Vector3((opening_left + opening_right) * 0.5, opening_top * 0.5, opening_center_z)
	var frame_bounds := frame_mesh.get_aabb()
	if frame_bounds.size.x <= 0.001 or frame_bounds.size.y <= 0.001 or frame_bounds.size.z <= 0.001:
		push_error("Imported rear door frame bounds are invalid; obsolete door visuals remain disabled.")
		return
	var parent := door_root.get_parent() as Node3D
	if parent == null:
		push_error("Rear door parent transform is missing; obsolete door visuals remain disabled.")
		return
	var parent_scale := parent.global_transform.basis.get_scale()
	var local_target_size := Vector3(
		target_size_world.x / maxf(absf(parent_scale.x), 0.0001),
		target_size_world.y / maxf(absf(parent_scale.y), 0.0001),
		target_size_world.z / maxf(absf(parent_scale.z), 0.0001)
	)
	var fitted_scale := local_target_size / frame_bounds.size
	var frame_center := frame_bounds.position + frame_bounds.size * 0.5
	var leaf_bounds := leaf_mesh.get_aabb()
	var leaf_center := leaf_bounds.position + leaf_bounds.size * 0.5
	door_root.rotation = Vector3.ZERO
	door_root.scale = fitted_scale
	door_root.position = parent.to_local(target_center_world) - frame_center * fitted_scale
	door_frame_local_center = frame_center

	var frame_visual := MeshInstance3D.new()
	frame_visual.name = "ImportedRearDoorFrame"
	frame_visual.mesh = frame_mesh
	door_root.add_child(frame_visual)
	var leaf_visual := MeshInstance3D.new()
	leaf_visual.name = "ImportedRearDoorLeaf"
	leaf_visual.mesh = leaf_mesh
	leaf_visual.position = Vector3.ZERO
	# The source leaf is offset from the casing centre. Keep the casing aligned
	# to the wall opening, but counter-offset the locked leaf under its hinge so
	# its visible centre and collision body sit exactly in the doorway.
	hinge.position = frame_center - leaf_center
	hinge.rotation = Vector3.ZERO
	hinge.add_child(leaf_visual)

	# The rear door is permanently locked. Its collider follows the imported
	# leaf geometry, but the hinge is never allowed to swing open.
	var door_body := door_root.get_node_or_null("Hinge/DoorBody") as StaticBody3D
	var door_collision := door_root.get_node_or_null("Hinge/DoorBody/CollisionShape3D") as CollisionShape3D
	if door_body != null and door_collision != null and leaf_bounds.size.length_squared() > 0.000001:
		var fitted_collision := BoxShape3D.new()
		fitted_collision.size = leaf_bounds.size
		door_collision.shape = fitted_collision
		door_collision.position = Vector3.ZERO
		door_body.position = leaf_center
	var door_area := door_root.get_node_or_null("DoorInteraction") as Area3D
	if door_area != null:
		door_area.position = frame_center
	print("Rear door aperture fit: centre=%s size=%s; frame_centre=%s leaf_centre=%s" % [target_center_world, target_size_world, frame_center, leaf_center])

	for node_path in ["Frame", "Hinge/Panel", "Hinge/Handle"]:
		var legacy_visual := door_root.get_node_or_null(node_path) as MeshInstance3D
		if legacy_visual != null:
			legacy_visual.visible = false
	_keep_door_locked()


func _generate_partition_smooth_normals(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for triangle_start in range(0, indices.size(), 3):
		var index_a := indices[triangle_start]
		var index_b := indices[triangle_start + 1]
		var index_c := indices[triangle_start + 2]
		var face_normal := (vertices[index_b] - vertices[index_a]).cross(vertices[index_c] - vertices[index_a])
		if face_normal.length_squared() <= 1.0e-20:
			continue
		normals[index_a] = normals[index_a] + face_normal
		normals[index_b] = normals[index_b] + face_normal
		normals[index_c] = normals[index_c] + face_normal
	for vertex_index in range(normals.size()):
		if normals[vertex_index].length_squared() > 1.0e-20:
			normals[vertex_index] = normals[vertex_index].normalized()
		else:
			normals[vertex_index] = Vector3.UP
	return normals


func _tune_imported_clock_mesh_materials(mesh: ArrayMesh) -> void:
	if mesh == null:
		return
	for surface_index in range(mesh.get_surface_count()):
		var source_material := mesh.surface_get_material(surface_index) as BaseMaterial3D
		var readable_material := source_material.duplicate() as BaseMaterial3D if source_material != null else StandardMaterial3D.new()
		if readable_material == null:
			continue
		# The source clock textures are very dark on mobile Forward Mobile. Lift
		# both the material tint and its small albedo image; do not fake brightness
		# with emission, bloom, or an attached light.
		var source_color := readable_material.albedo_color
		readable_material.albedo_color = Color(
			minf(1.0, maxf(source_color.r * 2.05, 0.94)),
			minf(1.0, maxf(source_color.g * 1.92, 0.88)),
			minf(1.0, maxf(source_color.b * 1.72, 0.78)),
			source_color.a
		)
		var source_texture := readable_material.albedo_texture as Texture2D
		if source_texture != null:
			var source_image := source_texture.get_image()
			if source_image != null and not source_image.is_empty():
				if source_image.is_compressed():
					source_image.decompress()
				# Lift the source texture itself, not just its material tint. The previous
				# mild correction left dark baked pixels almost black on Adreno/Forward Mobile.
				source_image.adjust_bcs(2.05, 0.90, 1.06)
				for pixel_y in range(source_image.get_height()):
					for pixel_x in range(source_image.get_width()):
						var texel := source_image.get_pixel(pixel_x, pixel_y)
						texel.r = clampf(texel.r * 1.75 + 0.035, 0.0, 1.0)
						texel.g = clampf(texel.g * 1.75 + 0.030, 0.0, 1.0)
						texel.b = clampf(texel.b * 1.65 + 0.025, 0.0, 1.0)
						source_image.set_pixel(pixel_x, pixel_y, texel)
				readable_material.albedo_texture = ImageTexture.create_from_image(source_image)
		readable_material.metallic = 0.0
		readable_material.roughness = maxf(readable_material.roughness, 0.86)
		readable_material.metallic_specular = 0.08
		readable_material.emission_enabled = false
		readable_material.emission = Color.BLACK
		readable_material.emission_texture = null
		readable_material.emission_energy_multiplier = 0.0
		mesh.surface_set_material(surface_index, readable_material)


func _setup_imported_wall_clock_visual(wall_clock: MeshInstance3D, hands_root: Node3D) -> bool:
	if not ResourceLoader.exists(WALL_CLOCK_MODEL_PATH):
		push_error("Optimized wall clock model is missing: " + WALL_CLOCK_MODEL_PATH)
		return false
	var packed_scene := load(WALL_CLOCK_MODEL_PATH) as PackedScene
	if packed_scene == null:
		push_error("Optimized wall clock GLB could not be loaded.")
		return false
	var imported_root := packed_scene.instantiate() as Node3D
	if imported_root == null:
		push_error("Optimized wall clock GLB has no Node3D root.")
		return false
	var source_instance := _find_imported_array_mesh(imported_root)
	if source_instance == null:
		imported_root.free()
		push_error("Optimized wall clock GLB has no triangle ArrayMesh.")
		return false

	# This optimized export contains the textured case and dial as one mesh.
	# Its hands remain the scene's independent animated pivots; the old
	# coordinate-based splitter was designed for the superseded high-poly model.
	var source_mesh := (source_instance.mesh as ArrayMesh).duplicate() as ArrayMesh
	for surface_index in range(source_mesh.get_surface_count()):
		if source_mesh.surface_get_material(surface_index) == null:
			var active_material := source_instance.get_active_material(surface_index)
			if active_material != null:
				source_mesh.surface_set_material(surface_index, active_material)
	if source_mesh.get_surface_count() == 0:
		imported_root.free()
		push_error("Optimized wall clock has no renderable surfaces.")
		return false
	if clock_hour_hand == null or clock_minute_hand == null or clock_second_hand == null:
		imported_root.free()
		push_error("Clock hand pivots are missing; keeping the original clock.")
		return false

	var source_bounds := source_mesh.get_aabb()
	if source_bounds.size.x <= 0.001 or source_bounds.size.y <= 0.001 or source_bounds.size.z <= 0.001:
		imported_root.free()
		push_error("Optimized wall clock bounds are invalid.")
		return false
	var target_size := Vector3(0.84, 0.84, 0.08)
	if wall_clock.mesh != null:
		var legacy_body_bounds := wall_clock.mesh.get_aabb()
		if legacy_body_bounds.size.x > 0.001 and legacy_body_bounds.size.y > 0.001 and legacy_body_bounds.size.z > 0.001:
			target_size = Vector3(legacy_body_bounds.size.x, legacy_body_bounds.size.z, legacy_body_bounds.size.y)
	var fitted_scale := target_size / source_bounds.size
	var source_center := source_bounds.position + source_bounds.size * 0.5
	_tune_imported_clock_mesh_materials(source_mesh)

	var imported_body := MeshInstance3D.new()
	imported_body.name = "ImportedClockBody"
	imported_body.mesh = source_mesh
	# Counter-rotate the upright GLB to match the existing wall-clock mount.
	var body_rotation := Basis(Vector3.RIGHT, deg_to_rad(-90.0))
	imported_body.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	imported_body.scale = fitted_scale
	imported_body.position = -(body_rotation * (source_center * fitted_scale))
	wall_clock.mesh = null
	wall_clock.material_override = null
	wall_clock.add_child(imported_body)

	var legacy_face := wall_clock.get_node_or_null("ClockFace") as MeshInstance3D
	if legacy_face != null:
		legacy_face.visible = false
	for hand_path in ["ClockHands/HourHandPivot/HourHand", "ClockHands/MinuteHandPivot/MinuteHand", "ClockHands/SecondHandPivot/SecondHand"]:
		var hand_visual := wall_clock.get_node_or_null(hand_path) as MeshInstance3D
		if hand_visual != null:
			hand_visual.visible = true

	# Preserve the established 11:10 pose and animate the original hand pivots.
	hands_root.position = Vector3(0.0, 0.067, 0.0)
	clock_hour_base_degrees = 25.0
	clock_minute_base_degrees = -60.0
	clock_second_base_degrees = 0.0
	clock_hour_hand.rotation_degrees = Vector3(0.0, clock_hour_base_degrees, 0.0)
	clock_minute_hand.rotation_degrees = Vector3(0.0, clock_minute_base_degrees, 0.0)
	clock_second_hand.rotation_degrees = Vector3(0.0, clock_second_base_degrees, 0.0)

	var triangle_count := int(source_mesh.get_faces().size() / 3)
	imported_root.free()
	print("Optimized textured wall clock loaded: %d body triangles; original animated hand pivots retained." % triangle_count)
	return true


func _setup_wall_clock_visual() -> void:
	var wall_clock := get_node_or_null("BedroomFurniture/WallClock") as MeshInstance3D
	if wall_clock == null:
		push_error("Wall clock scene node is missing; optimized clock cannot be mounted.")
		return
	var hands_root := get_node_or_null("BedroomFurniture/WallClock/ClockHands") as Node3D
	if hands_root == null or clock_hour_hand == null or clock_minute_hand == null or clock_second_hand == null:
		push_error("Wall clock animation pivots are missing; keeping the original clock.")
		return
	# Keep the original visual intact until the optimized body is fully validated.
	if not _setup_imported_wall_clock_visual(wall_clock, hands_root):
		push_error("Optimized wall clock integration failed; retained the original clock instead of leaving a black/empty placeholder.")
		return


func _setup_imported_bedside_lamp_visual() -> void:
	# The uploaded bedside lamp is the active visual source; never silently
	# display the obsolete procedural lamp if this required asset is unavailable.
	# Disable the old lamp pieces immediately. If the imported model is
	# missing or malformed, never leave the outdated visual on screen.
	var furniture := get_node_or_null("BedroomFurniture") as Node3D
	if furniture != null:
		for visual_name in ["LampBase", "LampStem", "LampShade"]:
			var old_visual := furniture.get_node_or_null(visual_name) as MeshInstance3D
			if old_visual != null:
				old_visual.visible = false
	if not ResourceLoader.exists(BEDSIDE_LAMP_MODEL_PATH):
		push_error("Required bedside lamp model is missing: " + BEDSIDE_LAMP_MODEL_PATH)
		return
	if furniture == null:
		push_error("Bedside lamp model exists, but BedroomFurniture is missing.")
		return
	var lamp_scene := load(BEDSIDE_LAMP_MODEL_PATH) as PackedScene
	if lamp_scene == null:
		push_error("Required bedside lamp model could not be loaded: " + BEDSIDE_LAMP_MODEL_PATH)
		return
	var lamp_model := lamp_scene.instantiate() as Node3D
	if lamp_model == null:
		push_error("Required bedside lamp model has no Node3D root: " + BEDSIDE_LAMP_MODEL_PATH)
		return
	lamp_model.name = "ImportedBedsideLampModel"
	lamp_model.position = Vector3(-1.6625, 0.578, -0.3125)
	lamp_model.scale = BEDSIDE_LAMP_MODEL_SCALE

	# Preserve the imported PBR texture and leather/metal response.
	# The previous implementation made the entire single-material lamp emissive,
	# which turned the shade and base into one blown-out white shape in mobile WebGL.
	var mesh_nodes := lamp_model.find_children("*", "MeshInstance3D", true, false)
	var material_count := 0
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if source_material == null:
				continue
			var lamp_material := source_material.duplicate() as BaseMaterial3D
			if lamp_material == null:
				continue
			lamp_material.emission_enabled = false
			lamp_material.emission_energy_multiplier = 0.0
			mesh_instance.set_surface_override_material(surface_index, lamp_material)
			material_count += 1
	if material_count == 0:
		push_error("Bedside lamp has no compatible PBR material; refusing legacy lamp fallback.")
		return

	# A small separate bulb is the only emissive part. This keeps the shade's
	# texture visible and gives the switch a clear, localized visual response.
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.038
	bulb_mesh.height = 0.076
	bulb_mesh.radial_segments = 16
	bulb_mesh.rings = 8
	var bulb_material := StandardMaterial3D.new()
	bulb_material.albedo_color = Color(1.0, 0.62, 0.34, 1.0)
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1.0, 0.48, 0.18, 1.0)
	bulb_material.emission_energy_multiplier = LAMP_GLOW_ON_ENERGY
	bulb_material.roughness = 0.42
	imported_lamp_material = bulb_material
	var bulb_glow := MeshInstance3D.new()
	bulb_glow.name = "BedsideLampBulbGlow"
	bulb_glow.mesh = bulb_mesh
	bulb_glow.material_override = bulb_material
	bulb_glow.position = Vector3(-1.33, 1.01, -0.25)
	add_child(bulb_glow)

	# Replace only the old visible lamp pieces. The original light and interaction area stay active.
	for visual_name in ["LampBase", "LampStem", "LampShade"]:
		var old_visual := furniture.get_node_or_null(visual_name) as MeshInstance3D
		if old_visual != null:
			old_visual.visible = false
	furniture.add_child(lamp_model)
	var lamp_light := get_node_or_null("BedsideLampLight") as OmniLight3D
	if lamp_light != null:
		lamp_light.position = Vector3(-1.33, 1.01, -0.25)


func _compute_visible_mesh_bounds_in_space(visual_roots: Array[Node3D], target_space: Node3D) -> AABB:
	if target_space == null:
		return AABB()
	target_space.force_update_transform()
	var found_mesh := false
	var bounds := AABB()
	for visual_root in visual_roots:
		if visual_root == null or not is_instance_valid(visual_root):
			continue
		var mesh_nodes: Array[Node] = []
		if visual_root is MeshInstance3D:
			mesh_nodes.append(visual_root)
		mesh_nodes.append_array(visual_root.find_children("*", "MeshInstance3D", true, false))
		for candidate in mesh_nodes:
			var mesh_instance := candidate as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null or not mesh_instance.is_visible_in_tree():
				continue
			mesh_instance.force_update_transform()
			var local_bounds := mesh_instance.get_aabb()
			if local_bounds.size.length_squared() <= 0.000001:
				continue
			for corner_index in range(8):
				var point := target_space.to_local(mesh_instance.to_global(local_bounds.get_endpoint(corner_index)))
				if not found_mesh:
					bounds = AABB(point, Vector3.ZERO)
					found_mesh = true
				else:
					bounds = bounds.expand(point)
	return bounds if found_mesh else AABB()


func _apply_interaction_area_bounds(
	area: Area3D,
	raw_center: Vector3,
	raw_size: Vector3,
	padding: Vector3,
	max_distance: float
) -> bool:
	if area == null:
		return false
	var collision := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D):
		push_warning("Interaction area %s does not have a BoxShape3D." % area.name)
		return false
	var fitted_shape := (collision.shape as BoxShape3D).duplicate() as BoxShape3D
	fitted_shape.size = Vector3(
		maxf(0.12, raw_size.x + padding.x * 2.0),
		maxf(0.12, raw_size.y + padding.y * 2.0),
		maxf(0.12, raw_size.z + padding.z * 2.0)
	)
	collision.shape = fitted_shape
	area.position = raw_center
	area.rotation = Vector3.ZERO
	area.scale = Vector3.ONE
	collision.position = Vector3.ZERO
	collision.rotation = Vector3.ZERO
	collision.scale = Vector3.ONE
	area.set_meta("interaction_visual_bounds_center", raw_center)
	area.set_meta("interaction_visual_bounds_size", raw_size)
	area.set_meta("interaction_padding", padding)
	area.set_meta("max_interaction_distance", max_distance)
	print("Interaction bounds %s: centre=%s size=%s padding=%s range=%.2f m" % [
		area.name, str(raw_center), str(fitted_shape.size), str(padding), max_distance
	])
	return true


func _fit_interaction_area_to_visuals(
	area_path: String,
	visual_paths: Array[String],
	padding: Vector3,
	max_distance: float
) -> bool:
	var area := get_node_or_null(area_path) as Area3D
	if area == null:
		push_warning("Interaction area is missing: " + area_path)
		return false
	var parent_space := area.get_parent() as Node3D
	if parent_space == null:
		push_warning("Interaction area parent is not Node3D: " + area_path)
		return false
	var visual_roots: Array[Node3D] = []
	for visual_path in visual_paths:
		var visual_root := get_node_or_null(visual_path) as Node3D
		if visual_root != null:
			visual_roots.append(visual_root)
	if visual_roots.is_empty():
		push_warning("No visual roots were found for interaction area: " + area_path)
		return false
	var visual_bounds := _compute_visible_mesh_bounds_in_space(visual_roots, parent_space)
	if visual_bounds.size.length_squared() <= 0.000001:
		push_warning("No visible mesh bounds were found for interaction area: " + area_path)
		return false
	var center := visual_bounds.position + visual_bounds.size * 0.5
	return _apply_interaction_area_bounds(area, center, visual_bounds.size, padding, max_distance)


func _fit_nightstand_interaction_area() -> bool:
	var area := get_node_or_null("BedroomFurniture/NightstandInteraction") as Area3D
	var cabinet := get_node_or_null("BedroomFurniture/OptimizedNightstandModel") as Node3D
	if area == null or cabinet == null:
		push_warning("Nightstand interaction target or imported cabinet is missing.")
		return false
	var parent_space := area.get_parent() as Node3D
	if parent_space == null:
		return false
	var bounds := _compute_visible_mesh_bounds_in_space([cabinet], parent_space)
	if bounds.size.y <= 0.30:
		push_warning("Imported nightstand bounds are too small to create a safe interaction target.")
		return false
	# The lamp sits directly on the cabinet top. Keep the cabinet target on
	# the lower front/body and reserve the upper 0.16 m for the lamp target.
	var top_trim := minf(0.16, bounds.size.y * 0.28)
	var target_size := bounds.size
	target_size.y -= top_trim
	var target_center := bounds.position + bounds.size * 0.5
	target_center.y -= top_trim * 0.5
	return _apply_interaction_area_bounds(
		area,
		target_center,
		target_size,
		Vector3(0.07, 0.06, 0.07),
		2.45
	)


func _fit_furniture_interaction_bounds() -> void:
	# Fit interaction-only Areas to visible models after all imported assets attach.
	# Existing StaticBody3D collision and navigation remain separate and unchanged.
	_apply_interaction_area_bounds(
		get_node_or_null("BedroomFurniture/RearDoor/DoorInteraction") as Area3D,
		door_frame_local_center,
		Vector3(1.50, 2.20, 0.58),
		Vector3(0.04, 0.04, 0.04), 3.2
	)
	# ComputerInteraction is already fitted to the CRT above. Do not expand it
	# to the keyboard/mouse bounds; that would overlap DeskInteraction.
	# The native wardrobe target follows only the fixed carcass, not the
	# closed door leaves. Their hinges swing into the room, so including them
	# would make the aim volume unnecessarily broad near the cabinet front.
	var wardrobe_visual_paths: Array[String] = ["BedroomFurniture/Wardrobe"]
	if get_node_or_null("BedroomFurniture/Wardrobe/OptimizedWardrobeModel/ImportedWardrobeCarcass") != null:
		wardrobe_visual_paths = ["BedroomFurniture/Wardrobe/OptimizedWardrobeModel/ImportedWardrobeCarcass"]
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/WardrobeInteraction",
		wardrobe_visual_paths,
		Vector3(0.07, 0.07, 0.08), 3.0
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/MirrorInteraction",
		["BedroomFurniture/FullLengthMirror"],
		Vector3(0.06, 0.06, 0.10), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/ClockInteraction",
		["BedroomFurniture/WallClock"],
		Vector3(0.06, 0.06, 0.08), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/BookshelfInteraction",
		["BedroomFurniture/Bookshelf"],
		Vector3(0.06, 0.06, 0.08), 3.0
	)
	# Register the window's visual envelope with zero padding. The imported
	# frame is already fitted to the measured wall aperture, so this keeps the
	# interaction ray target exact while preserving the shared bounds diagnostics.
	# WindowInteraction is positioned explicitly on the room side of the wall in
	# _setup_imported_window_visual(). Do not refit it from the visual bounds:
	# that helper recentres the ray volume at the wall centre and buries it again.
	_fit_nightstand_interaction_area()
	# Desk/chair share one GLB. Keep the inspection target on the desktop only.
	_apply_interaction_area_bounds(
		get_node_or_null("BedroomFurniture/DeskInteraction") as Area3D,
		Vector3(-0.6875, 0.85, -3.20),
		Vector3(2.15, 0.18, 0.78),
		Vector3(0.04, 0.03, 0.04), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/BedInteraction",
		["BedroomFurniture/Bed/OptimizedBedModel"],
		Vector3(0.08, 0.06, 0.08), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/LampInteraction",
		["BedroomFurniture/ImportedBedsideLampModel"],
		Vector3(0.08, 0.06, 0.08), 2.35
	)


func _get_interaction_target_range(target: Node) -> float:
	if target != null and target.has_meta("max_interaction_distance"):
		return minf(interaction_distance, float(target.get_meta("max_interaction_distance")))
	return interaction_distance


func _ready() -> void:
	_report_startup_stage("开始构建卧室场景")
	_report_startup_stage("加载床和床头柜模型")
	_setup_imported_bed_visual()
	_setup_imported_nightstand_visual()
	_report_startup_stage("加载床头灯模型与材质")
	_setup_imported_bedside_lamp_visual()
	_report_startup_stage("加载书架和书本模型")
	_setup_imported_bookshelf_visual()
	_setup_imported_bookshelf_book_stack()
	_report_startup_stage("加载书桌和椅子模型")
	_setup_imported_desk_chair_set_visual()
	_report_startup_stage("加载房门和时钟模型")
	_setup_imported_rear_door_visual()
	_setup_wall_clock_visual()
	_report_startup_stage("加载衣柜和窗户模型")
	_setup_imported_wardrobe_visual()
	_setup_imported_window_visual()
	if window_blind_mesh == null:
		_setup_fallback_window_blind()
	_setup_window_exterior_3d()
	_remove_window_moon_geometry()
	_report_startup_stage("加载全身镜模型")
	_setup_imported_full_length_mirror_visual()
	_report_startup_stage("初始化电脑屏幕")
	_setup_legacy_computer_screen()
	_report_startup_stage("加载电脑主机、显示器和材质")
	_setup_imported_computer_set_visual()
	_report_startup_stage("调整家具交互范围")
	_fit_furniture_interaction_bounds()
	_register_interaction_groups()
	_set_computer_screen_power(false, false)
	head.rotation.x = pitch
	safe_spawn_position = player.global_position
	_ensure_input_actions()
	interaction_aim_shape = CapsuleShape3D.new()
	interaction_aim_shape.radius = 0.18
	interaction_aim_query = PhysicsShapeQueryParameters3D.new()
	interaction_aim_query.shape = interaction_aim_shape
	interaction_aim_query.collision_mask = 2
	interaction_aim_query.collide_with_areas = true
	interaction_aim_query.collide_with_bodies = false
	interaction_aim_query.exclude = [player.get_rid()]
	mobile_controls_active = _should_build_mobile_controls()
	_build_hud()
	_init_room_audio()
	if mobile_controls_active:
		_build_mobile_controls()
	computer_requested.connect(_open_computer_terminal)
	# Runtime telemetry is opt-in and only exposed to the automated browser test.
	# Normal players never enable this channel unless they explicitly add ?e2e=1.
	if OS.has_feature("web"):
		e2e_telemetry_enabled = bool(JavaScriptBridge.eval(
			"(function(){try{return window.__NULLROOM_E2E_HOST_ENABLED === true || new URLSearchParams(window.location.search).get('e2e') === '1' || (window.parent && new URLSearchParams(window.parent.location.search).get('e2e') === '1');}catch(e){return window.__NULLROOM_E2E_HOST_ENABLED === true;}})()",
			true
		))
		JavaScriptBridge.eval("window.__NULLROOM_E2E_ENABLED = " + ("true" if e2e_telemetry_enabled else "false") + ";", true)
		# Receive host return signals without cross-frame writes to this window.
		JavaScriptBridge.eval("""
window.addEventListener('message', function(event) {
    if (event.source !== window.parent || event.origin !== window.location.origin) return;
    var data = event.data || {};
    if (data.type === 'nullroom-host-return' && data.version === 1) {
        window.__NULLROOM_HOST_RETURNED_FROM_LEGACY = true;
    }
}, false);
		""", true)
		# Receive E2E commands through postMessage instead of parent-side cross-frame global writes.
		# This remains test-only; normal gameplay does not install the command listener.
		if e2e_telemetry_enabled:
			JavaScriptBridge.eval("""
window.addEventListener('message', function(event) {
    if (event.source !== window.parent || event.origin !== window.location.origin) return;
    var data = event.data || {};
    if (data.type !== 'nullroom-e2e-command' || data.version !== 1) return;
    window.__NULLROOM_E2E_COMMAND = String(data.command || '');
    window.__NULLROOM_E2E_COMMAND_TOKEN = String(data.token || '');
    window.__NULLROOM_E2E_COMMAND_ERROR = '';
    window.__NULLROOM_E2E_COMMAND_RESULT = '';
    window.__NULLROOM_E2E_COMMAND_TOKEN_RESULT = '';
}, false);
			""", true)
	wardrobe_is_open = _legacy_story_flag("wardrobe_opened")
	_set_wardrobe_visual_state(wardrobe_is_open, false)
	clock_event_completed = _legacy_story_flag("clock_ch3_event_seen")
	if clock_event_completed:
		clock_second_hand.rotation_degrees.y = clock_second_base_degrees + 6.0
	if OS.has_feature("web"):
		_notify_web_host("world-ready")

func _exit_tree() -> void:
	# Stop looping ambience and any one-shot audio before the scene releases its
	# AudioStreamPlayers. This also prevents deferred startup from reviving audio
	# after the world has already left the SceneTree.
	for audio_value in room_audio_players.values():
		var audio_player := audio_value as AudioStreamPlayer
		if is_instance_valid(audio_player):
			audio_player.stop()
	room_audio_players.clear()

	# Explicitly end tweens that can hold references to scene nodes or materials.
	for tween_value in [
		lamp_tween,
		subtitle_tween,
		interaction_hint_tween,
		computer_screen_tween,
		computer_screen_light_tween,
		wardrobe_tween
	]:
		var active_tween := tween_value as Tween
		if active_tween != null and is_instance_valid(active_tween):
			active_tween.kill()
	lamp_tween = null
	subtitle_tween = null
	interaction_hint_tween = null
	computer_screen_tween = null
	computer_screen_light_tween = null


func _register_interaction_groups() -> void:
	# Keep interaction areas usable even if a scene import or generated scene
	# variation drops serialized Node groups during runtime instantiation.
	var group_by_area_name := {
		"DoorInteraction": "door_interaction",
		"ComputerInteraction": "computer_interaction",
		"WardrobeInteraction": "wardrobe_interaction",
		"MirrorInteraction": "mirror_interaction",
		"ClockInteraction": "clock_interaction",
		"BookshelfInteraction": "bookshelf_interaction",
		"CurtainInteraction": "curtain_interaction",
		"WindowInteraction": "window_interaction",
		"NightstandInteraction": "nightstand_interaction",
		"DeskInteraction": "desk_interaction",
		"BedInteraction": "bed_interaction",
		"LampInteraction": "lamp_interaction"
	}
	for area_node in find_children("*", "Area3D", true, false):
		var area := area_node as Area3D
		if area == null:
			continue
		var expected_group: String = group_by_area_name.get(str(area.name), "")
		if expected_group.is_empty():
			continue
		if not area.is_in_group(expected_group):
			area.add_to_group(expected_group)


func _should_build_mobile_controls() -> bool:
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("web"):
		# Some Android browsers report incomplete pointer metadata in embedded WebGL/WebAssembly
		# contexts. Include touch-capability, coarse/no-hover media features and the mobile UA
		# fallback so the scene does not accidentally enable mouse-look on a touch device.
		return bool(JavaScriptBridge.eval("!!(navigator.maxTouchPoints > 0 || (window.matchMedia && (window.matchMedia('(pointer: coarse)').matches || window.matchMedia('(hover: none)').matches)) || /Android|iPhone|iPad|iPod/i.test(navigator.userAgent || ''))"))
	return false

func _ensure_input_actions() -> void:
	var bindings := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_ENTER, KEY_KP_ENTER]
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode in bindings[action]:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			InputMap.action_add_event(action, key_event)

func _clear_physics_interaction_target() -> void:
	cached_look_target = null
	look_target_refresh_timer = 0.0
	interaction_request_pending = false
	pending_interaction_target = null


func _refresh_look_target_from_physics(delta: float) -> void:
	# PhysicsDirectSpaceState queries are authoritative after the physics server
	# synchronizes transforms. Refresh here so stationary reticle aiming is stable.
	look_target_refresh_timer = maxf(0.0, look_target_refresh_timer - delta)
	if (
		look_target_refresh_timer <= 0.0
		or cached_look_target == null
		or not is_instance_valid(cached_look_target)
		or not cached_look_target.is_inside_tree()
		or interaction_request_pending
	):
		view_camera.force_update_transform()
		cached_look_target = _get_look_target()
		look_target_refresh_timer = LOOK_TARGET_REFRESH_INTERVAL
	if interaction_request_pending:
		var target := pending_interaction_target
		if target == null or not is_instance_valid(target) or not target.is_inside_tree() or not _is_interaction_target(target):
			target = cached_look_target
		interaction_request_pending = false
		pending_interaction_target = null
		_interact_with_target(target)


func _physics_process(delta: float) -> void:
	# Recover if the player ever leaves the room floor or a collider fails.
	if player.global_position.y < FALL_RECOVERY_Y:
		player.global_position = safe_spawn_position
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	if computer_transition_active or (clock_event_active and clock_event_page == 0):
		_stop_footstep_clip()
		footstep_timer = 0.0
		player.velocity = Vector3.ZERO
		_clear_physics_interaction_target()
		return
	if player_is_seated_at_computer:
		_stop_footstep_clip()
		footstep_timer = 0.0
		player.velocity = Vector3.ZERO
		if not _is_modal_open():
			var seated_input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") + touch_move
			if seated_input.length() > 0.12:
				_stand_from_computer_chair()
		_clear_physics_interaction_target()
		return
	if _is_modal_open():
		_stop_footstep_clip()
		footstep_timer = 0.0
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		if not player.is_on_floor():
			player.velocity.y -= 20.0 * delta
		else:
			player.velocity.y = -0.1
		player.move_and_slide()
		_clear_physics_interaction_target()
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input_dir += touch_move
	input_dir = input_dir.limit_length()
	var movement_basis := player.global_transform.basis
	var direction := (movement_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	player.velocity.x = direction.x * walk_speed
	player.velocity.z = direction.z * walk_speed
	if not player.is_on_floor():
		player.velocity.y -= 20.0 * delta
	else:
		player.velocity.y = -0.1
	player.move_and_slide()
	_update_footstep_audio(delta)
	_refresh_look_target_from_physics(delta)

func _process(delta: float) -> void:
	if computer_return_pending:
		_process_host_return_signal()
	if e2e_telemetry_enabled:
		_process_e2e_commands()
	if clock_event_completed and not clock_event_active:
		var second_hand_progress := fposmod(clock_second_hand.rotation_degrees.y - clock_second_base_degrees + delta * 6.0, 360.0)
		clock_second_hand.rotation_degrees.y = clock_second_base_degrees + second_hand_progress
	if subtitle_panel != null and subtitle_panel.visible and subtitle_time_remaining > 0.0:
		subtitle_time_remaining = maxf(0.0, subtitle_time_remaining - delta)
		if subtitle_time_remaining <= 0.0:
			_hide_interaction_text()
	var modal_open := _is_modal_open()
	var target: Node = cached_look_target
	if modal_open or clock_event_active:
		target = null
	elif target == null or not is_instance_valid(target) or not target.is_inside_tree():
		cached_look_target = null
		target = null
	if e2e_telemetry_enabled:
		e2e_telemetry_elapsed += delta
		if e2e_telemetry_elapsed >= 0.15:
			e2e_telemetry_elapsed = 0.0
			_emit_e2e_telemetry(target, modal_open)
	if crosshair_label != null:
		crosshair_label.visible = not modal_open
	if modal_open or clock_event_active:
		_set_interaction_hint("", "")
		return
	if target == null:
		_set_interaction_hint("", "对准物品后按 E 交互")
		return
	var hint_text := "E / 交互"
	if target.is_in_group("computer_interaction"):
		hint_text = "E / 使用电脑"
	elif target.is_in_group("door_interaction"):
		hint_text = "E / 查看房门"
	elif target.is_in_group("lamp_interaction"):
		hint_text = "E / " + ("关闭床头灯" if bedside_lamp_is_on else "打开床头灯")
	elif target.is_in_group("wardrobe_interaction"):
		hint_text = "E / " + ("关上衣柜" if wardrobe_is_open else "打开衣柜")
	elif target.is_in_group("mirror_interaction"):
		hint_text = "E / 查看镜子"
	elif target.is_in_group("clock_interaction"):
		hint_text = "E / 查看时钟"
	elif target.is_in_group("bookshelf_interaction"):
		hint_text = "E / 检查书柜"
	elif target.is_in_group("curtain_interaction"):
		hint_text = "E / " + ("放下窗帘" if window_blind_is_raised else "拉起窗帘")
	elif target.is_in_group("window_interaction"):
		hint_text = "E / 查看窗户"
	elif target.is_in_group("nightstand_interaction"):
		hint_text = "E / 检查床头柜"
	elif target.is_in_group("desk_interaction"):
		hint_text = "E / 查看书桌"
	elif target.is_in_group("bed_interaction"):
		hint_text = "E / 查看床"
	_set_interaction_hint(str(target.get_instance_id()), hint_text)
func _process_host_return_signal() -> void:
	# The parent host raises this mailbox only after the hidden legacy game returns
	# focus to the live Godot iframe. Restore the computer session explicitly;
	# visibility/rAF resuming alone does not guarantee the modal/seat UI is intact.
	var host_returned := bool(JavaScriptBridge.eval("window.__NULLROOM_HOST_RETURNED_FROM_LEGACY === true", true))
	if not host_returned:
		return
	JavaScriptBridge.eval("window.__NULLROOM_HOST_RETURNED_FROM_LEGACY = false;", true)
	computer_return_pending = false
	touch_move = Vector2.ZERO
	_reset_virtual_joystick()
	if computer_transition_tween != null and is_instance_valid(computer_transition_tween):
		computer_transition_tween.kill()
	computer_transition_tween = null
	computer_transition_active = false
	if computer_seat_pose_valid:
		# The legacy iframe can suspend Godot mid-frame. Restore the full seated
		# snapshot, including the chair's extended visual and collision position.
		_restore_computer_chair_pulled_pose()
		player.global_position = computer_seated_position
		player.global_rotation = computer_seated_rotation
		head.position = computer_seated_head_position
		pitch = computer_seated_pitch
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = true
	if computer_panel == null or not is_instance_valid(computer_panel):
		_open_computer_terminal()
	else:
		computer_panel.visible = true
		_set_computer_screen_power(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("Computer session restored after returning from legacy game: seated=%s panel=%s" % [
		player_is_seated_at_computer,
		computer_panel != null and is_instance_valid(computer_panel) and computer_panel.visible
	])


func _process_e2e_commands() -> void:
	# Evaluate against the actual iframe window global. The default eval context
	# is a temporary runtime function scope, which is not suitable for this
	# cross-frame E2E command mailbox.
	var command := str(JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND || ''", true))
	if command.is_empty():
		return
	var command_token := str(JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_TOKEN || ''", true))
	JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND = ''; window.__NULLROOM_E2E_COMMAND_ERROR = ''; window.__NULLROOM_E2E_COMMAND_RESULT = ''; window.__NULLROOM_E2E_COMMAND_TOKEN_RESULT = '';", true)
	match command:
		"open-computer":
			_sit_at_computer_chair()
		"click-launch-button":
			if computer_launch_button != null and is_instance_valid(computer_launch_button) and not computer_launch_button.disabled:
				_start_legacy_game()
			else:
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'Launch button is missing or disabled';", true)
		"press-escape":
			# The browser may resume this hidden WebGL iframe without restoring
			# keyboard focus. Route the E2E Escape command through the same shared
			# handler used by _input(), rather than depending on browser focus or
			# Input.parse_input_event() delivery to a background canvas.
			if not _handle_escape_input():
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'Escape handler had no open modal to close';", true)
		"close-computer":
			_close_computer_terminal()
		"toggle-curtain":
			_toggle_window_blind()
		"toggle-wardrobe":
			_toggle_wardrobe_interaction()
		"aim-curtain":
			var curtain_target_path := "BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction"
			if get_node_or_null(curtain_target_path) == null:
				curtain_target_path = "FallbackAnimatedCurtain/CurtainInteraction"
			if not _e2e_aim_at_target(curtain_target_path, Vector3.RIGHT):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'CurtainInteraction target is missing';", true)
		"aim-window":
			if not _e2e_aim_at_target("BedroomFurniture/WindowInteraction", Vector3.RIGHT):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'WindowInteraction target is missing';", true)
		"aim-bed":
			if not _e2e_aim_at_target("BedroomFurniture/BedInteraction", Vector3.RIGHT):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'BedInteraction target is missing';", true)
		"aim-wardrobe":
			if not _e2e_aim_at_target("BedroomFurniture/WardrobeInteraction", Vector3.LEFT):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'WardrobeInteraction target is missing';", true)
		"interact":
			_interact()
		_:
			JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'Unknown E2E command';", true)
	JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_RESULT = " + JSON.stringify(command) + "; window.__NULLROOM_E2E_COMMAND_TOKEN_RESULT = " + JSON.stringify(command_token) + ";", true)
	var command_error := str(JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR || ''", true))
	var command_ack := {
		"type": "nullroom-e2e-command-ack",
		"version": 1,
		"token": command_token,
		"command": command,
		"error": command_error
	}
	JavaScriptBridge.eval("if (window.parent && window.parent !== window) window.parent.postMessage(" + JSON.stringify(command_ack) + ", window.location.origin);", true)


func _e2e_aim_at_target(target_path: String, approach_direction: Vector3) -> bool:
	# E2E-only positioning lets automated checks exercise the real centre-reticle
	# interaction path without depending on a human finger/controller trajectory.
	var target_node := get_node_or_null(target_path) as Node3D
	if target_node == null:
		return false
	var saved_player_height := player.global_position.y
	player.velocity = Vector3.ZERO
	player.global_position = target_node.global_position + approach_direction.normalized() * 2.1
	player.global_position.y = saved_player_height
	player.rotation = Vector3.ZERO
	# The camera is offset from the player's yaw pivot. Rotating the player moves
	# the camera origin, so solve against the updated origin instead of reusing a
	# direction calculated before the player turns.
	head.rotation = Vector3.ZERO
	view_camera.rotation = Vector3.ZERO
	player.force_update_transform()
	head.force_update_transform()
	view_camera.force_update_transform()
	for iteration in range(6):
		var direction := (target_node.global_position - view_camera.global_position).normalized()
		var horizontal_length := Vector2(direction.x, direction.z).length()
		player.rotation.y = atan2(-direction.x, -direction.z)
		pitch = atan2(direction.y, maxf(horizontal_length, 0.0001))
		head.rotation.x = pitch
		player.force_update_transform()
		head.force_update_transform()
		view_camera.force_update_transform()
	cached_look_target = null
	look_target_refresh_timer = 0.0
	return true

func _handle_escape_input() -> bool:
	if not _is_modal_open():
		return false
	_close_computer_terminal()
	return true


func _get_computer_chair_visual_lowest_world_y() -> float:
	if computer_chair_visual == null or not is_instance_valid(computer_chair_visual):
		return 0.0
	var mesh_nodes: Array[Node] = []
	if computer_chair_visual is MeshInstance3D:
		mesh_nodes.append(computer_chair_visual)
	mesh_nodes.append_array(computer_chair_visual.find_children("*", "MeshInstance3D", true, false))
	var lowest_world_y := INF
	for node in mesh_nodes:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var bounds := mesh_instance.get_aabb()
		for corner_index in range(8):
			lowest_world_y = minf(lowest_world_y, mesh_instance.to_global(bounds.get_endpoint(corner_index)).y)
	return lowest_world_y if is_finite(lowest_world_y) else 0.0


func _get_remaining_legacy_chair_visual_count() -> int:
	if computer_chair == null or not is_instance_valid(computer_chair):
		return -1
	var retained_seat_marker := computer_chair.get_node_or_null("Seat")
	var remaining_count := 0
	for visual_node in computer_chair.find_children("*", "VisualInstance3D", true, false):
		if visual_node != retained_seat_marker:
			remaining_count += 1
	return remaining_count


func _computer_chair_is_stowed() -> bool:
	if computer_chair == null or not is_instance_valid(computer_chair):
		return false
	if computer_chair_motion_active or computer_chair_is_pulled:
		return false
	if computer_chair_motion_root == null or not is_instance_valid(computer_chair_motion_root):
		return false
	if computer_chair_motion_root.global_position.distance_to(computer_chair_stowed_position) > 0.02:
		return false
	if computer_chair_visual != null and is_instance_valid(computer_chair_visual):
		if computer_chair_visual.position.distance_to(computer_chair_visual_stowed_position) > 0.02:
			return false
	return true


func _emit_e2e_telemetry(target: Node, modal_open: bool) -> void:
	var target_name := str(target.name) if target != null and is_instance_valid(target) else ""
	var world_position := player.global_position
	var camera_position := view_camera.global_position
	var clock_target := get_node_or_null("BedroomFurniture/ClockInteraction") as Node3D
	var clock_position := clock_target.global_position if clock_target != null else Vector3.ZERO
	var bed_target := get_node_or_null("BedroomFurniture/BedInteraction") as Node3D
	var bed_position := bed_target.global_position if bed_target != null else Vector3.ZERO
	var imported_desk_chair_set := get_node_or_null("BedroomFurniture/Desk/ImportedDeskChairSet") as Node3D
	var chair_seat_anchor: Node = computer_chair.get_node_or_null("Seat") if computer_chair != null and is_instance_valid(computer_chair) else null
	var master_bus_index := AudioServer.get_bus_index("Master")
	var master_bus_peak_left_db := -120.0
	var master_bus_muted := true
	if master_bus_index >= 0:
		master_bus_peak_left_db = AudioServer.get_bus_peak_volume_left_db(master_bus_index, 0)
		master_bus_muted = AudioServer.is_bus_mute(master_bus_index)
	var ambient_audio_player := room_audio_players.get("ambient") as AudioStreamPlayer
	var clock_audio_player := room_audio_players.get("clock") as AudioStreamPlayer
	var audio_context_state := "native"
	if OS.has_feature("web"):
		audio_context_state = str(JavaScriptBridge.eval(
			"window.__NULLROOM_GODOT_AUDIO_CONTEXT ? window.__NULLROOM_GODOT_AUDIO_CONTEXT.state : 'missing'",
			true
		))
	var wardrobe_left_door_height := 0.0
	var wardrobe_right_door_height := 0.0
	var wardrobe_carcass_height := 0.0
	if wardrobe_imported_closed_model != null and is_instance_valid(wardrobe_imported_closed_model):
		var left_height_mesh := wardrobe_imported_closed_model.find_child("WardrobeDoorLeft", true, false) as MeshInstance3D
		var right_height_mesh := wardrobe_imported_closed_model.find_child("WardrobeDoorRight", true, false) as MeshInstance3D
		var carcass_height_node := wardrobe_imported_closed_model.find_child("ImportedWardrobeCarcass", true, false)
		var carcass_height_bounds := _wardrobe_node_bounds_in_world(carcass_height_node)
		if left_height_mesh != null and right_height_mesh != null and carcass_height_bounds.size.y > 0.01:
			wardrobe_left_door_height = _wardrobe_mesh_bounds_in_world(left_height_mesh).size.y
			wardrobe_right_door_height = _wardrobe_mesh_bounds_in_world(right_height_mesh).size.y
			wardrobe_carcass_height = carcass_height_bounds.size.y
	var state := {
		"ready": true,
		"room_audio_unlocked": room_audio_unlocked,
		"ambient_playing": ambient_audio_player != null and is_instance_valid(ambient_audio_player) and ambient_audio_player.playing,
		"clock_playing": clock_audio_player != null and is_instance_valid(clock_audio_player) and clock_audio_player.playing,
		"master_bus_muted": master_bus_muted,
		"master_bus_peak_left_db": master_bus_peak_left_db,
		"audio_context_state": audio_context_state,
		"position": {
			"x": world_position.x,
			"y": world_position.y,
			"z": world_position.z
		},
		"camera_position": {
			"x": camera_position.x,
			"y": camera_position.y,
			"z": camera_position.z
		},
		"camera_yaw": view_camera.global_rotation.y,
		"clock_target_position": {
			"x": clock_position.x,
			"y": clock_position.y,
			"z": clock_position.z
		},
		"bed_target_position": {
			"x": bed_position.x,
			"y": bed_position.y,
			"z": bed_position.z
		},
		"yaw": player.rotation.y,
		"pitch": pitch,
		"look_target": target_name,
		"modal_open": modal_open,
		"interaction_text_visible": subtitle_panel != null and is_instance_valid(subtitle_panel) and subtitle_panel.visible,
		"interaction_text": subtitle_body.text if subtitle_body != null and is_instance_valid(subtitle_body) else "",
		"mobile_controls": mobile_controls_active,
		"e2e_enabled": e2e_telemetry_enabled,
		"e2e_command_result": str(JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_RESULT || ''", true)) if e2e_telemetry_enabled else "",
		"e2e_command_error": str(JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR || ''", true)) if e2e_telemetry_enabled else "",
		"e2e_command_token_result": str(JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_TOKEN_RESULT || ''", true)) if e2e_telemetry_enabled else "",
		"joystick_touch_index": joystick_touch_index,
		"look_touch_index": look_touch_index,
		"active_touch_indices": mobile_touch_roles.keys(),
		"active_touch_role_count": mobile_touch_roles.size(),
		"interaction_button_visible": interaction_button != null and is_instance_valid(interaction_button) and interaction_button.visible,
		"interaction_attempt_count": interaction_attempt_count,
		"interaction_button_touch_count": interaction_button_touch_count,
		"interaction_last_target_name": interaction_last_target_name,
		"touch_move": [touch_move.x, touch_move.y],
		"clock_checked_count": clock_checked_count,
		"door_open": door_is_open,
		"lamp_on": bedside_lamp_is_on,
		"wardrobe_open": wardrobe_is_open,
		"wardrobe_left_height": wardrobe_left_door_height,
		"wardrobe_right_height": wardrobe_right_door_height,
		"wardrobe_carcass_height": wardrobe_carcass_height,
		"wardrobe_left_angle": wardrobe_left_door_pivot.rotation_degrees.y if wardrobe_left_door_pivot != null and is_instance_valid(wardrobe_left_door_pivot) else 0.0,
		"wardrobe_right_angle": wardrobe_right_door_pivot.rotation_degrees.y if wardrobe_right_door_pivot != null and is_instance_valid(wardrobe_right_door_pivot) else 0.0,
		"wardrobe_animation_ready": wardrobe_left_door_pivot != null and is_instance_valid(wardrobe_left_door_pivot) and wardrobe_right_door_pivot != null and is_instance_valid(wardrobe_right_door_pivot),
		"window_blind_raised": window_blind_is_raised,
		"window_blind_toggle_count": window_blind_toggle_count,
		"window_interaction_count": window_interaction_count,
		"curtain_interaction_ready": curtain_interaction_area != null and is_instance_valid(curtain_interaction_area) and curtain_interaction_area.monitoring and curtain_interaction_area.input_ray_pickable and curtain_interaction_area.collision_layer == 2,
		"window_interaction_enabled": window_glass_interaction_area != null and is_instance_valid(window_glass_interaction_area) and window_glass_interaction_area.monitoring and window_glass_interaction_area.monitorable,
		"window_interaction_ready": window_glass_interaction_area != null and is_instance_valid(window_glass_interaction_area) and window_glass_interaction_area.input_ray_pickable and window_glass_interaction_area.collision_layer == 2,
		"window_blind_exists": window_blind_mesh != null and is_instance_valid(window_blind_mesh),
		"window_blind_scale_y": window_blind_mesh.scale.y if window_blind_mesh != null and is_instance_valid(window_blind_mesh) else 0.0,
		"player_seated": player_is_seated_at_computer,
		"computer_transition_active": computer_transition_active,
		"chair_stowed": _computer_chair_is_stowed(),
		"chair_pulled": computer_chair_is_pulled,
		"chair_motion_active": computer_chair_motion_active,
		"chair_phase": computer_seat_phase,
		"chair_phase_history": computer_seat_phase_history,
		"chair_visual_split_ready": computer_chair_visual != null and is_instance_valid(computer_chair_visual),
		"chair_seat_anchor_is_marker": chair_seat_anchor is Marker3D,
		"chair_seat_anchor_non_visual": chair_seat_anchor != null and bool(chair_seat_anchor.get_meta("non_visual_seat_anchor", false)),
		"chair_split_threshold_x": float(imported_desk_chair_set.get_meta("desk_chair_split_threshold_x", 0.0)) if imported_desk_chair_set != null else 0.0,
		"chair_split_chair_components": int(imported_desk_chair_set.get_meta("desk_chair_chair_component_count", 0)) if imported_desk_chair_set != null else 0,
		"chair_split_desk_components": int(imported_desk_chair_set.get_meta("desk_chair_desk_component_count", 0)) if imported_desk_chair_set != null else 0,
		"chair_split_chair_triangles": int(imported_desk_chair_set.get_meta("chair_region_triangle_count", 0)) if imported_desk_chair_set != null else 0,
		"chair_split_desk_triangles": int(imported_desk_chair_set.get_meta("desk_region_triangle_count", 0)) if imported_desk_chair_set != null else 0,
		"chair_legacy_visual_meshes_remaining": _get_remaining_legacy_chair_visual_count(),
		"chair_legacy_visual_meshes_removed": int(computer_chair.get_meta("legacy_visual_meshes_removed", 0)) if computer_chair != null and is_instance_valid(computer_chair) else 0,
		"chair_ground_correction_source": computer_chair_ground_correction_source,
		"chair_visual_lowest_world_y": _get_computer_chair_visual_lowest_world_y(),
		"chair_visual_floor_clearance": _get_computer_chair_visual_lowest_world_y() - BEDROOM_FLOOR_TOP_Y,
		"chair_body_position": [computer_chair.global_position.x, computer_chair.global_position.y, computer_chair.global_position.z] if computer_chair != null and is_instance_valid(computer_chair) else [],
		"chair_motion_root_position": [computer_chair_motion_root.global_position.x, computer_chair_motion_root.global_position.y, computer_chair_motion_root.global_position.z] if computer_chair_motion_root != null and is_instance_valid(computer_chair_motion_root) else [],
		"chair_visual_root_position": [computer_chair_visual.global_position.x, computer_chair_visual.global_position.y, computer_chair_visual.global_position.z] if computer_chair_visual != null and is_instance_valid(computer_chair_visual) else [],
		"computer_screen_on": computer_screen_is_on,
		"computer_model_loaded": get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") != null and (get_node("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D).visible,
		"computer_panel_visible": computer_panel != null and is_instance_valid(computer_panel) and computer_panel.visible,
		"computer_bridge_enabled": _is_web_game_bridge_enabled(),
		"computer_launch_available": computer_launch_button != null and is_instance_valid(computer_launch_button) and not computer_launch_button.disabled,
		# Monotonic heartbeat lets browser tests distinguish fresh telemetry from
		# stale state retained while the Godot iframe is hidden behind DARK RUINS.
		"timestamp_msec": Time.get_ticks_msec(),
		"on_floor": player.is_on_floor()
	}
	var payload := JSON.stringify(state)
	JavaScriptBridge.eval("window.__NULLROOM_E2E_STATE = " + payload + "; window.dispatchEvent(new CustomEvent('nullroom-e2e-state', { detail: " + payload + " })); if (window.parent && window.parent !== window) window.parent.postMessage({ type: 'nullroom-e2e-state', version: 1, detail: " + payload + " }, window.location.origin);", true)


func _set_interaction_hint(hint_key: String, hint_text: String) -> void:
	var has_target := not hint_key.is_empty()
	# The action control is contextual: no reachable, visible target means no prompt and no tappable button.
	var should_show := has_target and not _is_modal_open() and not clock_event_active
	var subtitle_visible := subtitle_panel != null and subtitle_panel.visible
	var show_prompt_text := should_show and interaction_button == null and not subtitle_visible
	var display_text := hint_text if has_target else "对准物品后按 E 交互"
	var button_text := hint_text.replace("E / ", "") if has_target else "交互"
	if hint_key == current_hint_key and prompt_label != null and prompt_label.text == display_text and prompt_label.visible == show_prompt_text:
		if interaction_button == null or (interaction_button.text == button_text and interaction_button.visible == should_show and interaction_button.disabled == (not should_show)):
			return
	current_hint_key = hint_key
	if interaction_hint_tween != null and interaction_hint_tween.is_running():
		interaction_hint_tween.kill()
	prompt_label.text = display_text
	prompt_label.visible = show_prompt_text
	if interaction_button != null:
		interaction_button.text = button_text
		interaction_button.visible = should_show
		interaction_button.disabled = not should_show
	if not should_show:
		return
	# A subtitle hides the fallback prompt when no touch interaction button exists.
	# Do not create a Tween with zero tweeners in that state.
	if not show_prompt_text and interaction_button == null:
		return
	if show_prompt_text:
		prompt_label.modulate.a = 0.0
		prompt_label.scale = Vector2(0.96, 0.96)
	if interaction_button != null:
		interaction_button.modulate.a = 0.0
		interaction_button.scale = Vector2(0.94, 0.94)
	interaction_hint_tween = create_tween().set_parallel(true)
	interaction_hint_tween.set_trans(Tween.TRANS_BACK)
	interaction_hint_tween.set_ease(Tween.EASE_OUT)
	if show_prompt_text:
		interaction_hint_tween.tween_property(prompt_label, "modulate:a", 1.0, 0.18)
		interaction_hint_tween.tween_property(prompt_label, "scale", Vector2.ONE, 0.24)
	if interaction_button != null:
		interaction_hint_tween.tween_property(interaction_button, "modulate:a", 0.9, 0.18)
		interaction_hint_tween.tween_property(interaction_button, "scale", Vector2.ONE, 0.24)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear_mobile_touch_state()


func _input(event: InputEvent) -> void:
	# Handle Escape before GUI controls can consume it. After returning from the
	# legacy game, focus may remain on a Godot desktop control; _unhandled_input
	# is then not guaranteed to receive the key even though the iframe is active.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _handle_escape_input():
			get_viewport().set_input_as_handled()
			return

	# Browsers may block WebAudio autoplay until a real user gesture.
	# Unlock before routing touch controls so joystick and interaction taps count.
	_unlock_room_audio_from_gesture(event)
	if not mobile_controls_active:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var touch_role := str(mobile_touch_roles.get(touch.index, ""))
		# Do not rely on Button.pressed for Android/WebGL. Some embedded browsers
		# deliver the finger stream before Godot's GUI mouse emulation, so a visible
		# prompt can appear clickable but never activate. Capture this gesture and
		# invoke the same centre-reticle interaction path exactly once on release.
		if touch.pressed and _is_over_interaction_button(touch.position):
			mobile_touch_roles[touch.index] = "interaction"
			mobile_interaction_touch_start_positions[touch.index] = touch.position
			mobile_interaction_touch_last_positions[touch.index] = touch.position
			get_viewport().set_input_as_handled()
			return
		if not touch.pressed and touch_role == "interaction":
			mobile_touch_roles.erase(touch.index)
			var start_position: Vector2 = mobile_interaction_touch_start_positions.get(touch.index, Vector2(-1.0, -1.0))
			var last_position: Vector2 = mobile_interaction_touch_last_positions.get(touch.index, start_position)
			mobile_interaction_touch_start_positions.erase(touch.index)
			mobile_interaction_touch_last_positions.erase(touch.index)
			# Do not use touch.position here: browsers can deliver touchEnd with
			# no active touch points, which Godot exposes as (0, 0).
			var is_tap := start_position.x >= 0.0 and last_position.distance_to(start_position) <= MOBILE_TAP_MAX_DRIFT_PIXELS
			if is_tap and _is_over_interaction_button(last_position) and not _is_modal_open():
				interaction_button_touch_count += 1
				_interact()
			get_viewport().set_input_as_handled()
			return
		var allow_gui := false
		if touch.pressed:
			allow_gui = _is_modal_open() or _is_over_interaction_button(touch.position)
		else:
			allow_gui = touch_role == "ui"
		_handle_mobile_screen_touch(touch)
		if not allow_gui:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if str(mobile_touch_roles.get(drag.index, "")) == "interaction":
			mobile_interaction_touch_last_positions[drag.index] = drag.position
			get_viewport().set_input_as_handled()
			return
		var allow_gui := str(mobile_touch_roles.get(drag.index, "")) == "ui"
		_handle_mobile_screen_drag(drag)
		if not allow_gui:
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# Mobile browsers may synthesize mouse events for the same finger gesture.
	# The joystick/look split below is authoritative on touch devices; accepting
	# the synthetic mouse stream as well makes a joystick drag rotate the camera.
	if mobile_controls_active and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and _is_modal_open():
		if computer_panel != null and computer_panel.visible:
			_close_computer_terminal()
		if not OS.has_feature("mobile") and not mobile_controls_active:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("interact"):
		_interact()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_interact()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_view(event.relative * mouse_sensitivity)
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event is InputEventScreenTouch:
		_handle_mobile_screen_touch(event)
		return
	if event is InputEventScreenDrag:
		_handle_mobile_screen_drag(event)
		return
func _handle_mobile_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if mobile_touch_roles.has(event.index):
			_release_mobile_screen_touch(event.index)
		if _is_modal_open() or _is_over_interaction_button(event.position):
			mobile_touch_roles[event.index] = "ui"
			return
		if joystick_base != null and joystick_base.get_global_rect().has_point(event.position):
			if joystick_touch_index == -1:
				joystick_touch_index = event.index
				mobile_touch_roles[event.index] = "move"
				_update_virtual_joystick(event.position)
			else:
				mobile_touch_roles[event.index] = "blocked"
			return
		if look_touch_index == -1 and event.position.x >= _get_mobile_look_zone_start_x():
			look_touch_index = event.index
			mobile_touch_roles[event.index] = "look"
			look_last_position = event.position
			return
		mobile_touch_roles[event.index] = "blocked"
		return
	_release_mobile_screen_touch(event.index)


func _release_mobile_screen_touch(touch_index: int) -> void:
	var role := str(mobile_touch_roles.get(touch_index, ""))
	mobile_touch_roles.erase(touch_index)
	if role == "move" and touch_index == joystick_touch_index:
		joystick_touch_index = -1
		touch_move = Vector2.ZERO
		_reset_virtual_joystick()
	elif role == "look" and touch_index == look_touch_index:
		look_touch_index = -1
		look_last_position = Vector2.ZERO


func _clear_mobile_touch_state() -> void:
	mobile_touch_roles.clear()
	mobile_interaction_touch_start_positions.clear()
	mobile_interaction_touch_last_positions.clear()
	joystick_touch_index = -1
	look_touch_index = -1
	touch_move = Vector2.ZERO
	look_last_position = Vector2.ZERO
	_reset_virtual_joystick()


func _handle_mobile_screen_drag(event: InputEventScreenDrag) -> void:
	var role := str(mobile_touch_roles.get(event.index, ""))
	if role == "move" and event.index == joystick_touch_index:
		_update_virtual_joystick(event.position)
		return
	if role != "look" or event.index != look_touch_index or _is_modal_open():
		return
	var look_delta := event.position - look_last_position
	look_last_position = event.position
	if look_delta.length() > MAX_MOBILE_LOOK_STEP_PIXELS:
		return
	if look_delta.length_squared() > 0.0:
		_rotate_view(look_delta * touch_sensitivity)

func _get_mobile_look_zone_start_x(viewport_width: float = -1.0) -> float:
	var width := viewport_width
	if width <= 0.0:
		width = get_viewport().get_visible_rect().size.x
	# Reserve the full joystick width plus a gutter before camera-look begins.
	# The previous 42% split overlapped the joystick on narrow portrait screens.
	var safe_start := width * 0.56
	if joystick_base != null and is_instance_valid(joystick_base):
		safe_start = maxf(safe_start, joystick_base.get_global_rect().end.x + 14.0)
	return safe_start


func _rotate_view(delta: Vector2) -> void:
	player.rotate_y(-delta.x)
	pitch = clamp(pitch - delta.y, deg_to_rad(-80), deg_to_rad(80))
	head.rotation.x = pitch

func _interact() -> void:
	# Queue interaction until the physics server has synchronized the current reticle.
	if _is_modal_open() or clock_event_active:
		return
	interaction_request_pending = true
	pending_interaction_target = null
	look_target_refresh_timer = 0.0


func _interact_with_target(target: Node) -> void:
	interaction_attempt_count += 1
	interaction_last_target_name = str(target.name) if target != null and is_instance_valid(target) else ""
	if target == null or _is_modal_open() or clock_event_active:
		return
	# The lamp, wardrobe, and locked rear door each use their matching original
	# recording. Other interactions remain silent until a matching clip exists.
	var has_dedicated_audio := target.is_in_group("lamp_interaction") or target.is_in_group("wardrobe_interaction") or target.is_in_group("clock_interaction") or target.is_in_group("door_interaction")
	if target.is_in_group("door_interaction"):
		_interact_with_locked_door()
	elif target.is_in_group("lamp_interaction"):
		_toggle_bedside_lamp()
	elif target.is_in_group("computer_interaction"):
		if computer_transition_active:
			return
		if not (_legacy_story_flag("dark_ruins_level3_complete") and _legacy_story_flag("clock_ch3_event_seen") and not _legacy_story_flag("computer_ch4_event_seen") and _call_legacy_story("startComputerChapter4Event")):
			_sit_at_computer_chair()
	elif target.is_in_group("wardrobe_interaction"):
		# Physical 3D feedback must never be swallowed by a one-time legacy story event.
		# Trigger the door motion on every interaction, then launch the story beat if due.
		var start_wardrobe_event := (
			_legacy_story_flag("dark_ruins_level2_complete")
			and not _legacy_story_flag("wardrobe_ch2_event_seen")
		)
		_toggle_wardrobe_interaction()
		if start_wardrobe_event:
			_call_legacy_story("startWardrobeChapterEvent")
	elif target.is_in_group("mirror_interaction"):
		if not (_legacy_story_flag("mirror_anomaly_seen") and not _legacy_story_flag("mirror_inspected_after_event") and _call_legacy_story("inspectMirror")):
			_show_interaction_text("镜子", "镜面蒙着一层灰。你的倒影似乎比你的动作慢了半拍。")
	elif target.is_in_group("clock_interaction"):
		_play_room_sound("clock")
		if _legacy_story_flag("dark_ruins_level3_complete") and not _legacy_story_flag("clock_ch3_event_seen"):
			_start_clock_chapter_event()
			if not has_dedicated_audio:
				_play_keyboard_tap()
			return
		clock_checked_count += 1
		var clock_text := "时钟的指针停在 11:10。你盯着它看了一会儿，秒针没有移动。"
		if clock_checked_count > 1:
			clock_text = "秒针仍然停在 11:10。你开始怀疑，这个时间是否从一开始就没有变化。"
		_show_interaction_text("墙上时钟", clock_text)
	elif target.is_in_group("bookshelf_interaction"):
		_show_interaction_text("书柜", "书柜里排列着许多旧书。大部分书脊没有标题，只有最右侧的一本书微微向外凸出。")
	elif target.is_in_group("curtain_interaction"):
		_toggle_window_blind()
	elif target.is_in_group("window_interaction"):
		window_interaction_count += 1
		_show_interaction_text("窗户", "窗玻璃冰冷而光滑。你能看见自己的轮廓，却看不清窗外更深处的东西。")
	elif target.is_in_group("nightstand_interaction"):
		_show_interaction_text("床头柜", "抽屉里只有一把生锈的小钥匙。钥匙上没有编号，也没有对应的锁。")
	elif target.is_in_group("desk_interaction"):
		_show_interaction_text("书桌", "桌面堆着旧书、空杯子和几张纸。键盘上积着灰，唯独回车键干净得像刚被按过。")
	elif target.is_in_group("bed_interaction"):
		_show_interaction_text("床", "床单有被人睡过的褶皱。枕头旁边压着一道很浅的凹痕，像是有人刚刚起身。")
	if not has_dedicated_audio:
		_play_keyboard_tap()

func _get_interaction_area_ray_depth(target: Node3D, origin: Vector3, direction: Vector3) -> float:
	# Measure reach to the near surface of the actual interaction box, not its
	# centre. Expand the box by the same narrow world-space aim tolerance used
	# by the capsule fallback so slightly off-centre mobile aiming still works.
	var collision := target.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D):
		return maxf(0.0, (target.global_position - origin).dot(direction))
	var inverse_basis := collision.global_transform.basis.inverse()
	var local_origin := collision.global_transform.affine_inverse() * origin
	var local_direction := inverse_basis * direction
	var half_size := (collision.shape as BoxShape3D).size * 0.5
	var tolerance := 0.18
	var local_padding := Vector3(
		tolerance * Vector3(inverse_basis.x.x, inverse_basis.y.x, inverse_basis.z.x).length(),
		tolerance * Vector3(inverse_basis.x.y, inverse_basis.y.y, inverse_basis.z.y).length(),
		tolerance * Vector3(inverse_basis.x.z, inverse_basis.y.z, inverse_basis.z.z).length()
	)
	half_size += local_padding
	var t_min := 0.0
	var t_max := INF
	for axis in 3:
		var axis_origin := local_origin[axis]
		var axis_direction := local_direction[axis]
		var extent := half_size[axis]
		if absf(axis_direction) < 0.000001:
			if axis_origin < -extent or axis_origin > extent:
				return INF
			continue
		var first := (-extent - axis_origin) / axis_direction
		var second := (extent - axis_origin) / axis_direction
		if first > second:
			var swap := first
			first = second
			second = swap
		t_min = maxf(t_min, first)
		t_max = minf(t_max, second)
		if t_min > t_max:
			return INF
	if t_max < 0.0:
		return INF
	return maxf(0.0, t_min)


func _get_look_target() -> Node:
	var origin := view_camera.global_position
	var direction := (-view_camera.global_transform.basis.z).normalized()

	var aim_distance := maxf(INTERACTION_AIM_DISTANCE, interaction_distance)
	var end := origin + direction * aim_distance
	var space_state := get_world_3d().direct_space_state

	# First try the exact center ray. Areas are on interaction layer 2; solid
	# furniture and walls are checked separately by _has_clear_interaction_line.
	var ray_query := PhysicsRayQueryParameters3D.create(origin, end)
	ray_query.collide_with_areas = true
	ray_query.collide_with_bodies = false
	ray_query.collision_mask = 2
	ray_query.exclude = [player.get_rid()]
	var ray_hit := space_state.intersect_ray(ray_query)
	if not ray_hit.is_empty():
		var ray_target := _find_interaction_target(ray_hit.get("collider"))
		var ray_position: Vector3 = ray_hit.get("position", end)
		if ray_target != null and origin.distance_to(ray_position) <= _get_interaction_target_range(ray_target):
			if _has_clear_interaction_line(origin, ray_position, ray_target):
				return ray_target

	# Prefer the exact centre-ray result before applying the mobile computer
	# assist. When the reticle is on the tabletop, the desk must stay selected;
	# the assist is only a fallback for a missed/offset computer hit.
	var assisted_computer := _get_mobile_computer_target(origin, direction)
	if assisted_computer != null:
		return assisted_computer

	# One cached capsule query replaces the previous 17 overlapping sphere
	# queries per frame. It covers the same narrow 0.18 m aim corridor from the
	# camera to the interaction limit, but performs a single physics broadphase.
	interaction_aim_shape.height = aim_distance + interaction_aim_shape.radius * 2.0
	var reference_up := Vector3.UP
	if absf(direction.dot(reference_up)) > 0.98:
		reference_up = Vector3.FORWARD
	var aim_x_axis := direction.cross(reference_up).normalized()
	var aim_z_axis := aim_x_axis.cross(direction).normalized()
	var aim_basis := Basis(aim_x_axis, direction, aim_z_axis)
	interaction_aim_query.transform = Transform3D(aim_basis, origin + direction * (aim_distance * 0.5))
	# The room currently has 11 interaction-layer Areas. Keep generous headroom
	# so overlapping targets/compound Areas cannot silently crowd a valid target
	# out of the old 32-result broadphase cap.
	var nearby_hits := space_state.intersect_shape(interaction_aim_query, 64)
	var best_candidate: Node3D = null
	var best_lateral_distance := INF
	var best_depth := INF
	var checked_targets: Dictionary = {}
	for nearby_hit in nearby_hits:
		var candidate := _find_interaction_target(nearby_hit.get("collider"))
		if candidate == null:
			continue
		var candidate_id := candidate.get_instance_id()
		if checked_targets.has(candidate_id):
			continue
		checked_targets[candidate_id] = true
		var candidate_position := candidate.global_position
		var candidate_range := _get_interaction_target_range(candidate)
		# Use the near face of the real (possibly rotated/scaled) interaction
		# box for reach. The capsule query has already constrained lateral aim
		# error; the helper expands the box by that same 0.18 m tolerance.
		var candidate_depth := _get_interaction_area_ray_depth(candidate, origin, direction)
		if not is_finite(candidate_depth) or candidate_depth > candidate_range:
			continue
		# Use the candidate centre's own ray projection for lateral tie-breaking.
		# Comparing it with the near-face point mixes depth offset into lateral error.
		var candidate_center_depth := (candidate_position - origin).dot(direction)
		var center_ray_point := origin + direction * candidate_center_depth
		var lateral_distance := candidate_position.distance_to(center_ray_point)
		# Reach is measured along the reticle ray, but occlusion must still be
		# tested all the way to the candidate itself. Ending the blocker ray at
		# the projected point can stop it in front of a wall when the Area is
		# offset laterally, allowing an interaction through that wall.
		if not _has_clear_interaction_line(origin, candidate_position, candidate):
			continue
		if _is_better_interaction_candidate(
			lateral_distance, candidate_depth, best_lateral_distance, best_depth
		):
			best_candidate = candidate
			best_lateral_distance = lateral_distance
			best_depth = candidate_depth
	return best_candidate


func _is_better_interaction_candidate(
	candidate_lateral: float,
	candidate_depth: float,
	best_lateral: float,
	best_depth: float
) -> bool:
	# The exact centre ray is resolved before this fallback. Within its narrow
	# capsule corridor, prefer the target closest to the reticle axis; when two
	# candidates are within 5 mm laterally, choose the nearer one along the ray.
	var lateral_delta := candidate_lateral - best_lateral
	if lateral_delta < -0.005:
		return true
	if absf(lateral_delta) <= 0.005:
		return candidate_depth < best_depth
	return false


func _get_mobile_computer_target(origin: Vector3, direction: Vector3) -> Node3D:
	if not mobile_controls_active or _is_modal_open() or player_is_seated_at_computer:
		return null
	var computer_target := get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Area3D
	if computer_target == null or not computer_target.is_inside_tree() or not computer_target.monitoring:
		return null

	var offset := computer_target.global_position - origin
	var distance := offset.length()
	var maximum_distance := minf(_get_interaction_target_range(computer_target), MOBILE_COMPUTER_AIM_DISTANCE)
	if distance < 0.1 or distance > maximum_distance:
		return null

	# Assistance must follow the full 3D reticle direction. A horizontal-only
	# check can select the computer while the camera is aimed well above/below it.
	var aim_direction := direction.normalized()
	var target_direction := offset / distance
	if aim_direction.dot(target_direction) < 0.70:
		return null
	if not _has_clear_interaction_line(origin, computer_target.global_position, computer_target):
		return null
	return computer_target


func _find_interaction_target(collider: Object) -> Node3D:
	if not collider is Node3D:
		return null
	var node := collider as Node3D
	while node != null:
		if _is_interaction_target(node):
			return node
		node = node.get_parent() as Node3D
	return null

func _is_interaction_target(node: Node) -> bool:
	return node.is_in_group("computer_interaction") or node.is_in_group("door_interaction") or node.is_in_group("lamp_interaction") or node.is_in_group("wardrobe_interaction") or node.is_in_group("mirror_interaction") or node.is_in_group("clock_interaction") or node.is_in_group("bookshelf_interaction") or node.is_in_group("curtain_interaction") or node.is_in_group("window_interaction") or node.is_in_group("nightstand_interaction") or node.is_in_group("desk_interaction") or node.is_in_group("bed_interaction")


func _append_collision_rids_recursive(node: Node, exclusions: Array[RID]) -> void:
	if node is CollisionObject3D:
		var collision_rid := (node as CollisionObject3D).get_rid()
		if not exclusions.has(collision_rid):
			exclusions.append(collision_rid)
	for child in node.get_children():
		_append_collision_rids_recursive(child, exclusions)


func _has_clear_interaction_line(origin: Vector3, target_position: Vector3, target: Node) -> bool:
	# The target's own furniture assembly must not hide its interaction Area3D.
	# Ignore collision objects owned by the desk/computer/chair assembly, but keep
	# walls, room geometry, and unrelated furniture as real line-of-sight blockers.
	var exclusions: Array[RID] = [player.get_rid()]
	var owning_body: Node = null
	if target.is_in_group("computer_interaction"):
		var desk_assembly := get_node_or_null("BedroomFurniture/Desk")
		var chair_assembly := get_node_or_null("BedroomFurniture/ComputerChairMotionRoot")
		if desk_assembly != null:
			_append_collision_rids_recursive(desk_assembly, exclusions)
		if chair_assembly != null:
			_append_collision_rids_recursive(chair_assembly, exclusions)
	elif target.is_in_group("desk_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/Desk")
	elif target.is_in_group("bed_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/Bed")
	elif target.is_in_group("door_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/RearDoor/Hinge/DoorBody")
	elif target.is_in_group("wardrobe_interaction"):
		# The imported wardrobe has separate AnimatableBody3D colliders for
		# its moving leaves. Exclude the complete assembly, not only its root
		# (which is a Node3D and may not itself own a collision RID).
		var wardrobe_assembly := get_node_or_null("BedroomFurniture/Wardrobe")
		if wardrobe_assembly != null:
			_append_collision_rids_recursive(wardrobe_assembly, exclusions)
	elif target.is_in_group("bookshelf_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/Bookshelf")
	elif target.is_in_group("nightstand_interaction") or target.is_in_group("lamp_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/BedsideTableCollision")
	elif target.is_in_group("window_interaction") or target.is_in_group("curtain_interaction"):
		# Glass and moving cloth share the aperture. Ignore only its wall supports
		# and the curtain's own physical blocker; unrelated room geometry remains
		# a valid obstruction.
		for wall_path in [
			"Room/LeftWall",
			"Room/LeftWallFront",
			"Room/LeftWallSill",
			"Room/LeftWallHeader"
		]:
			var aperture_wall := get_node_or_null(wall_path) as CollisionObject3D
			if aperture_wall != null:
				exclusions.append(aperture_wall.get_rid())
		for curtain_body_path in [
			"BedroomFurniture/Curtains/NewRollerBlind/AnimatedCurtainCollision",
			"FallbackAnimatedCurtain/FallbackCurtainCollision"
		]:
			var curtain_body := get_node_or_null(curtain_body_path) as CollisionObject3D
			if curtain_body != null:
				exclusions.append(curtain_body.get_rid())
	if owning_body != null:
		# Imported furniture roots are often plain Node3D containers; recurse
		# uniformly so both root and nested collision bodies are excluded.
		_append_collision_rids_recursive(owning_body, exclusions)

	var blocker_query := PhysicsRayQueryParameters3D.create(origin, target_position)
	blocker_query.collide_with_areas = false
	blocker_query.collide_with_bodies = true
	blocker_query.collision_mask = 1
	blocker_query.exclude = exclusions
	var blocker_hit := get_world_3d().direct_space_state.intersect_ray(blocker_query)
	if blocker_hit.is_empty():
		return true
	var blocker_position: Vector3 = blocker_hit.get("position", target_position)
	var blocker_distance := origin.distance_to(blocker_position)
	var target_distance := origin.distance_to(target_position)
	# Allow only a tiny physics precision margin. A 10 cm tolerance could
	# incorrectly treat a wall edge or nearby furniture as if it were the target.
	return blocker_distance >= target_distance - 0.02


func _keep_door_locked() -> void:
	door_is_open = false
	if door_hinge != null and is_instance_valid(door_hinge):
		door_hinge.rotation = Vector3.ZERO

func _interact_with_locked_door() -> void:
	# The rear door stays locked, but the original keys recording is its
	# mechanical lock sound and plays whenever the player tries the handle.
	_play_room_sound("door_lock")
	_keep_door_locked()
	_show_interaction_text("房门", "门锁住了。把手被卡住，门没有打开。")


func _toggle_door() -> void:
	# Compatibility shim for old callers: the rear door is permanently locked.
	_keep_door_locked()

func _init_room_audio() -> void:
	# Keep the game's own master bus audible. Browser output still obeys the
	# device's media volume, but a muted/attenuated Godot Master bus must not
	# silently suppress every room sound.
	var master_bus_index := AudioServer.get_bus_index("Master")
	if master_bus_index >= 0:
		AudioServer.set_bus_mute(master_bus_index, false)
		AudioServer.set_bus_volume_db(master_bus_index, 0.0)

	var volume_by_name := {
		"ambient": -22.0,
		"footsteps_a": -10.0,
		"footsteps_b": -10.0,
		"wardrobe": -12.0,
		"door_lock": -14.0,
		"lamp_switch": -15.0,
		"clock": -24.0
	}
	for audio_name in ROOM_AUDIO_FILES:
		var audio_path: String = ROOM_AUDIO_FILES[audio_name]
		if not ResourceLoader.exists(audio_path):
			push_warning("Room audio asset is not imported yet: " + audio_path)
			continue
		var stream := load(audio_path) as AudioStream
		if stream == null:
			push_warning("Room audio asset could not be loaded: " + audio_path)
			continue
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = audio_name == "ambient"
		var player_audio := AudioStreamPlayer.new()
		player_audio.name = "RoomAudio_" + audio_name
		player_audio.stream = stream
		player_audio.volume_db = volume_by_name.get(audio_name, -10.0)
		player_audio.bus = "Master"
		player_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		player_audio.stream_paused = false
		add_child(player_audio)
		room_audio_players[audio_name] = player_audio
	room_sfx_cutoff_timer = Timer.new()
	room_sfx_cutoff_timer.name = "RoomSfxCutoffTimer"
	room_sfx_cutoff_timer.one_shot = true
	room_sfx_cutoff_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	room_sfx_cutoff_timer.timeout.connect(_stop_active_room_sfx)
	add_child(room_sfx_cutoff_timer)
	if OS.has_feature("web"):
		# Do not consume the browser's autoplay attempt during scene startup.
		room_audio_unlocked = false
	else:
		room_audio_unlocked = true
		call_deferred("_start_room_ambience")

func _unlock_room_audio_from_gesture(event: InputEvent) -> void:
	if room_audio_unlocked:
		return
	var is_user_gesture := false
	if event is InputEventScreenTouch:
		is_user_gesture = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		is_user_gesture = (event as InputEventMouseButton).pressed
	elif event is InputEventKey:
		var key_event := event as InputEventKey
		is_user_gesture = key_event.pressed and not key_event.echo
	if not is_user_gesture:
		return
	room_audio_unlocked = true
	_start_room_ambience()

func _start_room_ambience() -> void:
	if not is_inside_tree():
		return
	# Only the quiet room tone is continuous. The clock recording is a one-shot
	# inspection effect, not a second full-volume background loop.
	for loop_name in ["ambient"]:
		var loop_player: AudioStreamPlayer = room_audio_players.get(loop_name)
		if loop_player == null or not is_instance_valid(loop_player) or loop_player.stream == null:
			push_warning("Room loop could not start (" + loop_name + "): player or stream is missing.")
			continue
		loop_player.stream_paused = false
		if not loop_player.playing:
			loop_player.play()
		if not loop_player.playing:
			push_warning("Room loop did not enter the playing state: " + loop_name)

func _play_keyboard_tap() -> void:
	# The original source set contains no keyboard-tap recording. Keep this
	# compatibility callback silent rather than substituting a modified sound.
	pass

func _play_room_sound(audio_name: String) -> void:
	var audio_player: AudioStreamPlayer = room_audio_players.get(audio_name) as AudioStreamPlayer
	if audio_player == null or not is_instance_valid(audio_player):
		push_warning("Room sound player is unavailable: " + audio_name)
		return
	if audio_player.stream == null:
		push_warning("Room sound has no loaded stream: " + audio_name)
		return
	if not is_inside_tree():
		push_warning("Room sound requested while the world is outside the SceneTree: " + audio_name)
		return
	audio_player.stream_paused = false
	if audio_name != "ambient":
		# Keep foreground effects distinct: footsteps and an earlier interaction
		# sound must not continue underneath a new door/wardrobe/clock effect.
		_stop_footstep_clip()
		if room_sfx_cutoff_timer != null and is_instance_valid(room_sfx_cutoff_timer):
			room_sfx_cutoff_timer.stop()
		for active_name in room_audio_players:
			if active_name == "ambient":
				continue
			var active_player := room_audio_players.get(active_name) as AudioStreamPlayer
			if active_player != null and is_instance_valid(active_player):
				active_player.stop()
		active_room_sfx_name = audio_name
	audio_player.play()
	if audio_name != "ambient" and room_sfx_cutoff_timer != null and is_instance_valid(room_sfx_cutoff_timer):
		var maximum_duration := float(ROOM_SFX_MAX_DURATION.get(audio_name, 0.8))
		room_sfx_cutoff_timer.start(maximum_duration)
	if not audio_player.playing:
		push_warning("Room sound did not start playback: " + audio_name)


func _stop_active_room_sfx() -> void:
	if active_room_sfx_name.is_empty():
		return
	var active_player := room_audio_players.get(active_room_sfx_name) as AudioStreamPlayer
	if active_player != null and is_instance_valid(active_player):
		active_player.stop()
	active_room_sfx_name = ""

func _stop_room_sound(audio_name: String) -> void:
	var audio_player: AudioStreamPlayer = room_audio_players.get(audio_name)
	if audio_player == null:
		return
	audio_player.stop()

func _play_footstep() -> void:
	if not room_audio_unlocked and OS.has_feature("web"):
		return
	footstep_variant = (footstep_variant + 1) % 2
	var audio_key := "footsteps_a" if footstep_variant == 1 else "footsteps_b"
	var previous_key := "footsteps_b" if audio_key == "footsteps_a" else "footsteps_a"
	_stop_room_sound(previous_key)
	var footsteps_player := room_audio_players.get(audio_key) as AudioStreamPlayer
	if footsteps_player == null or not is_instance_valid(footsteps_player) or footsteps_player.stream == null:
		push_warning("Wooden footstep clip is unavailable: " + audio_key)
		return
	footsteps_player.stream_paused = false
	footsteps_player.play()

func _stop_footstep_clip() -> void:
	for audio_key in ["footsteps_a", "footsteps_b"]:
		_stop_room_sound(audio_key)

func _update_footstep_audio(delta: float) -> void:
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var should_play_footsteps := player.is_on_floor() and horizontal_speed >= 0.35 and not _is_modal_open() and not player_is_seated_at_computer
	if should_play_footsteps:
		footstep_timer = maxf(0.0, footstep_timer - delta)
		if footstep_timer <= 0.0:
			_play_footstep()
			var speed_ratio := clampf(horizontal_speed / maxf(walk_speed, 0.1), 0.0, 1.0)
			footstep_timer = lerpf(FOOTSTEP_INTERVAL_MAX, FOOTSTEP_INTERVAL_MIN, speed_ratio)
	else:
		footstep_timer = 0.0
		_stop_footstep_clip()

func _toggle_bedside_lamp() -> void:
	bedside_lamp_is_on = not bedside_lamp_is_on
	_play_room_sound("lamp_switch")
	if lamp_tween != null and lamp_tween.is_running():
		lamp_tween.kill()
	lamp_tween = create_tween()
	lamp_tween.set_trans(Tween.TRANS_SINE)
	lamp_tween.set_ease(Tween.EASE_IN_OUT)
	var target_energy := LAMP_ON_ENERGY if bedside_lamp_is_on else 0.0
	var target_glow := LAMP_GLOW_ON_ENERGY if bedside_lamp_is_on else 0.0
	lamp_tween.tween_property(bedside_lamp_light, "light_energy", target_energy, 0.22)
	lamp_tween.parallel().tween_property(lamp_shade_material, "emission_energy_multiplier", target_glow, 0.22)
	if imported_lamp_material != null:
		lamp_tween.parallel().tween_property(imported_lamp_material, "emission_energy_multiplier", target_glow, 0.22)
	_show_interaction_text("床头灯", "你" + ("打开" if bedside_lamp_is_on else "关闭") + "了床头灯。")
func _get_cjk_ui_font() -> Font:
	# The compact font is generated during CI/Web export and is intentionally
	# not committed. Native Android projects therefore need a platform fallback.
	if ResourceLoader.exists(CJK_UI_FONT_PATH):
		var embedded_font := load(CJK_UI_FONT_PATH) as Font
		if embedded_font != null:
			return embedded_font

	var fallback_font := SystemFont.new()
	fallback_font.font_names = PackedStringArray([
		"Noto Sans CJK SC",
		"Noto Sans SC",
		"Source Han Sans SC",
		"Noto Sans CJK JP",
		"Noto Sans JP",
		"Droid Sans Fallback",
		"sans-serif"
	])
	fallback_font.allow_system_fallback = true
	return fallback_font


func _build_ui_theme() -> void:
	interface_theme = Theme.new()
	interface_theme.default_font = _get_cjk_ui_font()
	interface_theme.default_font_size = 16


func _apply_ui_theme(control: Control) -> void:
	if control != null and interface_theme != null:
		control.theme = interface_theme


func _build_hud() -> void:
	_build_ui_theme()
	var layer := CanvasLayer.new()
	layer.name = "InteractionUI"
	add_child(layer)

	prompt_label = Label.new()
	prompt_label.anchor_left = 0.5
	prompt_label.anchor_right = 0.5
	prompt_label.anchor_top = 1.0
	prompt_label.anchor_bottom = 1.0
	prompt_label.offset_left = -180
	prompt_label.offset_right = 180
	prompt_label.offset_top = -104
	prompt_label.offset_bottom = -58
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.text = "对准物品后按 E 交互"
	prompt_label.visible = false
	prompt_label.modulate.a = 0.78
	prompt_label.add_theme_font_size_override("font_size", 22)
	prompt_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	_apply_ui_theme(prompt_label)
	layer.add_child(prompt_label)

	# Object descriptions use a quiet subtitle strip instead of a blocking modal.
	subtitle_panel = PanelContainer.new()
	subtitle_panel.name = "InteractionSubtitle"
	subtitle_panel.visible = false
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_ui_theme(subtitle_panel)
	var subtitle_style := StyleBoxFlat.new()
	# Keep this as plain on-screen text, not a second dialogue card.
	subtitle_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	subtitle_style.border_color = Color(0.0, 0.0, 0.0, 0.0)
	subtitle_style.set_border_width_all(0)
	subtitle_style.set_corner_radius_all(0)
	subtitle_style.content_margin_left = 0.0
	subtitle_style.content_margin_right = 0.0
	subtitle_style.content_margin_top = 0.0
	subtitle_style.content_margin_bottom = 0.0
	subtitle_panel.add_theme_stylebox_override("panel", subtitle_style)
	layer.add_child(subtitle_panel)

	var subtitle_column := VBoxContainer.new()
	subtitle_column.add_theme_constant_override("separation", 4)
	subtitle_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.add_child(subtitle_column)

	subtitle_heading = Label.new()
	subtitle_heading.add_theme_font_size_override("font_size", 13)
	subtitle_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_heading.add_theme_color_override("font_color", Color(0.84, 0.75, 0.61, 1.0))
	subtitle_heading.add_theme_color_override("font_outline_color", Color(0.008, 0.012, 0.017, 0.98))
	subtitle_heading.add_theme_constant_override("outline_size", 3)
	subtitle_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_column.add_child(subtitle_heading)

	subtitle_body = Label.new()
	subtitle_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_body.custom_minimum_size = Vector2(0.0, 54.0)
	subtitle_body.add_theme_font_size_override("font_size", 17 if not mobile_controls_active else 16)
	subtitle_body.add_theme_color_override("font_color", Color(0.96, 0.96, 0.93, 1.0))
	subtitle_body.add_theme_color_override("font_outline_color", Color(0.008, 0.012, 0.017, 0.98))
	subtitle_body.add_theme_constant_override("outline_size", 3)
	subtitle_body.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	subtitle_body.add_theme_constant_override("shadow_offset_x", 1)
	subtitle_body.add_theme_constant_override("shadow_offset_y", 2)
	subtitle_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_column.add_child(subtitle_body)

	_layout_interaction_text()
	get_viewport().size_changed.connect(_layout_interaction_text)

	# A small, persistent center reticle makes the raycast target direction explicit.
	crosshair_label = Label.new()
	crosshair_label.name = "CenterCrosshair"
	crosshair_label.text = "＋"
	crosshair_label.anchor_left = 0.5
	crosshair_label.anchor_right = 0.5
	crosshair_label.anchor_top = 0.5
	crosshair_label.anchor_bottom = 0.5
	crosshair_label.offset_left = -8.0
	crosshair_label.offset_top = -13.0
	crosshair_label.offset_right = 8.0
	crosshair_label.offset_bottom = 13.0
	crosshair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair_label.add_theme_font_size_override("font_size", 18)
	crosshair_label.add_theme_color_override("font_color", Color(0.94, 0.91, 0.82, 0.88))
	crosshair_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_ui_theme(crosshair_label)
	layer.add_child(crosshair_label)

func _show_interaction_text(heading_text: String, body_text: String, duration: float = -1.0) -> void:
	if subtitle_panel == null or not is_instance_valid(subtitle_panel):
		return
	subtitle_heading.text = heading_text
	subtitle_body.text = body_text
	subtitle_time_remaining = duration if duration > 0.0 else clampf(3.0 + float(body_text.length()) * 0.055, 4.0, 7.5)
	if subtitle_tween != null and subtitle_tween.is_running():
		subtitle_tween.kill()
	subtitle_panel.visible = true
	subtitle_panel.modulate.a = 0.0
	subtitle_tween = create_tween()
	subtitle_tween.set_trans(Tween.TRANS_CUBIC)
	subtitle_tween.set_ease(Tween.EASE_OUT)
	subtitle_tween.tween_property(subtitle_panel, "modulate:a", 1.0, 0.22)

func _hide_interaction_text() -> void:
	if subtitle_panel == null or not is_instance_valid(subtitle_panel) or not subtitle_panel.visible:
		return
	subtitle_time_remaining = 0.0
	if subtitle_tween != null and subtitle_tween.is_running():
		subtitle_tween.kill()
	subtitle_tween = create_tween()
	subtitle_tween.set_trans(Tween.TRANS_CUBIC)
	subtitle_tween.set_ease(Tween.EASE_IN)
	subtitle_tween.tween_property(subtitle_panel, "modulate:a", 0.0, 0.24)
	subtitle_tween.finished.connect(func() -> void:
		if is_instance_valid(subtitle_panel):
			subtitle_panel.visible = false
			subtitle_panel.modulate.a = 1.0
	)

func _layout_interaction_text() -> void:
	if subtitle_panel == null or not is_instance_valid(subtitle_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.y <= 0.0:
		return
	var panel_width := maxf(240.0, minf(760.0, viewport_size.x - 32.0))
	var panel_height := 112.0 if mobile_controls_active else 108.0
	subtitle_panel.anchor_left = 0.5
	subtitle_panel.anchor_right = 0.5
	subtitle_panel.offset_left = -panel_width * 0.5
	subtitle_panel.offset_right = panel_width * 0.5
	# Pin interaction text to the bottom safe band on both desktop and touch.
	# A fixed bottom anchor avoids the panel drifting toward the reticle on tall/mobile viewports.
	subtitle_panel.anchor_top = 1.0
	subtitle_panel.anchor_bottom = 1.0
	subtitle_panel.offset_top = -(panel_height + 30.0)
	subtitle_panel.offset_bottom = -30.0
func _show_wardrobe_panel() -> void:
	if wardrobe_is_open:
		_show_interaction_text("衣柜", "柜门打开了。里面没有衣物，只有一面朝向墙壁的旧照片。照片中的房间与你所在的房间一模一样。")
	else:
		_show_interaction_text("衣柜", "你把柜门合上了。木头表面留着几道新鲜的划痕，像是有人从里面用指甲抓出来的。")
func _setup_fallback_window_blind() -> void:
	# Keep a real window opening even when the uploaded frame cannot be loaded.
	# The fallback must move the legacy glass/frame onto the measured aperture;
	# leaving those nodes at their old furniture-space coordinates buries them
	# behind the differently-scaled room wall.
	var rear_wall := get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
	var sill := get_node_or_null("Room/LeftWallSill/Collision") as CollisionShape3D
	var header := get_node_or_null("Room/LeftWallHeader/Collision") as CollisionShape3D
	if rear_wall == null or sill == null or header == null:
		push_error("Fallback curtain could not measure the wall opening.")
		return
	var rear_shape := rear_wall.shape as BoxShape3D
	var sill_shape := sill.shape as BoxShape3D
	var header_shape := header.shape as BoxShape3D
	if rear_shape == null or sill_shape == null or header_shape == null:
		push_error("Fallback curtain requires BoxShape3D wall supports.")
		return
	var rear_scale := rear_wall.global_transform.basis.get_scale()
	var sill_scale := sill.global_transform.basis.get_scale()
	var header_scale := header.global_transform.basis.get_scale()
	var opening_near_z := sill.global_position.z - sill_shape.size.z * absf(sill_scale.z) * 0.5
	var opening_far_z := sill.global_position.z + sill_shape.size.z * absf(sill_scale.z) * 0.5
	var opening_bottom_y := sill.global_position.y + sill_shape.size.y * absf(sill_scale.y) * 0.5
	var opening_top_y := header.global_position.y - header_shape.size.y * absf(header_scale.y) * 0.5
	var opening_width := opening_far_z - opening_near_z
	var opening_height := opening_top_y - opening_bottom_y
	if opening_width <= 0.25 or opening_height <= 0.25:
		push_error("Fallback curtain measured an invalid wall opening.")
		return

	var wall_inner_face_x := rear_wall.global_position.x + rear_shape.size.x * absf(rear_scale.x) * 0.5
	var opening_center_y := (opening_bottom_y + opening_top_y) * 0.5
	var opening_center_z := (opening_near_z + opening_far_z) * 0.5
	var window_root := get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_glass := window_root.get_node_or_null("Glass") as MeshInstance3D if window_root != null else null
	var night_view := window_root.get_node_or_null("DistantNightView") as Node3D if window_root != null else null
	var legacy_frame := window_root.get_node_or_null("Frame") as MeshInstance3D if window_root != null else null

	# Refit the old frame and transparent layers in world space. BedroomFurniture
	# and Room deliberately have different X scales, so copying the old local
	# position is not sufficient to align the pane with the wall opening.
	if window_root != null and window_glass != null:
		window_root.global_rotation = Vector3(0.0, PI * 0.5, 0.0)
		var window_parent := window_root.get_parent() as Node3D
		if legacy_frame != null and legacy_frame.mesh != null and window_parent != null:
			var frame_bounds := legacy_frame.get_aabb()
			var parent_scale := window_parent.global_transform.basis.get_scale()
			if frame_bounds.size.x > 0.001 and frame_bounds.size.y > 0.001:
				window_root.scale.x = opening_width / maxf(frame_bounds.size.x * absf(parent_scale.z), 0.0001)
				window_root.scale.y = opening_height / maxf(frame_bounds.size.y * absf(parent_scale.y), 0.0001)
		var glass_offset_world := 0.055 * window_root.global_transform.basis.z.length()
		window_root.global_position = Vector3(
			wall_inner_face_x - glass_offset_world,
			opening_center_y,
			opening_center_z
		)
		var glass_bounds := window_glass.get_aabb()
		var glass_world_width := glass_bounds.size.x * window_glass.global_transform.basis.x.length()
		var glass_world_height := glass_bounds.size.y * window_glass.global_transform.basis.y.length()
		if glass_world_width > 0.001 and glass_world_height > 0.001:
			window_glass.scale.x *= opening_width * 1.02 / glass_world_width
			window_glass.scale.y *= opening_height * 1.02 / glass_world_height
		window_glass.visible = true

		var night_sky := night_view.get_node_or_null("Sky") as MeshInstance3D if night_view != null else null
		if night_sky != null and night_sky.mesh != null:
			var sky_bounds := night_sky.get_aabb()
			var sky_world_width := sky_bounds.size.x * night_sky.global_transform.basis.x.length()
			var sky_world_height := sky_bounds.size.y * night_sky.global_transform.basis.y.length()
			if sky_world_width > 0.001 and sky_world_height > 0.001:
				night_view.scale.x *= opening_width * 1.02 / sky_world_width
				night_view.scale.y *= opening_height * 1.02 / sky_world_height
			night_view.visible = true
		if legacy_frame != null:
			legacy_frame.visible = true
		var preserved_window_layers: Array = []
		if legacy_frame != null:
			preserved_window_layers.append(legacy_frame)
		preserved_window_layers.append(window_glass)
		if night_view != null:
			preserved_window_layers.append(night_view)
		_set_mesh_visibility_recursive_except_many(window_root, false, preserved_window_layers)

	# The fallback fabric is deliberately on the room side of the plaster face,
	# not at the old Curtains node position (which is behind the wall).
	var curtain_root := Node3D.new()
	curtain_root.name = "FallbackAnimatedCurtain"
	add_child(curtain_root)
	curtain_root.global_position = Vector3(
		wall_inner_face_x + 0.065,
		opening_center_y,
		opening_center_z
	)
	curtain_root.global_rotation = Vector3(0.0, PI * 0.5, 0.0)

	var fabric := StandardMaterial3D.new()
	fabric.albedo_color = Color(0.58, 0.53, 0.46, 1.0)
	fabric.roughness = 1.0
	fabric.metallic = 0.0
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pleat_material := StandardMaterial3D.new()
	pleat_material.albedo_color = Color(0.39, 0.35, 0.30, 1.0)
	pleat_material.roughness = 1.0

	var roller := MeshInstance3D.new()
	roller.name = "CurtainRoller"
	var roller_mesh := CylinderMesh.new()
	roller_mesh.top_radius = 0.035
	roller_mesh.bottom_radius = 0.035
	roller_mesh.height = opening_width * 0.94
	roller.mesh = roller_mesh
	roller.rotation.z = PI * 0.5
	roller.position.y = opening_height * 0.46
	roller.material_override = pleat_material
	curtain_root.add_child(roller)

	var cloth := MeshInstance3D.new()
	cloth.name = "FallbackCurtainCloth"
	var cloth_width := opening_width * 0.94
	var cloth_height := opening_height * 0.94
	var cloth_mesh := _build_pleated_curtain_mesh(cloth_width, cloth_height, 0.018, 14)
	cloth.mesh = cloth_mesh
	cloth.material_override = fabric
	curtain_root.add_child(cloth)
	var hem := MeshInstance3D.new()
	hem.name = "FallbackCurtainHem"
	var hem_mesh := BoxMesh.new()
	hem_mesh.size = Vector3(cloth_width * 0.98, 0.028, 0.035)
	hem.mesh = hem_mesh
	hem.position.y = -cloth_height * 0.48
	hem.material_override = pleat_material
	cloth.add_child(hem)

	var fallback_blind_body := StaticBody3D.new()
	fallback_blind_body.name = "FallbackCurtainCollision"
	fallback_blind_body.collision_layer = 1
	fallback_blind_body.collision_mask = 1
	curtain_root.add_child(fallback_blind_body)
	var fallback_blind_collision := CollisionShape3D.new()
	fallback_blind_collision.name = "CurtainClothCollider"
	var fallback_blind_box := BoxShape3D.new()
	fallback_blind_box.size = Vector3(cloth_width * 0.94, cloth_height * 0.94, 0.055)
	fallback_blind_collision.shape = fallback_blind_box
	fallback_blind_collision.position = cloth.position
	fallback_blind_body.add_child(fallback_blind_collision)
	window_blind_collision = fallback_blind_collision
	window_blind_collision_full_height = fallback_blind_box.size.y

	# Remove every old static curtain part (folds, hems, rod and ties too), not
	# just the two large cloth panels. Otherwise those pieces can remain buried
	# in the plaster and form a second, immovable curtain silhouette.
	var old_curtains := get_node_or_null("BedroomFurniture/Curtains")
	if old_curtains != null:
		for old_mesh_node in old_curtains.find_children("*", "MeshInstance3D", true, false):
			var old_mesh := old_mesh_node as MeshInstance3D
			if old_mesh != null:
				old_mesh.visible = false

	# Put the interaction volume in front of the wall as well. The legacy area
	# used the old furniture-space X coordinate and could be buried behind plaster.
	var window_area := get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if window_area != null:
		var area_collision := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var area_parent := window_area.get_parent() as Node3D
		var area_parent_scale := area_parent.global_transform.basis.get_scale() if area_parent != null else Vector3.ONE
		if area_collision != null and area_collision.shape is BoxShape3D:
			var fitted_area_shape := (area_collision.shape as BoxShape3D).duplicate() as BoxShape3D
			fitted_area_shape.size = Vector3(
				opening_width / maxf(absf(area_parent_scale.z), 0.0001),
				opening_height / maxf(absf(area_parent_scale.y), 0.0001),
				0.72 / maxf(absf(area_parent_scale.x), 0.0001)
			)
			area_collision.shape = fitted_area_shape
			area_collision.position = Vector3.ZERO
			area_collision.rotation = Vector3.ZERO
			area_collision.scale = Vector3.ONE
		window_area.scale = Vector3.ONE
		window_area.global_rotation = Vector3(0.0, PI * 0.5, 0.0)
		window_area.global_position = Vector3(
			wall_inner_face_x + 0.36 + 0.06,
			opening_center_y,
			opening_center_z
		)

	window_blind_mesh = cloth
	window_blind_lowered_position = Vector3.ZERO
	window_blind_raised_position = Vector3(0.0, opening_height * 0.46, 0.0)
	if window_area != null and window_glass != null:
		_configure_window_glass_interaction_area(
			window_area,
			window_glass,
			opening_width,
			opening_height,
			Vector3(0.0, PI * 0.5, 0.0)
		)
	curtain_interaction_area = _create_curtain_interaction_area(
		curtain_root,
		cloth,
		cloth_width,
		cloth_height,
		0.16
	)
	print("Fallback animated curtain placed in front of the wall opening: plane X=%.3f, glass plane X=%.3f, opening=%s." % [
		curtain_root.global_position.x,
		window_glass.global_position.x if window_glass != null else -999.0,
		Vector2(opening_width, opening_height)
	])


func _configure_window_glass_interaction_area(
	area: Area3D,
	glass: MeshInstance3D,
	opening_width: float,
	opening_height: float,
	window_rotation: Vector3
) -> void:
	if area == null or glass == null:
		push_error("Window glass interaction requires the WindowInteraction Area3D and Glass mesh.")
		return
	var collision := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D):
		push_error("WindowInteraction requires a BoxShape3D ray-pick volume.")
		return
	# The old 1 m-deep box occupied the whole room-side space and swallowed rays
	# before they could reach the glass. Keep this volume shallow and on the pane.
	var global_scale := area.global_transform.basis.get_scale()
	var glass_shape := (collision.shape as BoxShape3D).duplicate() as BoxShape3D
	# Reserve a dedicated 30 cm strip around the roller for the rolled-up
	# curtain's touch target. Keep the pane target lower so it can never swallow
	# the roller tap when the cloth is raised.
	glass_shape.size = Vector3(
		opening_width * 0.92 / maxf(absf(global_scale.x), 0.0001),
		opening_height * 0.76 / maxf(absf(global_scale.y), 0.0001),
		0.14 / maxf(absf(global_scale.z), 0.0001)
	)
	collision.shape = glass_shape
	collision.position = Vector3(
		0.0,
		-opening_height * 0.10 / maxf(absf(global_scale.y), 0.0001),
		0.0
	)
	collision.rotation = Vector3.ZERO
	collision.scale = Vector3.ONE
	area.scale = Vector3.ONE
	area.global_rotation = window_rotation
	area.global_position = glass.global_position + Vector3(0.055, 0.0, 0.0)
	area.collision_layer = 2
	area.collision_mask = 0
	area.input_ray_pickable = true
	area.monitoring = false
	area.monitorable = false
	area.add_to_group("window_interaction")
	area.set_meta("max_interaction_distance", interaction_distance)
	window_glass_interaction_area = area


func _create_curtain_interaction_area(
	parent: Node3D,
	cloth: MeshInstance3D,
	cloth_width: float,
	cloth_height: float,
	local_depth: float
) -> Area3D:
	if parent == null or cloth == null:
		push_error("Curtain interaction requires a parent and cloth mesh.")
		return null
	var area := Area3D.new()
	area.name = "CurtainInteraction"
	area.collision_layer = 2
	area.collision_mask = 0
	area.monitoring = true
	area.monitorable = true
	area.input_ray_pickable = true
	area.add_to_group("curtain_interaction")
	area.set_meta("max_interaction_distance", interaction_distance)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(cloth_width * 0.94, cloth_height * 0.94, local_depth)
	collision.shape = shape
	area.set_meta("full_cloth_hitbox_height", shape.size.y)
	area.add_child(collision)
	parent.add_child(area)
	area.position = cloth.position
	# The cloth shrinks vertically when rolled, but its interaction Area keeps
	# its own transform so the roller remains easy to tap. Its BoxShape3D is
	# resized independently to a fixed world-space hotspot.
	area.scale = Vector3(cloth.scale.x, 1.0, cloth.scale.z)
	return area


func _sync_window_glass_interaction_availability() -> void:
	if window_glass_interaction_area == null or not is_instance_valid(window_glass_interaction_area):
		window_glass_interaction_area = get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if window_glass_interaction_area == null:
		return
	var can_interact_with_glass := (
		window_blind_is_raised
		and window_blind_mesh != null
		and is_instance_valid(window_blind_mesh)
	)
	window_glass_interaction_area.monitoring = can_interact_with_glass
	window_glass_interaction_area.monitorable = can_interact_with_glass


func _make_fabric086_curtain_material(tint: Color) -> StandardMaterial3D:
	var material_path := "res://Fabric086_1K-JPG.tres"
	var source_material := load(material_path) as StandardMaterial3D
	if source_material == null:
		push_error("Required Fabric086 curtain material could not be loaded: " + material_path)
		return null
	var fabric := source_material.duplicate() as StandardMaterial3D
	if fabric == null:
		push_error("Could not duplicate the Fabric086 curtain material.")
		return null
	if (
		fabric.albedo_texture == null
		or fabric.normal_texture == null
		or fabric.roughness_texture == null
		or fabric.heightmap_texture == null
	):
		push_error("Fabric086 curtain material is missing one or more PBR texture maps.")
		return null
	fabric.resource_name = "NULL_ROOM_Fabric086_Curtain"
	fabric.albedo_color = tint
	fabric.roughness = 0.98
	fabric.metallic = 0.0
	fabric.metallic_specular = 0.08
	# More repeats make the 1K weave read as fine textile at room scale instead
	# of a broad mottled surface across the whole two-metre curtain.
	fabric.uv1_scale = Vector3(3.2, 2.4, 1.0)
	fabric.normal_enabled = true
	fabric.normal_scale = 0.72
	fabric.heightmap_enabled = true
	# Keep displacement subtle: the mesh carries the large drape folds and the
	# normal map supplies the small woven-fibre relief.
	fabric.heightmap_scale = 0.018
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.emission_enabled = true
	fabric.emission_texture = fabric.albedo_texture
	fabric.emission = Color(0.48, 0.50, 0.55, 1.0)
	fabric.emission_energy_multiplier = 0.02
	return fabric


func _add_clear_window_frame_rail(
	frame_root: Node3D,
	part_name: String,
	part_size: Vector3,
	part_position: Vector3,
	wood_material: StandardMaterial3D
) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var box := BoxMesh.new()
	box.size = part_size
	part.mesh = box
	part.position = part_position
	part.set_surface_override_material(0, wood_material)
	part.set_meta("uses_wood036_pbr", true)
	part.set_meta("is_clear_window_frame_rail", true)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	frame_root.add_child(part)
	return part


func _populate_clear_window_frame_rails(
	frame_root: Node3D,
	opening_width: float,
	opening_height: float,
	frame_depth: float,
	wood_material: StandardMaterial3D
) -> bool:
	if frame_root == null or opening_width <= 0.25 or opening_height <= 0.25 or frame_depth <= 0.005 or wood_material == null:
		return false
	var rail_width := minf(0.085, opening_width * 0.055)
	var rail_height := minf(0.085, opening_height * 0.055)
	var mullion_width := minf(0.045, opening_width * 0.03)
	var half_width := opening_width * 0.5
	var half_height := opening_height * 0.5
	_add_clear_window_frame_rail(frame_root, "TopRail", Vector3(opening_width, rail_height, frame_depth), Vector3(0.0, half_height - rail_height * 0.5, 0.0), wood_material)
	_add_clear_window_frame_rail(frame_root, "BottomSill", Vector3(opening_width, rail_height, frame_depth), Vector3(0.0, -half_height + rail_height * 0.5, 0.0), wood_material)
	_add_clear_window_frame_rail(frame_root, "LeftStile", Vector3(rail_width, opening_height, frame_depth), Vector3(-half_width + rail_width * 0.5, 0.0, 0.0), wood_material)
	_add_clear_window_frame_rail(frame_root, "RightStile", Vector3(rail_width, opening_height, frame_depth), Vector3(half_width - rail_width * 0.5, 0.0, 0.0), wood_material)
	_add_clear_window_frame_rail(frame_root, "CenterMullion", Vector3(mullion_width, maxf(opening_height - 2.0 * rail_height, 0.1), frame_depth), Vector3.ZERO, wood_material)
	frame_root.set_meta("uses_clear_window_frame_rails", true)
	frame_root.set_meta("has_opaque_aperture_backing", false)
	return true


func _apply_window_glass_material(glass: MeshInstance3D) -> void:
	if glass == null:
		return
	var glass_material := StandardMaterial3D.new()
	glass_material.resource_name = "NULL_ROOM_CoolWindowGlass"
	# Keep the pane optically clear; the night scenery, not a grey backing surface,
	# provides the visible image through the opening.
	glass_material.albedo_color = Color(0.88, 0.94, 1.0, 0.035)
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.metallic = 0.0
	glass_material.metallic_specular = 0.24
	glass_material.roughness = 0.055
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	glass.material_override = glass_material
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.visible = true
	glass.set_meta("uses_tinted_window_glass", true)


func _setup_imported_window_visual() -> void:
	var curtains := get_node_or_null("BedroomFurniture/Curtains") as Node3D
	var window_root := get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_area := get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if curtains == null or window_root == null or window_area == null:
		push_error("Optimized independent window frame exists, but the original window/curtain/interaction nodes are missing.")
		return
	var window_glass := window_root.get_node_or_null("Glass") as MeshInstance3D
	var night_view := window_root.get_node_or_null("DistantNightView") as Node3D
	if window_glass == null or night_view == null:
		push_error("Optimized independent window frame requires the preserved glass and night-view layers.")
		return

	# Remove any legacy grey backing panes that may have survived an older scene instance.
	var legacy_backing := get_node_or_null("TwoTallGreyWindowPanes")
	if legacy_backing != null:
		legacy_backing.queue_free()

	_apply_window_glass_material(window_glass)

	# The uploaded window GLB is one opaque primitive without independent
	# frame/glass parts. Bypass the whole solid asset; build an open wooden frame
	# around the transparent pane and the existing night-view background.
	for scenery_node in night_view.find_children("*", "MeshInstance3D", true, false):
		var scenery_mesh := scenery_node as MeshInstance3D
		if scenery_mesh != null and (
			str(scenery_mesh.name).begins_with("Building")
			or str(scenery_mesh.name).begins_with("WindowLit")
			or str(scenery_mesh.name) == "Moon"
		):
			scenery_mesh.visible = false
	var window_wood_material := _make_window_pbr_material(
		"res://Wood036_2K-JPG_Color.jpg",
		"res://Wood036_2K-JPG_NormalGL.jpg",
		"res://Wood036_2K-JPG_Roughness.jpg",
		Color(0.86, 0.72, 0.56, 1.0),
		Vector3(2.0, 2.0, 1.0),
		0.84,
		0.48
	)
	print("Clear window frame PBR loaded: %s/%s/%s" % [
		str(window_wood_material.albedo_texture != null),
		str(window_wood_material.normal_texture != null),
		str(window_wood_material.roughness_texture != null)
	])


	# Measure the real wall aperture from the four collision solids. The old
	# fixed 2.62 x 1.87 fit was unrelated to the opening and caused the frame to
	# overlap the wall or float beyond it whenever the wall layout changed.
	var rear_wall_collision := get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
	var front_wall_collision := get_node_or_null("Room/LeftWallFront/Collision") as CollisionShape3D
	var sill_collision := get_node_or_null("Room/LeftWallSill/Collision") as CollisionShape3D
	var header_collision := get_node_or_null("Room/LeftWallHeader/Collision") as CollisionShape3D
	if rear_wall_collision == null or front_wall_collision == null or sill_collision == null or header_collision == null:
		push_error("Window aperture collision solids are incomplete; obsolete window visuals remain disabled.")
		return
	var rear_shape := rear_wall_collision.shape as BoxShape3D
	var front_shape := front_wall_collision.shape as BoxShape3D
	var sill_shape := sill_collision.shape as BoxShape3D
	var header_shape := header_collision.shape as BoxShape3D
	if rear_shape == null or front_shape == null or sill_shape == null or header_shape == null:
		push_error("Window aperture collision solids are not BoxShape3D; obsolete window visuals remain disabled.")
		return
	# The room shell and furniture intentionally use different parent scales.
	# Transform every collision half-extent into world space before measuring the
	# opening. The side-wall segments and the sill/header must describe the same
	# span; use the common sill/header span and reject a mismatch instead of
	# stretching the uploaded frame to fit inconsistent wall geometry.
	var rear_world_scale := rear_wall_collision.global_transform.basis.get_scale()
	var front_world_scale := front_wall_collision.global_transform.basis.get_scale()
	var sill_world_scale := sill_collision.global_transform.basis.get_scale()
	var header_world_scale := header_collision.global_transform.basis.get_scale()
	var wall_cutout_near_z := rear_wall_collision.global_position.z + rear_shape.size.z * absf(rear_world_scale.z) * 0.5
	var wall_cutout_far_z := front_wall_collision.global_position.z - front_shape.size.z * absf(front_world_scale.z) * 0.5
	var sill_near_z := sill_collision.global_position.z - sill_shape.size.z * absf(sill_world_scale.z) * 0.5
	var sill_far_z := sill_collision.global_position.z + sill_shape.size.z * absf(sill_world_scale.z) * 0.5
	var header_near_z := header_collision.global_position.z - header_shape.size.z * absf(header_world_scale.z) * 0.5
	var header_far_z := header_collision.global_position.z + header_shape.size.z * absf(header_world_scale.z) * 0.5
	# Use the common span of sill and header so a mismatch cannot stretch the
	# frame beyond either support. Verify that this span remains inside the
	# larger opening left by the two side-wall collision solids.
	var opening_near_z := maxf(sill_near_z, header_near_z)
	var opening_far_z := minf(sill_far_z, header_far_z)
	var opening_bottom_y := sill_collision.global_position.y + sill_shape.size.y * absf(sill_world_scale.y) * 0.5
	var opening_top_y := header_collision.global_position.y - header_shape.size.y * absf(header_world_scale.y) * 0.5
	var opening_width := opening_far_z - opening_near_z
	var opening_height := opening_top_y - opening_bottom_y
	var aperture_edge_mismatch := maxf(
		absf(opening_near_z - wall_cutout_near_z),
		absf(opening_far_z - wall_cutout_far_z)
	)
	if opening_width <= 0.25 or opening_height <= 0.25 or aperture_edge_mismatch > 0.02:
		push_error("Measured window supports do not align with the wall cut-out (%.3f m edge mismatch; aperture %s x %s); obsolete window visuals remain disabled." % [aperture_edge_mismatch, opening_width, opening_height])
		return
	var opening_center_world := Vector3(
		rear_wall_collision.global_position.x,
		(opening_bottom_y + opening_top_y) * 0.5,
		(opening_near_z + opening_far_z) * 0.5
	)
	var window_frame_parent := curtains.get_parent() as Node3D
	if window_frame_parent == null:
		push_error("Window assembly parent is missing; obsolete window visuals remain disabled.")
		return
	# The room shell is scaled to 0.68 on X, while furniture is scaled to
	# 0.8. The wall's centre is therefore not the visible window plane. Put the
	# glass at the inner wall face and move the frame/curtains into the room;
	# centring the whole assembly inside the wall buries the frame in plaster.
	var wall_thickness_world := rear_shape.size.x * absf(rear_world_scale.x)
	var wall_inner_face_x := rear_wall_collision.global_position.x + wall_thickness_world * 0.5
	# Resize the preserved glass and night-sky backdrop to the measured opening.
	var legacy_window_frame := window_root.get_node_or_null("Frame") as MeshInstance3D
	var window_root_parent := window_root.get_parent() as Node3D
	if legacy_window_frame != null and legacy_window_frame.mesh != null and window_root_parent != null:
		var legacy_frame_bounds := legacy_window_frame.get_aabb()
		var window_parent_scale := window_root_parent.global_transform.basis.get_scale()
		if legacy_frame_bounds.size.x > 0.001 and legacy_frame_bounds.size.y > 0.001:
			window_root.scale.x = opening_width / maxf(legacy_frame_bounds.size.x * absf(window_parent_scale.x), 0.0001)
			window_root.scale.y = opening_height / maxf(legacy_frame_bounds.size.y * absf(window_parent_scale.y), 0.0001)
	var glass_offset_world := 0.055 * absf(window_root.global_transform.basis.get_scale().z)
	var glass_center_world := opening_center_world
	glass_center_world.x = wall_inner_face_x - glass_offset_world
	window_root.global_position = glass_center_world

	# The legacy frame mesh is larger than its glass insert. Scaling only the
	# parent to the outer frame left a visible plaster gap around the pane.
	# Expand the glass and night-sky layer independently so both cover the full
	# measured aperture, with a tiny overlap hidden beneath the wooden frame.
	var glass_mesh_bounds := window_glass.get_aabb()
	var glass_world_width := glass_mesh_bounds.size.x * window_glass.global_transform.basis.x.length()
	var glass_world_height := glass_mesh_bounds.size.y * window_glass.global_transform.basis.y.length()
	if glass_world_width > 0.001 and glass_world_height > 0.001:
		window_glass.scale.x *= opening_width * 1.02 / glass_world_width
		window_glass.scale.y *= opening_height * 1.02 / glass_world_height
	var night_sky := night_view.get_node_or_null("Sky") as MeshInstance3D
	if night_sky != null and night_sky.mesh != null:
		var sky_mesh_bounds := night_sky.get_aabb()
		var sky_world_width := sky_mesh_bounds.size.x * night_sky.global_transform.basis.x.length()
		var sky_world_height := sky_mesh_bounds.size.y * night_sky.global_transform.basis.y.length()
		if sky_world_width > 0.001 and sky_world_height > 0.001:
			night_view.scale.x *= opening_width * 1.02 / sky_world_width
			night_view.scale.y *= opening_height * 1.02 / sky_world_height

	# DistantNightView/Sky is an opaque rectangular backplate, not glass. The
	# room environment already provides a near-black exterior, so remove every
	# backdrop mesh instead of leaving a solid slab behind the transparent pane.
	night_view.visible = false
	night_view.set_meta("window_backdrop_geometry_removed", true)
	for backdrop_node in night_view.find_children("*", "MeshInstance3D", true, false):
		var backdrop_mesh := backdrop_node as MeshInstance3D
		if backdrop_mesh != null:
			backdrop_mesh.visible = false
			backdrop_mesh.queue_free()

	# Fit the imported frame to the opening, but position its depth envelope on
	# the room side of the wall instead of burying it at the wall centre.
	var fitted_window_height := opening_height
	var aperture_depth_world := minf(0.065, maxf(0.04, wall_thickness_world * 0.14))
	var fitted_window_center := opening_center_world
	# Keep the imported wooden frame aligned to the wall aperture. The movable
	# cloth is offset independently below, beyond the frame and plaster face.
	fitted_window_center.x = wall_inner_face_x - aperture_depth_world * 0.30
	curtains.global_position = fitted_window_center
	curtains.global_rotation = window_root.global_rotation

	# WindowInteraction belongs to the pane; the moving cloth gets a separate Area3D.
	_configure_window_glass_interaction_area(
		window_area,
		window_glass,
		opening_width,
		opening_height,
		window_root.global_rotation
	)
	var fitted_window_frame := Node3D.new()
	fitted_window_frame.name = "OptimizedWindowFrameModel"
	curtains.add_child(fitted_window_frame)
	fitted_window_frame.global_transform = Transform3D(
		Basis.from_euler(Vector3(0.0, PI * 0.5, 0.0)),
		Vector3(wall_inner_face_x + aperture_depth_world * 0.5, opening_center_world.y, opening_center_world.z)
	)
	if not _populate_clear_window_frame_rails(
		fitted_window_frame, opening_width, fitted_window_height, aperture_depth_world, window_wood_material
	):
		fitted_window_frame.queue_free()
		push_error("Could not generate separate timber rails for the window aperture.")
		return
	var fitted_window_world_bounds := _get_global_mesh_bounds(fitted_window_frame)
	if (
		absf(fitted_window_world_bounds.size.x - aperture_depth_world) > 0.02
		or absf(fitted_window_world_bounds.size.y - fitted_window_height) > 0.02
		or absf(fitted_window_world_bounds.size.z - opening_width) > 0.02
	):
		fitted_window_frame.queue_free()
		push_error("Separate timber rails do not match the clear aperture bounds: %s" % str(fitted_window_world_bounds.size))
		return
	print("Open window frame built from five timber rails: %s x %s." % [str(opening_width), str(fitted_window_height)])

	# The wooden frame is separate from the movable roller blind. The blind is
	# generated as a mobile-friendly roller cylinder and black cloth panel.
	_set_mesh_visibility_recursive_except(curtains, false, fitted_window_frame)
	_set_mesh_visibility_recursive_except_many(window_root, false, [window_glass, night_view])
	var roller_root := Node3D.new()
	roller_root.name = "NewRollerBlind"
	# Place the blind from the imported frame's measured world-space edge, not
	# from the requested aperture depth. GLB import transforms can make those
	# differ; using the aperture estimate let the roller clip through the wood.
	# Curtains local +Z maps to world +X (room side).
	var curtains_width_scale := maxf(curtains.global_transform.basis.x.length(), 0.0001)
	var curtains_height_scale := maxf(curtains.global_transform.basis.y.length(), 0.0001)
	var curtains_depth_scale := maxf(curtains.global_transform.basis.z.length(), 0.0001)
	var frame_room_side_x := maxf(fitted_window_world_bounds.end.x, wall_inner_face_x + aperture_depth_world)
	var roller_radius_world := 0.035
	# Attach first, then place the assembly in world space. This avoids relying
	# on the imported frame's local axis/handedness to decide which side of the
	# plaster wall is "inside" the room.
	curtains.add_child(roller_root)
	# Sit the fabric just beyond the imported frame's room-facing edge.
	# A large offset made the blind float away from the window; this small,
	# measured clearance is enough to keep it in front of the plaster surface.
	var curtain_plane_x := maxf(
		frame_room_side_x,
		wall_inner_face_x + aperture_depth_world
	) + 0.09
	roller_root.global_position = Vector3(
		curtain_plane_x,
		opening_center_world.y,
		opening_center_world.z
	)
	roller_root.global_rotation = curtains.global_rotation
	var roller := MeshInstance3D.new()
	roller.name = "RollerCylinder"
	var roller_mesh := CylinderMesh.new()
	roller_mesh.top_radius = roller_radius_world / curtains_depth_scale
	roller_mesh.bottom_radius = roller_radius_world / curtains_depth_scale
	roller_mesh.height = maxf(opening_width * 0.92, 0.3) / curtains_width_scale
	roller.mesh = roller_mesh
	var roller_material := StandardMaterial3D.new()
	roller_material.albedo_color = Color(0.035, 0.032, 0.030)
	roller_material.roughness = 0.82
	roller.material_override = roller_material
	roller.rotation.z = PI * 0.5
	# Local X is the window width axis. Convert requested world dimensions
	# through the actual parent scale so the roller and cloth retain their size.
	roller.position = Vector3(0.0, opening_height * 0.46 / curtains_height_scale, 0.0)
	roller_root.add_child(roller)
	var blind := MeshInstance3D.new()
	blind.name = "DroppedBlindCloth"
	var blind_width := maxf(opening_width * 0.94, 0.25) / curtains_width_scale
	var blind_height := opening_height * 0.94 / curtains_height_scale
	var blind_mesh := _build_pleated_curtain_mesh(
		blind_width,
		blind_height,
		0.048 / curtains_depth_scale,
		16
	)
	blind.mesh = blind_mesh
	var blind_material := _make_fabric086_curtain_material(Color(0.24, 0.25, 0.28, 1.0))
	if blind_material == null:
		return
	blind.material_override = blind_material
	blind.set_meta("uses_fabric086_pbr", true)
	blind.set_meta("has_analytic_normals_and_tangents", true)
	blind.set_meta("curtain_fold_count", 16)
	blind.visible = true
	print("Roller blind PBR: albedo=%s normal=%s roughness=%s tint=%s" % [
		str(blind_material.albedo_texture != null),
		str(blind_material.normal_texture != null),
		str(blind_material.roughness_texture != null),
		str(blind_material.albedo_color)
	])
	blind.position = Vector3.ZERO
	roller_root.add_child(blind)
	curtain_interaction_area = _create_curtain_interaction_area(
		roller_root,
		blind,
		blind_width,
		blind_height,
		0.16 / curtains_depth_scale
	)

	# Physical curtain blocker follows the visible cloth instead of remaining
	# as a full-height invisible wall after the blind is raised.
	var blind_body := StaticBody3D.new()
	blind_body.name = "AnimatedCurtainCollision"
	# Cloth is not a solid wall. Keep a shape for animation diagnostics, but
	# remove it from body collision so it can never block approaching the window.
	blind_body.collision_layer = 0
	blind_body.collision_mask = 0
	roller_root.add_child(blind_body)
	var blind_collision := CollisionShape3D.new()
	blind_collision.name = "CurtainClothCollider"
	var blind_box := BoxShape3D.new()
	blind_box.size = Vector3(blind_width * 0.94, blind_height * 0.94, 0.055 / curtains_depth_scale)
	blind_collision.shape = blind_box
	blind_body.add_child(blind_collision)
	window_blind_collision = blind_collision
	window_blind_collision_full_height = blind_box.size.y

	# The pleats are built into the cloth surface itself. A continuous wave mesh
	# avoids the old paper-board silhouette and the detached dark box ridges.
	var hem_material := blind_material.duplicate() as StandardMaterial3D
	hem_material.resource_name = "NULL_ROOM_Fabric086_CurtainHem"
	hem_material.albedo_color = Color(0.27, 0.28, 0.31, 1.0)
	var curtain_hem := MeshInstance3D.new()
	curtain_hem.name = "CurtainBottomHem"
	var curtain_hem_mesh := BoxMesh.new()
	curtain_hem_mesh.size = Vector3(blind_width * 0.98, 0.025 / curtains_height_scale, 0.035 / curtains_depth_scale)
	curtain_hem.mesh = curtain_hem_mesh
	curtain_hem.position.y = -blind_height * 0.48
	curtain_hem.material_override = hem_material
	blind.add_child(curtain_hem)
	window_blind_mesh = blind
	window_blind_lowered_position = blind.position
	window_blind_raised_position = Vector3(0.0, opening_height * 0.46 / curtains_height_scale, 0.0)
	var roller_world_bounds := _get_global_mesh_bounds(roller_root)
	print("Window blind clearance: frame room edge=%s, blind near edge=%s, gap=%s" % [
		frame_room_side_x,
		roller_world_bounds.position.x,
		roller_world_bounds.position.x - frame_room_side_x
	])
	# Do not add a second set of dark edge bars over the uploaded frame.
	# The imported frame already closes the aperture; extra boxes were producing
	# a visibly doubled, nearly black border on top of the wooden mullions.
	var old_blockers := window_root.get_node_or_null("WindowDarkEdgeBlockers")
	if old_blockers != null:
		old_blockers.queue_free()


func _setup_legacy_computer_screen() -> void:
	# Keep a controllable fallback screen for scene variants without the imported GLB.
	var legacy_screen := get_node_or_null("BedroomFurniture/Desk/ComputerMonitor/Screen") as MeshInstance3D
	if legacy_screen != null:
		var source_material := legacy_screen.get_active_material(0) as BaseMaterial3D
		if source_material != null:
			computer_screen_material = source_material.duplicate() as BaseMaterial3D
			computer_screen_material.emission_enabled = true
			computer_screen_material.emission = Color(0.06, 0.42, 0.64, 1.0)
			computer_screen_material.emission_energy_multiplier = 0.0
			legacy_screen.material_override = computer_screen_material

	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	if desk == null:
		return
	computer_screen_light = OmniLight3D.new()
	computer_screen_light.name = "ComputerScreenLight"
	computer_screen_light.position = Vector3(0.0, 1.34, -0.04)
	computer_screen_light.light_color = Color(0.28, 0.52, 0.78, 1.0)
	computer_screen_light.light_energy = 0.0
	computer_screen_light.omni_range = 0.82
	computer_screen_light.shadow_enabled = false
	desk.add_child(computer_screen_light)


func _setup_imported_computer_screen_surface(imported_set: Node3D, use_new_model_profile: bool = false) -> bool:
	# Extract the actual CRT glass triangles from the imported high-poly computer mesh.
	# The mesh is densely tessellated, so use a small degeneracy threshold rather than
	# discarding valid sub-millimeter triangles from the screen surface.
	var mesh_nodes: Array[Node] = []
	if imported_set is MeshInstance3D:
		mesh_nodes.append(imported_set)
	mesh_nodes.append_array(imported_set.find_children("*", "MeshInstance3D", true, false))

	for mesh_node in mesh_nodes:
		var source_mesh := mesh_node as MeshInstance3D
		if source_mesh == null or not (source_mesh.mesh is ArrayMesh):
			continue
		# All screen-region measurements are expressed in imported_set local space.
		# The old code filtered root-space coordinates against mesh-local vertices,
		# then parented the overlay under that transformed mesh; this displaced the
		# blue cap off the CRT glass on the phone build.
		var mesh_to_imported := Transform3D.IDENTITY
		var transform_cursor: Node = source_mesh
		while transform_cursor != imported_set:
			if not (transform_cursor is Node3D):
				break
			mesh_to_imported = (transform_cursor as Node3D).transform * mesh_to_imported
			transform_cursor = transform_cursor.get_parent()
		if transform_cursor != imported_set:
			continue
		var source_array_mesh := source_mesh.mesh as ArrayMesh
		for surface_index in range(source_array_mesh.get_surface_count()):
			if source_array_mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var source_arrays: Array = source_array_mesh.surface_get_arrays(surface_index)
			var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
			var source_uvs: PackedVector2Array = source_arrays[Mesh.ARRAY_TEX_UV]
			var source_indices: PackedInt32Array = source_arrays[Mesh.ARRAY_INDEX]
			if source_vertices.is_empty() or source_uvs.size() != source_vertices.size():
				continue
			if not source_indices.is_empty() and source_indices.size() % 3 != 0:
				continue
			if source_indices.is_empty() and source_vertices.size() % 3 != 0:
				continue

			# Keep the two winding directions separate while scanning. A GLTF importer
			# may reverse all faces; choosing the dominant direction handles that
			# without adding the small set of back-facing edge triangles.
			var positive_vertices := PackedVector3Array()
			var positive_normals := PackedVector3Array()
			var positive_uvs := PackedVector2Array()
			var negative_vertices := PackedVector3Array()
			var negative_normals := PackedVector3Array()
			var negative_uvs := PackedVector2Array()
			var positive_triangle_count := 0
			var negative_triangle_count := 0

			var triangle_limit := source_indices.size() if not source_indices.is_empty() else source_vertices.size()
			for triangle_start in range(0, triangle_limit - 2, 3):
				var index_a := source_indices[triangle_start] if not source_indices.is_empty() else triangle_start
				var index_b := source_indices[triangle_start + 1] if not source_indices.is_empty() else triangle_start + 1
				var index_c := source_indices[triangle_start + 2] if not source_indices.is_empty() else triangle_start + 2
				if index_a < 0 or index_b < 0 or index_c < 0:
					continue
				if index_a >= source_vertices.size() or index_b >= source_vertices.size() or index_c >= source_vertices.size():
					continue

				var vertex_a := mesh_to_imported * source_vertices[index_a]
				var vertex_b := mesh_to_imported * source_vertices[index_b]
				var vertex_c := mesh_to_imported * source_vertices[index_c]
				var face_cross := (vertex_b - vertex_a).cross(vertex_c - vertex_a)
				if face_cross.length_squared() < 0.000000000000000001:
					continue
				var face_normal := face_cross.normalized()
				if absf(face_normal.z) < 0.78:
					continue
				var center := (vertex_a + vertex_b + vertex_c) / 3.0
				# The replacement is a single combined mesh. Its CRT is the broad
				# +Z-facing plane measured at Z≈-0.133; use its own glass bounds.
				if use_new_model_profile:
					if face_normal.z < 0.90:
						continue
					if center.x < -0.18 or center.x > 0.46:
						continue
					if center.y < 0.18 or center.y > 0.55:
						continue
					if center.z < -0.15 or center.z > -0.11:
						continue
				else:
					if center.x < -0.275 or center.x > 0.025:
						continue
					if center.y < 0.245 or center.y > 0.475 or center.z < 0.06:
						continue

				var outward_normal := face_normal
				if face_normal.z >= 0.0:
					positive_vertices.append(vertex_a + outward_normal * 0.001)
					positive_vertices.append(vertex_b + outward_normal * 0.001)
					positive_vertices.append(vertex_c + outward_normal * 0.001)
					positive_normals.append(outward_normal)
					positive_normals.append(outward_normal)
					positive_normals.append(outward_normal)
					positive_uvs.append(source_uvs[index_a])
					positive_uvs.append(source_uvs[index_b])
					positive_uvs.append(source_uvs[index_c])
					positive_triangle_count += 1
				else:
					outward_normal = -face_normal
					negative_vertices.append(vertex_a + outward_normal * 0.001)
					negative_vertices.append(vertex_b + outward_normal * 0.001)
					negative_vertices.append(vertex_c + outward_normal * 0.001)
					negative_normals.append(outward_normal)
					negative_normals.append(outward_normal)
					negative_normals.append(outward_normal)
					negative_uvs.append(source_uvs[index_a])
					negative_uvs.append(source_uvs[index_b])
					negative_uvs.append(source_uvs[index_c])
					negative_triangle_count += 1

			var screen_vertices := PackedVector3Array()
			var screen_normals := PackedVector3Array()
			var screen_uvs := PackedVector2Array()
			var selected_triangle_count := 0
			if positive_triangle_count >= negative_triangle_count:
				screen_vertices = positive_vertices
				screen_normals = positive_normals
				screen_uvs = positive_uvs
				selected_triangle_count = positive_triangle_count
			else:
				screen_vertices = negative_vertices
				screen_normals = negative_normals
				screen_uvs = negative_uvs
				selected_triangle_count = negative_triangle_count
			if selected_triangle_count == 0:
				continue

			# The imported CRT mesh is curved and split into several small surfaces.
			# Triangle filtering can leave pinholes or jagged missing islands on mobile.
			# Add one continuous glass cap slightly in front of the selected glass face.
			var screen_face_max_z := -INF
			for vertex in screen_vertices:
				screen_face_max_z = maxf(screen_face_max_z, vertex.z)
			var cap_z := screen_face_max_z + 0.002
			# Keep a continuous cap over the complete display so mobile rendering
			# cannot leave dark slivers at either edge of the curved glass.
			var cap_min_x := -0.278
			var cap_max_x := 0.028
			var cap_min_y := 0.242
			var cap_max_y := 0.478
			if use_new_model_profile:
				cap_min_x = -0.17
				cap_max_x = 0.455
				cap_min_y = 0.194
				cap_max_y = 0.543
			var cap_vertices := PackedVector3Array([
				Vector3(cap_min_x, cap_min_y, cap_z),
				Vector3(cap_max_x, cap_min_y, cap_z),
				Vector3(cap_min_x, cap_max_y, cap_z),
				Vector3(cap_max_x, cap_min_y, cap_z),
				Vector3(cap_max_x, cap_max_y, cap_z),
				Vector3(cap_min_x, cap_max_y, cap_z)
			])
			var cap_uvs := PackedVector2Array([
				Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 0.0),
				Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)
			])
			for cap_index in range(cap_vertices.size()):
				screen_vertices.append(cap_vertices[cap_index])
				screen_normals.append(Vector3(0.0, 0.0, 1.0))
				screen_uvs.append(cap_uvs[cap_index])

			var overlay_arrays: Array = []
			overlay_arrays.resize(Mesh.ARRAY_MAX)
			overlay_arrays[Mesh.ARRAY_VERTEX] = screen_vertices
			overlay_arrays[Mesh.ARRAY_NORMAL] = screen_normals
			overlay_arrays[Mesh.ARRAY_TEX_UV] = screen_uvs
			var overlay_mesh := ArrayMesh.new()
			overlay_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, overlay_arrays)
			if overlay_mesh.get_surface_count() == 0:
				continue

			var crt_shader := Shader.new()
			crt_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float crt_power : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float scanline = 0.975 + 0.025 * sin(UV.y * 480.0);
	vec3 off_color = vec3(0.003, 0.007, 0.010);
	vec3 live_color = vec3(0.08, 0.28, 0.52) * scanline;
	ALBEDO = mix(off_color, live_color, crt_power);
	EMISSION = vec3(0.05, 0.20, 0.42) * crt_power;
}
"""
			computer_screen_shader_material = ShaderMaterial.new()
			computer_screen_shader_material.shader = crt_shader
			computer_screen_shader_material.set_shader_parameter("crt_power", 0.0)

			var screen_overlay := MeshInstance3D.new()
			screen_overlay.name = "ImportedCRTGlassOverlay"
			screen_overlay.mesh = overlay_mesh
			screen_overlay.material_override = computer_screen_shader_material
			screen_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			imported_set.add_child(screen_overlay)
			return true

	push_warning("Imported computer CRT glass could not be isolated; the uploaded computer remains visible, but its screen surface has no interactive CRT overlay.")
	return false


func _set_crt_shader_power(value: float) -> void:
	if computer_screen_shader_material != null:
		computer_screen_shader_material.set_shader_parameter("crt_power", value)


func _set_computer_screen_power(is_on: bool, animate: bool = true) -> void:
	# Repeated animated requests must not restart an in-progress transition.
	# Non-animated calls always synchronize the material and light exactly.
	if computer_screen_is_on == is_on and animate:
		return
	computer_screen_is_on = is_on
	if computer_screen_tween != null and computer_screen_tween.is_running():
		computer_screen_tween.kill()
	if computer_screen_light_tween != null and computer_screen_light_tween.is_running():
		computer_screen_light_tween.kill()

	if computer_screen_shader_material != null:
		var current_power := clampf(float(computer_screen_shader_material.get_shader_parameter("crt_power")), 0.0, 1.0)
		if not animate:
			computer_screen_shader_material.set_shader_parameter("crt_power", 1.0 if is_on else 0.0)
		else:
			computer_screen_tween = create_tween()
			if is_on and current_power <= 0.02:
				# Play the CRT boot flicker only when waking from a genuinely dark screen.
				computer_screen_shader_material.set_shader_parameter("crt_power", 0.0)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.0, 0.72, 0.08)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.72, 0.18, 0.045)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.18, 0.92, 0.10)
				computer_screen_tween.tween_method(_set_crt_shader_power, 0.92, 1.0, 0.24)
			elif is_on:
				# Resume from the current brightness if a shutdown was interrupted.
				computer_screen_tween.tween_method(_set_crt_shader_power, current_power, 1.0, maxf(0.08, 0.24 * (1.0 - current_power)))
			else:
				# Fade from the actual current value; never flash back to full power on shutdown.
				computer_screen_tween.tween_method(_set_crt_shader_power, current_power, 0.0, maxf(0.05, 0.22 * current_power))
	elif computer_screen_material != null:
		computer_screen_material.emission_enabled = true
		var current_emission := maxf(computer_screen_material.emission_energy_multiplier, 0.0)
		var normalized_emission := clampf(current_emission / 1.15, 0.0, 1.0)
		if not animate:
			computer_screen_material.emission_energy_multiplier = 1.15 if is_on else 0.0
		else:
			computer_screen_tween = create_tween()
			if is_on and current_emission <= 0.02:
				computer_screen_material.emission_energy_multiplier = 0.0
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.72, 0.08)
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.18, 0.045)
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.92, 0.10)
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 1.15, 0.24)
			elif is_on:
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 1.15, maxf(0.08, 0.24 * (1.0 - normalized_emission)))
			else:
				computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", 0.0, maxf(0.05, 0.22 * normalized_emission))

	if computer_screen_light != null:
		var target_light_energy := 0.22 if is_on else 0.0
		if not animate:
			computer_screen_light.light_energy = target_light_energy
		else:
			computer_screen_light_tween = create_tween()
			computer_screen_light_tween.tween_property(computer_screen_light, "light_energy", target_light_energy, 0.42 if is_on else 0.20)


func _setup_imported_computer_set_visual() -> void:
	# The uploaded computer is mandatory. Retire the procedural computer visuals
	# before checking/loading the GLB so a missing or broken import can never
	# silently present the obsolete monitor as though the replacement succeeded.
	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	if desk == null:
		push_error("Required uploaded computer model cannot be attached: BedroomFurniture/Desk is missing.")
		return
	var legacy_monitor := desk.get_node_or_null("ComputerMonitor") as Node3D
	if legacy_monitor != null:
		legacy_monitor.visible = false
	# Retire legacy input-device geometry at every depth. Imported desk assets
	# and older scene revisions may wrap the keyboard/mouse meshes in Node3D
	# containers, so inspecting only direct MeshInstance3D children is unsafe.
	for legacy_input in desk.find_children("*", "Node3D", true, false):
		var visual_name := str(legacy_input.name)
		if visual_name == "Keyboard" or visual_name == "Mouse" or visual_name.begins_with("Key_") or visual_name.begins_with("Mouse"):
			legacy_input.visible = false
	if not ResourceLoader.exists(COMPUTER_SET_MODEL_PATH):
		push_error("Required uploaded computer model is missing: " + COMPUTER_SET_MODEL_PATH)
		return
	var selected_computer_model_path := COMPUTER_SET_MODEL_PATH
	var use_new_model_profile := true
	var computer_scene := load(selected_computer_model_path) as PackedScene
	if computer_scene == null:
		push_error("Uploaded computer model could not be loaded: " + selected_computer_model_path)
		return
	var computer_set := computer_scene.instantiate() as Node3D
	if computer_set == null:
		push_error("Required uploaded computer model has no Node3D root: " + COMPUTER_SET_MODEL_PATH)
		return

	var computer_mesh_nodes: Array[Node] = []
	if computer_set is MeshInstance3D:
		computer_mesh_nodes.append(computer_set)
	computer_mesh_nodes.append_array(computer_set.find_children("*", "MeshInstance3D", true, false))
	var computer_triangle_count := 0
	for mesh_node in computer_mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			if mesh_instance.mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var surface_arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			if surface_arrays.size() <= Mesh.ARRAY_VERTEX:
				continue
			var surface_indices = surface_arrays[Mesh.ARRAY_INDEX]
			if surface_indices is PackedInt32Array and not surface_indices.is_empty():
				computer_triangle_count += int(surface_indices.size() / 3)
			else:
				var surface_vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
				computer_triangle_count += int(surface_vertices.size() / 3)
	if computer_triangle_count <= 0:
		computer_set.free()
		push_error("Uploaded computer model contains no triangle geometry.")
		return
	if _should_use_mobile_asset_budget() and computer_triangle_count > MOBILE_COMPUTER_TRIANGLE_BUDGET:
		# Keep the uploaded model visible on mobile. A hard budget rejection here
		# used to free the only replacement after the legacy monitor had already
		# been hidden, leaving the desk with no computer at all. Treat the budget
		# as a profiling warning; optimize the source asset only after measuring
		# an actual frame-time or memory regression on the target device.
		push_warning("Uploaded computer exceeds the preferred mobile geometry budget (%d / %d triangles); keeping the replacement visible pending device profiling." % [
			computer_triangle_count, MOBILE_COMPUTER_TRIANGLE_BUDGET
		])

	# Keep the vintage computer set visually coherent on mobile: retain authored
	# texture maps, but remove metallic hotspots and gently unify the base tint.
	for mesh_node in computer_mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if source_material == null:
				continue
			var unified_material := source_material.duplicate() as BaseMaterial3D
			if unified_material == null:
				continue
			unified_material.metallic = 0.0
			unified_material.roughness = maxf(unified_material.roughness, 0.78)
			unified_material.albedo_color = unified_material.albedo_color * Color(1.0, 0.985, 0.96, 1.0)
			mesh_instance.set_surface_override_material(surface_index, unified_material)
	print("Uploaded computer model accepted: %d triangles." % computer_triangle_count)

	computer_set.name = "ImportedVintageComputerSet"
	computer_set.set_meta("source_model_path", selected_computer_model_path)
	computer_set.set_meta("uses_new_computer_profile", true)
	computer_set.position = Vector3(COMPUTER_SET_ALIGNMENT_X, COMPUTER_SET_TABLETOP_Y, COMPUTER_SET_DEPTH_ALIGNMENT_Z)
	computer_set.scale = COMPUTER_SET_SCALE

	# Desk collision and ComputerInteraction stay active; only the old visuals were retired above.

	# ComputerInteraction is fitted to the extracted CRT glass below, after
	# the overlay mesh has been generated. Never use the whole GLB bounds here:
	# that would include the keyboard/mouse and swallow the tabletop target.

	# Keep the soft blue screen spill off until the player opens the computer.
	desk.add_child(computer_set)
	if computer_screen_light == null:
		computer_screen_light = OmniLight3D.new()
		computer_screen_light.name = "ComputerScreenLight"
		desk.add_child(computer_screen_light)
	# Repositioned from measured CRT bounds in _fit_computer_interaction_to_crt_glass().
	computer_screen_light.position = Vector3(0.02, 1.43, 0.30)
	computer_screen_light.light_color = Color(0.34, 0.66, 0.76, 1.0)
	computer_screen_light.light_energy = 0.0
	computer_screen_light.omni_range = 0.82
	computer_screen_light.shadow_enabled = false
	if not _setup_imported_computer_screen_surface(computer_set, use_new_model_profile):
		# Keep the imported computer as the single visible assembly. Restoring the
		# old scene-authored monitor here stacked two CRTs in the same position and
		# made the uploaded model appear not to have replaced the old one.
		push_warning("Imported computer screen surface was not isolated; keeping the uploaded computer visible without restoring the legacy CRT.")
	if not _fit_computer_interaction_to_crt_glass(computer_set, desk):
		push_error("Computer interaction target could not be fitted to the imported CRT glass.")
		var failed_target := desk.get_node_or_null("ComputerInteraction") as Area3D
		if failed_target != null:
			failed_target.monitoring = false


func _fit_computer_interaction_to_crt_glass(computer_set: Node3D, desk: Node3D) -> bool:
	var interaction := desk.get_node_or_null("ComputerInteraction") as Area3D
	if interaction == null:
		return false
	var overlays := computer_set.find_children("ImportedCRTGlassOverlay", "MeshInstance3D", true, false)
	if overlays.is_empty():
		return false
	var overlay := overlays[0] as MeshInstance3D
	if overlay == null or overlay.mesh == null:
		return false
	var glass_bounds := _compute_visible_mesh_bounds_in_space([overlay], desk)
	if glass_bounds.size.x <= 0.05 or glass_bounds.size.y <= 0.05:
		return false
	# The overlay is the measured glass surface itself. Centre the screen light
	# on that face so blue spill covers the display instead of one corner.
	if computer_screen_light != null:
		computer_screen_light.position = glass_bounds.get_center() + Vector3(0.0, 0.0, 0.24)
	# Add a modest border and enough depth for mobile interaction.
	return _apply_interaction_area_bounds(
		interaction,
		glass_bounds.position + glass_bounds.size * 0.5,
		glass_bounds.size,
		Vector3(0.12, 0.045, 0.18),
		3.4
	)


func _find_imported_array_mesh(root: Node3D) -> MeshInstance3D:
	if root is MeshInstance3D and (root as MeshInstance3D).mesh is ArrayMesh:
		return root as MeshInstance3D
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh is ArrayMesh:
			return mesh_instance
	return null


func _compact_imported_vertex_array(source_array: Variant, used_vertices: PackedInt32Array, source_vertex_count: int) -> Variant:
	# Compact per-vertex attributes as well as POSITION. Without this, each
	# split mesh would retain a duplicate of the whole source vertex/UV buffers.
	if source_vertex_count <= 0:
		return source_array
	match typeof(source_array):
		TYPE_PACKED_VECTOR2_ARRAY:
			var source_vector2: PackedVector2Array = source_array
			if source_vector2.size() != source_vertex_count:
				return source_array
			var compact_vector2 := PackedVector2Array()
			compact_vector2.resize(used_vertices.size())
			for i in range(used_vertices.size()):
				compact_vector2[i] = source_vector2[used_vertices[i]]
			return compact_vector2
		TYPE_PACKED_VECTOR3_ARRAY:
			var source_vector3: PackedVector3Array = source_array
			if source_vector3.size() != source_vertex_count:
				return source_array
			var compact_vector3 := PackedVector3Array()
			compact_vector3.resize(used_vertices.size())
			for i in range(used_vertices.size()):
				compact_vector3[i] = source_vector3[used_vertices[i]]
			return compact_vector3
		TYPE_PACKED_FLOAT32_ARRAY:
			var source_floats: PackedFloat32Array = source_array
			if source_floats.size() % source_vertex_count != 0:
				return source_array
			var float_stride := int(source_floats.size() / source_vertex_count)
			if float_stride <= 0:
				return source_array
			var compact_floats := PackedFloat32Array()
			compact_floats.resize(used_vertices.size() * float_stride)
			for i in range(used_vertices.size()):
				var source_offset := used_vertices[i] * float_stride
				var target_offset := i * float_stride
				for component in range(float_stride):
					compact_floats[target_offset + component] = source_floats[source_offset + component]
			return compact_floats
		TYPE_PACKED_INT32_ARRAY:
			var source_ints: PackedInt32Array = source_array
			if source_ints.size() % source_vertex_count != 0:
				return source_array
			var int_stride := int(source_ints.size() / source_vertex_count)
			if int_stride <= 0:
				return source_array
			var compact_ints := PackedInt32Array()
			compact_ints.resize(used_vertices.size() * int_stride)
			for i in range(used_vertices.size()):
				var source_offset := used_vertices[i] * int_stride
				var target_offset := i * int_stride
				for component in range(int_stride):
					compact_ints[target_offset + component] = source_ints[source_offset + component]
			return compact_ints
		TYPE_PACKED_COLOR_ARRAY:
			var source_colors: PackedColorArray = source_array
			if source_colors.size() != source_vertex_count:
				return source_array
			var compact_colors := PackedColorArray()
			compact_colors.resize(used_vertices.size())
			for i in range(used_vertices.size()):
				compact_colors[i] = source_colors[used_vertices[i]]
			return compact_colors
	return source_array

func _build_imported_mesh_partition(source_mesh: ArrayMesh, model_kind: String, partition: String) -> ArrayMesh:
	var output_mesh := ArrayMesh.new()
	var wardrobe_bounds := source_mesh.get_aabb()
	for surface_index in range(source_mesh.get_surface_count()):
		if source_mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var source_arrays: Array = source_mesh.surface_get_arrays(surface_index)
		if source_arrays.size() <= Mesh.ARRAY_INDEX or typeof(source_arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY:
			continue
		var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
		if source_vertices.is_empty():
			continue
		var source_indices := PackedInt32Array()
		if typeof(source_arrays[Mesh.ARRAY_INDEX]) == TYPE_PACKED_INT32_ARRAY:
			source_indices = source_arrays[Mesh.ARRAY_INDEX]
		var index_count := source_indices.size() if not source_indices.is_empty() else source_vertices.size()
		if index_count < 3 or index_count % 3 != 0:
			continue

		var kept_indices := PackedInt32Array()
		for triangle_start in range(0, index_count, 3):
			var index_a: int = source_indices[triangle_start] if not source_indices.is_empty() else triangle_start
			var index_b: int = source_indices[triangle_start + 1] if not source_indices.is_empty() else triangle_start + 1
			var index_c: int = source_indices[triangle_start + 2] if not source_indices.is_empty() else triangle_start + 2
			if index_a < 0 or index_b < 0 or index_c < 0 or index_a >= source_vertices.size() or index_b >= source_vertices.size() or index_c >= source_vertices.size():
				continue
			var vertex_a := source_vertices[index_a]
			var vertex_b := source_vertices[index_b]
			var vertex_c := source_vertices[index_c]
			var triangle_center := (vertex_a + vertex_b + vertex_c) / 3.0
			var selected := false
			if model_kind == "door":
				var is_leaf := absf(triangle_center.x) < 0.195 and triangle_center.y > 0.06 and triangle_center.y < 1.03
				selected = is_leaf if partition == "door_leaf" else not is_leaf
			elif model_kind == "wardrobe":
				var normalized_x := (triangle_center.x - wardrobe_bounds.position.x) / maxf(wardrobe_bounds.size.x, 0.0001)
				var normalized_y := (triangle_center.y - wardrobe_bounds.position.y) / maxf(wardrobe_bounds.size.y, 0.0001)
				var normalized_z := (triangle_center.z - wardrobe_bounds.position.z) / maxf(wardrobe_bounds.size.z, 0.0001)
				# The uploaded wardrobe is a single merged mesh. Extract the entire
				# front leaf volume, including the rear faces and bevels. The old 0.55
				# threshold omitted those back faces; they remained on the fixed body
				# and visually prevented the doors from opening.
				var in_leaf_height := normalized_y > 0.10 and normalized_y < 0.94
				var in_front_band := normalized_z > 0.50
				var is_left_leaf := in_leaf_height and in_front_band and normalized_x < 0.48
				var is_right_leaf := in_leaf_height and in_front_band and normalized_x > 0.52
				if partition == "wardrobe_left_door":
					selected = is_left_leaf
				elif partition == "wardrobe_right_door":
					selected = is_right_leaf
				else:
					selected = not (is_left_leaf or is_right_leaf)
			if selected:
				kept_indices.append(index_a)
				kept_indices.append(index_b)
				kept_indices.append(index_c)
		if kept_indices.is_empty():
			continue

		# Re-index only vertices referenced by this partition. This avoids four
		# copies of the clock's full 76k-vertex source buffer.
		var source_to_compact: Dictionary = {}
		var used_vertices := PackedInt32Array()
		var compact_indices := PackedInt32Array()
		for source_index in kept_indices:
			var compact_index: int
			if source_to_compact.has(source_index):
				compact_index = int(source_to_compact[source_index])
			else:
				compact_index = used_vertices.size()
				source_to_compact[source_index] = compact_index
				used_vertices.append(source_index)
			compact_indices.append(compact_index)

		var transformed_arrays: Array = source_arrays.duplicate()
		for array_index in range(transformed_arrays.size()):
			if array_index == Mesh.ARRAY_INDEX:
				continue
			transformed_arrays[array_index] = _compact_imported_vertex_array(source_arrays[array_index], used_vertices, source_vertices.size())
		transformed_arrays[Mesh.ARRAY_INDEX] = compact_indices

		var transformed_vertices := PackedVector3Array()
		transformed_vertices.resize(used_vertices.size())
		for compact_vertex_index in range(used_vertices.size()):
			var source_vertex := source_vertices[used_vertices[compact_vertex_index]]
			var transformed_vertex: Vector3
			if model_kind == "door":
				transformed_vertex = Vector3(
					source_vertex.x * REAR_DOOR_MODEL_SCALE.x + REAR_DOOR_FRAME_CENTER_X,
					source_vertex.y * REAR_DOOR_MODEL_SCALE.y + REAR_DOOR_FRAME_CENTER_Y,
					source_vertex.z * REAR_DOOR_MODEL_SCALE.z
				)
			else:
				transformed_vertex = source_vertex
			transformed_vertices[compact_vertex_index] = transformed_vertex
		transformed_arrays[Mesh.ARRAY_VERTEX] = transformed_vertices

		if transformed_arrays.size() > Mesh.ARRAY_NORMAL and typeof(transformed_arrays[Mesh.ARRAY_NORMAL]) == TYPE_PACKED_VECTOR3_ARRAY:
			var source_normals: PackedVector3Array = transformed_arrays[Mesh.ARRAY_NORMAL]
			if source_normals.size() == used_vertices.size():
				var transformed_normals := PackedVector3Array()
				transformed_normals.resize(source_normals.size())
				for normal_index in range(source_normals.size()):
					var source_normal := source_normals[normal_index]
					var transformed_normal: Vector3
					if model_kind == "door":
						transformed_normal = Vector3(
							source_normal.x / REAR_DOOR_MODEL_SCALE.x,
							source_normal.y / REAR_DOOR_MODEL_SCALE.y,
							source_normal.z / REAR_DOOR_MODEL_SCALE.z
						).normalized()
					else:
						transformed_normal = source_normal
					transformed_normals[normal_index] = transformed_normal
				transformed_arrays[Mesh.ARRAY_NORMAL] = transformed_normals

		if transformed_arrays.size() > Mesh.ARRAY_TANGENT and typeof(transformed_arrays[Mesh.ARRAY_TANGENT]) == TYPE_PACKED_FLOAT32_ARRAY:
			var source_tangents: PackedFloat32Array = transformed_arrays[Mesh.ARRAY_TANGENT]
			if source_tangents.size() == used_vertices.size() * 4:
				var transformed_tangents := PackedFloat32Array()
				transformed_tangents.resize(source_tangents.size())
				for tangent_index in range(used_vertices.size()):
					var tangent_offset := tangent_index * 4
					var source_tangent := Vector3(source_tangents[tangent_offset], source_tangents[tangent_offset + 1], source_tangents[tangent_offset + 2])
					var transformed_tangent: Vector3
					if model_kind == "door":
						transformed_tangent = Vector3(
							source_tangent.x * REAR_DOOR_MODEL_SCALE.x,
							source_tangent.y * REAR_DOOR_MODEL_SCALE.y,
							source_tangent.z * REAR_DOOR_MODEL_SCALE.z
						).normalized()
					else:
						transformed_tangent = source_tangent
					transformed_tangents[tangent_offset] = transformed_tangent.x
					transformed_tangents[tangent_offset + 1] = transformed_tangent.y
					transformed_tangents[tangent_offset + 2] = transformed_tangent.z
					transformed_tangents[tangent_offset + 3] = source_tangents[tangent_offset + 3]
				transformed_arrays[Mesh.ARRAY_TANGENT] = transformed_tangents

		var normals_are_valid := false
		if transformed_arrays.size() > Mesh.ARRAY_NORMAL and typeof(transformed_arrays[Mesh.ARRAY_NORMAL]) == TYPE_PACKED_VECTOR3_ARRAY:
			var final_normals: PackedVector3Array = transformed_arrays[Mesh.ARRAY_NORMAL]
			normals_are_valid = final_normals.size() == transformed_vertices.size()
		if not normals_are_valid:
			transformed_arrays[Mesh.ARRAY_NORMAL] = _generate_partition_smooth_normals(transformed_vertices, compact_indices)

		var output_surface_index := output_mesh.get_surface_count()
		output_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, transformed_arrays)
		var surface_material := source_mesh.surface_get_material(surface_index)
		if output_mesh.get_surface_count() > output_surface_index and surface_material != null:
			output_mesh.surface_set_material(output_surface_index, surface_material)
	if output_mesh.get_surface_count() > 0:
		output_mesh.regen_normal_maps()
	return output_mesh

func _brighten_imported_door_materials(mesh: ArrayMesh) -> void:
	if mesh == null:
		return
	for surface_index in range(mesh.get_surface_count()):
		var source_material := mesh.surface_get_material(surface_index) as BaseMaterial3D
		if source_material == null:
			continue
		var readable_material := source_material.duplicate() as BaseMaterial3D
		if readable_material == null:
			continue
		# The uploaded door's baked wood reads almost black in the mobile room.
		# Lift the texture and warm the material without turning the door emissive.
		var source_color := readable_material.albedo_color
		readable_material.albedo_color = Color(
			minf(1.0, maxf(source_color.r * 1.45, 0.48)),
			minf(1.0, maxf(source_color.g * 1.32, 0.30)),
			minf(1.0, maxf(source_color.b * 1.18, 0.19)),
			source_color.a
		)
		var source_texture := readable_material.albedo_texture as Texture2D
		if source_texture != null:
			var source_image := source_texture.get_image()
			if source_image != null and not source_image.is_empty():
				if source_image.is_compressed():
					source_image.decompress()
				source_image.adjust_bcs(1.55, 0.92, 1.0)
				readable_material.albedo_texture = ImageTexture.create_from_image(source_image)
		readable_material.metallic = 0.0
		readable_material.roughness = maxf(readable_material.roughness, 0.78)
		readable_material.metallic_specular = 0.12
		mesh.surface_set_material(surface_index, readable_material)


func _setup_imported_rear_door_visual() -> void:
	var door_root := get_node_or_null("BedroomFurniture/RearDoor") as Node3D
	# Hide obsolete visuals before loading; preserve collision and interaction.
	if door_root != null:
		for legacy_path in ["Frame", "Hinge/Panel", "Hinge/Handle"]:
			var legacy_visual := door_root.get_node_or_null(legacy_path) as MeshInstance3D
			if legacy_visual != null:
				legacy_visual.visible = false
	var hinge := get_node_or_null("BedroomFurniture/RearDoor/Hinge") as Node3D
	if door_root == null or hinge == null:
		push_error("Rear door hierarchy is missing; obsolete door visuals remain disabled.")
		return
	if not ResourceLoader.exists(REAR_DOOR_MODEL_PATH):
		push_error("Required rear door model is missing: " + REAR_DOOR_MODEL_PATH)
		return
	var packed_scene := load(REAR_DOOR_MODEL_PATH) as PackedScene
	if packed_scene == null:
		push_error("Rear door GLB could not be loaded; obsolete door visuals remain disabled.")
		return
	var imported_root := packed_scene.instantiate() as Node3D
	if imported_root == null:
		push_error("Rear door GLB has no Node3D root; obsolete door visuals remain disabled.")
		return
	var source_instance := _find_imported_array_mesh(imported_root)
	if source_instance == null:
		imported_root.free()
		push_error("Rear door GLB has no ArrayMesh; obsolete door visuals remain disabled.")
		return

	var source_mesh := (source_instance.mesh as ArrayMesh).duplicate() as ArrayMesh
	for surface_index in range(source_mesh.get_surface_count()):
		if source_mesh.surface_get_material(surface_index) == null:
			var active_material := source_instance.get_active_material(surface_index)
			if active_material != null:
				source_mesh.surface_set_material(surface_index, active_material)
	_brighten_imported_door_materials(source_mesh)
	var frame_mesh := _build_imported_mesh_partition(source_mesh, "door", "door_frame")
	var leaf_mesh := _build_imported_mesh_partition(source_mesh, "door", "door_leaf")
	imported_root.free()
	if frame_mesh.get_surface_count() == 0 or leaf_mesh.get_surface_count() == 0:
		push_error("Rear door mesh separation failed; obsolete door visuals remain disabled.")
		return

	# Derive the frame transform from the actual structural gap. This avoids
	# accumulated parent-scale and hand-tuned offset errors when the room changes.
	var left_wall_collision := get_node_or_null("Room/BackWallLeft/Collision") as CollisionShape3D
	var right_wall_collision := get_node_or_null("Room/BackWallRight/Collision") as CollisionShape3D
	var header_collision := get_node_or_null("Room/DoorHeader/Collision") as CollisionShape3D
	if left_wall_collision == null or right_wall_collision == null or header_collision == null:
		push_error("Door aperture wall segments are missing; obsolete door visuals remain disabled.")
		return
	var left_shape := left_wall_collision.shape as BoxShape3D
	var right_shape := right_wall_collision.shape as BoxShape3D
	var header_shape := header_collision.shape as BoxShape3D
	if left_shape == null or right_shape == null or header_shape == null:
		push_error("Door aperture collision shapes are invalid; obsolete door visuals remain disabled.")
		return
	# Collision dimensions are local to Room, which is intentionally scaled
	# differently from BedroomFurniture. Convert each half-extent to world units
	# before deriving the aperture; omitting this was the source of the door/frame
	# mismatch (the back wall is scaled 0.68 on X).
	var left_wall_world_scale := left_wall_collision.global_transform.basis.get_scale()
	var right_wall_world_scale := right_wall_collision.global_transform.basis.get_scale()
	var header_world_scale := header_collision.global_transform.basis.get_scale()
	var opening_left := left_wall_collision.global_position.x + left_shape.size.x * absf(left_wall_world_scale.x) * 0.5
	var opening_right := right_wall_collision.global_position.x - right_shape.size.x * absf(right_wall_world_scale.x) * 0.5
	var opening_top := header_collision.global_position.y - header_shape.size.y * absf(header_world_scale.y) * 0.5
	var opening_center_z := (left_wall_collision.global_position.z + right_wall_collision.global_position.z) * 0.5
	var target_size_world := Vector3(opening_right - opening_left, opening_top, 0.16)
	var target_center_world := Vector3((opening_left + opening_right) * 0.5, opening_top * 0.5, opening_center_z)
	var frame_bounds := frame_mesh.get_aabb()
	if frame_bounds.size.x <= 0.001 or frame_bounds.size.y <= 0.001 or frame_bounds.size.z <= 0.001:
		push_error("Imported rear door frame bounds are invalid; obsolete door visuals remain disabled.")
		return
	var parent := door_root.get_parent() as Node3D
	if parent == null:
		push_error("Rear door parent transform is missing; obsolete door visuals remain disabled.")
		return
	var parent_scale := parent.global_transform.basis.get_scale()
	var local_target_size := Vector3(
		target_size_world.x / maxf(absf(parent_scale.x), 0.0001),
		target_size_world.y / maxf(absf(parent_scale.y), 0.0001),
		target_size_world.z / maxf(absf(parent_scale.z), 0.0001)
	)
	var fitted_scale := local_target_size / frame_bounds.size
	var frame_center := frame_bounds.position + frame_bounds.size * 0.5
	var leaf_bounds := leaf_mesh.get_aabb()
	var leaf_center := leaf_bounds.position + leaf_bounds.size * 0.5
	door_root.rotation = Vector3.ZERO
	door_root.scale = fitted_scale
	door_root.position = parent.to_local(target_center_world) - frame_center * fitted_scale
	door_frame_local_center = frame_center

	var frame_visual := MeshInstance3D.new()
	frame_visual.name = "ImportedRearDoorFrame"
	frame_visual.mesh = frame_mesh
	door_root.add_child(frame_visual)
	var leaf_visual := MeshInstance3D.new()
	leaf_visual.name = "ImportedRearDoorLeaf"
	leaf_visual.mesh = leaf_mesh
	leaf_visual.position = Vector3.ZERO
	# The source leaf is offset from the casing centre. Keep the casing aligned
	# to the wall opening, but counter-offset the locked leaf under its hinge so
	# its visible centre and collision body sit exactly in the doorway.
	hinge.position = frame_center - leaf_center
	hinge.rotation = Vector3.ZERO
	hinge.add_child(leaf_visual)

	# The rear door is permanently locked. Its collider follows the imported
	# leaf geometry, but the hinge is never allowed to swing open.
	var door_body := door_root.get_node_or_null("Hinge/DoorBody") as StaticBody3D
	var door_collision := door_root.get_node_or_null("Hinge/DoorBody/CollisionShape3D") as CollisionShape3D
	if door_body != null and door_collision != null and leaf_bounds.size.length_squared() > 0.000001:
		var fitted_collision := BoxShape3D.new()
		fitted_collision.size = leaf_bounds.size
		door_collision.shape = fitted_collision
		door_collision.position = Vector3.ZERO
		door_body.position = leaf_center
	var door_area := door_root.get_node_or_null("DoorInteraction") as Area3D
	if door_area != null:
		door_area.position = frame_center
	print("Rear door aperture fit: centre=%s size=%s; frame_centre=%s leaf_centre=%s" % [target_center_world, target_size_world, frame_center, leaf_center])

	for node_path in ["Frame", "Hinge/Panel", "Hinge/Handle"]:
		var legacy_visual := door_root.get_node_or_null(node_path) as MeshInstance3D
		if legacy_visual != null:
			legacy_visual.visible = false
	_keep_door_locked()


func _generate_partition_smooth_normals(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for triangle_start in range(0, indices.size(), 3):
		var index_a := indices[triangle_start]
		var index_b := indices[triangle_start + 1]
		var index_c := indices[triangle_start + 2]
		var face_normal := (vertices[index_b] - vertices[index_a]).cross(vertices[index_c] - vertices[index_a])
		if face_normal.length_squared() <= 1.0e-20:
			continue
		normals[index_a] = normals[index_a] + face_normal
		normals[index_b] = normals[index_b] + face_normal
		normals[index_c] = normals[index_c] + face_normal
	for vertex_index in range(normals.size()):
		if normals[vertex_index].length_squared() > 1.0e-20:
			normals[vertex_index] = normals[vertex_index].normalized()
		else:
			normals[vertex_index] = Vector3.UP
	return normals


func _tune_imported_clock_mesh_materials(mesh: ArrayMesh) -> void:
	if mesh == null:
		return
	for surface_index in range(mesh.get_surface_count()):
		var source_material := mesh.surface_get_material(surface_index) as BaseMaterial3D
		var readable_material := source_material.duplicate() as BaseMaterial3D if source_material != null else StandardMaterial3D.new()
		if readable_material == null:
			continue
		# The source clock textures are very dark on mobile Forward Mobile. Lift
		# both the material tint and its small albedo image; do not fake brightness
		# with emission, bloom, or an attached light.
		var source_color := readable_material.albedo_color
		readable_material.albedo_color = Color(
			minf(1.0, maxf(source_color.r * 2.05, 0.94)),
			minf(1.0, maxf(source_color.g * 1.92, 0.88)),
			minf(1.0, maxf(source_color.b * 1.72, 0.78)),
			source_color.a
		)
		var source_texture := readable_material.albedo_texture as Texture2D
		if source_texture != null:
			var source_image := source_texture.get_image()
			if source_image != null and not source_image.is_empty():
				if source_image.is_compressed():
					source_image.decompress()
				# Lift the source texture itself, not just its material tint. The previous
				# mild correction left dark baked pixels almost black on Adreno/Forward Mobile.
				source_image.adjust_bcs(2.05, 0.90, 1.06)
				for pixel_y in range(source_image.get_height()):
					for pixel_x in range(source_image.get_width()):
						var texel := source_image.get_pixel(pixel_x, pixel_y)
						texel.r = clampf(texel.r * 1.75 + 0.035, 0.0, 1.0)
						texel.g = clampf(texel.g * 1.75 + 0.030, 0.0, 1.0)
						texel.b = clampf(texel.b * 1.65 + 0.025, 0.0, 1.0)
						source_image.set_pixel(pixel_x, pixel_y, texel)
				readable_material.albedo_texture = ImageTexture.create_from_image(source_image)
		readable_material.metallic = 0.0
		readable_material.roughness = maxf(readable_material.roughness, 0.86)
		readable_material.metallic_specular = 0.08
		readable_material.emission_enabled = false
		readable_material.emission = Color.BLACK
		readable_material.emission_texture = null
		readable_material.emission_energy_multiplier = 0.0
		mesh.surface_set_material(surface_index, readable_material)


func _setup_imported_wall_clock_visual(wall_clock: MeshInstance3D, hands_root: Node3D) -> bool:
	if not ResourceLoader.exists(WALL_CLOCK_MODEL_PATH):
		push_error("Optimized wall clock model is missing: " + WALL_CLOCK_MODEL_PATH)
		return false
	var packed_scene := load(WALL_CLOCK_MODEL_PATH) as PackedScene
	if packed_scene == null:
		push_error("Optimized wall clock GLB could not be loaded.")
		return false
	var imported_root := packed_scene.instantiate() as Node3D
	if imported_root == null:
		push_error("Optimized wall clock GLB has no Node3D root.")
		return false
	var source_instance := _find_imported_array_mesh(imported_root)
	if source_instance == null:
		imported_root.free()
		push_error("Optimized wall clock GLB has no triangle ArrayMesh.")
		return false

	# This optimized export contains the textured case and dial as one mesh.
	# Its hands remain the scene's independent animated pivots; the old
	# coordinate-based splitter was designed for the superseded high-poly model.
	var source_mesh := (source_instance.mesh as ArrayMesh).duplicate() as ArrayMesh
	for surface_index in range(source_mesh.get_surface_count()):
		if source_mesh.surface_get_material(surface_index) == null:
			var active_material := source_instance.get_active_material(surface_index)
			if active_material != null:
				source_mesh.surface_set_material(surface_index, active_material)
	if source_mesh.get_surface_count() == 0:
		imported_root.free()
		push_error("Optimized wall clock has no renderable surfaces.")
		return false
	if clock_hour_hand == null or clock_minute_hand == null or clock_second_hand == null:
		imported_root.free()
		push_error("Clock hand pivots are missing; keeping the original clock.")
		return false

	var source_bounds := source_mesh.get_aabb()
	if source_bounds.size.x <= 0.001 or source_bounds.size.y <= 0.001 or source_bounds.size.z <= 0.001:
		imported_root.free()
		push_error("Optimized wall clock bounds are invalid.")
		return false
	var target_size := Vector3(0.84, 0.84, 0.08)
	if wall_clock.mesh != null:
		var legacy_body_bounds := wall_clock.mesh.get_aabb()
		if legacy_body_bounds.size.x > 0.001 and legacy_body_bounds.size.y > 0.001 and legacy_body_bounds.size.z > 0.001:
			target_size = Vector3(legacy_body_bounds.size.x, legacy_body_bounds.size.z, legacy_body_bounds.size.y)
	var fitted_scale := target_size / source_bounds.size
	var source_center := source_bounds.position + source_bounds.size * 0.5
	_tune_imported_clock_mesh_materials(source_mesh)

	var imported_body := MeshInstance3D.new()
	imported_body.name = "ImportedClockBody"
	imported_body.mesh = source_mesh
	# Counter-rotate the upright GLB to match the existing wall-clock mount.
	var body_rotation := Basis(Vector3.RIGHT, deg_to_rad(-90.0))
	imported_body.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	imported_body.scale = fitted_scale
	imported_body.position = -(body_rotation * (source_center * fitted_scale))
	wall_clock.mesh = null
	wall_clock.material_override = null
	wall_clock.add_child(imported_body)

	var legacy_face := wall_clock.get_node_or_null("ClockFace") as MeshInstance3D
	if legacy_face != null:
		legacy_face.visible = false
	for hand_path in ["ClockHands/HourHandPivot/HourHand", "ClockHands/MinuteHandPivot/MinuteHand", "ClockHands/SecondHandPivot/SecondHand"]:
		var hand_visual := wall_clock.get_node_or_null(hand_path) as MeshInstance3D
		if hand_visual != null:
			hand_visual.visible = true

	# Preserve the established 11:10 pose and animate the original hand pivots.
	hands_root.position = Vector3(0.0, 0.067, 0.0)
	clock_hour_base_degrees = 25.0
	clock_minute_base_degrees = -60.0
	clock_second_base_degrees = 0.0
	clock_hour_hand.rotation_degrees = Vector3(0.0, clock_hour_base_degrees, 0.0)
	clock_minute_hand.rotation_degrees = Vector3(0.0, clock_minute_base_degrees, 0.0)
	clock_second_hand.rotation_degrees = Vector3(0.0, clock_second_base_degrees, 0.0)

	var triangle_count := int(source_mesh.get_faces().size() / 3)
	imported_root.free()
	print("Optimized textured wall clock loaded: %d body triangles; original animated hand pivots retained." % triangle_count)
	return true


func _setup_wall_clock_visual() -> void:
	var wall_clock := get_node_or_null("BedroomFurniture/WallClock") as MeshInstance3D
	if wall_clock == null:
		push_error("Wall clock scene node is missing; optimized clock cannot be mounted.")
		return
	var hands_root := get_node_or_null("BedroomFurniture/WallClock/ClockHands") as Node3D
	if hands_root == null or clock_hour_hand == null or clock_minute_hand == null or clock_second_hand == null:
		push_error("Wall clock animation pivots are missing; keeping the original clock.")
		return
	# Keep the original visual intact until the optimized body is fully validated.
	if not _setup_imported_wall_clock_visual(wall_clock, hands_root):
		push_error("Optimized wall clock integration failed; retained the original clock instead of leaving a black/empty placeholder.")
		return


func _setup_imported_bedside_lamp_visual() -> void:
	# The uploaded bedside lamp is the active visual source; never silently
	# display the obsolete procedural lamp if this required asset is unavailable.
	# Disable the old lamp pieces immediately. If the imported model is
	# missing or malformed, never leave the outdated visual on screen.
	var furniture := get_node_or_null("BedroomFurniture") as Node3D
	if furniture != null:
		for visual_name in ["LampBase", "LampStem", "LampShade"]:
			var old_visual := furniture.get_node_or_null(visual_name) as MeshInstance3D
			if old_visual != null:
				old_visual.visible = false
	if not ResourceLoader.exists(BEDSIDE_LAMP_MODEL_PATH):
		push_error("Required bedside lamp model is missing: " + BEDSIDE_LAMP_MODEL_PATH)
		return
	if furniture == null:
		push_error("Bedside lamp model exists, but BedroomFurniture is missing.")
		return
	var lamp_scene := load(BEDSIDE_LAMP_MODEL_PATH) as PackedScene
	if lamp_scene == null:
		push_error("Required bedside lamp model could not be loaded: " + BEDSIDE_LAMP_MODEL_PATH)
		return
	var lamp_model := lamp_scene.instantiate() as Node3D
	if lamp_model == null:
		push_error("Required bedside lamp model has no Node3D root: " + BEDSIDE_LAMP_MODEL_PATH)
		return
	lamp_model.name = "ImportedBedsideLampModel"
	lamp_model.position = Vector3(-1.6625, 0.578, -0.3125)
	lamp_model.scale = BEDSIDE_LAMP_MODEL_SCALE

	# Preserve the imported PBR texture and leather/metal response.
	# The previous implementation made the entire single-material lamp emissive,
	# which turned the shade and base into one blown-out white shape in mobile WebGL.
	var mesh_nodes := lamp_model.find_children("*", "MeshInstance3D", true, false)
	var material_count := 0
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if source_material == null:
				continue
			var lamp_material := source_material.duplicate() as BaseMaterial3D
			if lamp_material == null:
				continue
			lamp_material.emission_enabled = false
			lamp_material.emission_energy_multiplier = 0.0
			mesh_instance.set_surface_override_material(surface_index, lamp_material)
			material_count += 1
	if material_count == 0:
		push_error("Bedside lamp has no compatible PBR material; refusing legacy lamp fallback.")
		return

	# A small separate bulb is the only emissive part. This keeps the shade's
	# texture visible and gives the switch a clear, localized visual response.
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.038
	bulb_mesh.height = 0.076
	bulb_mesh.radial_segments = 16
	bulb_mesh.rings = 8
	var bulb_material := StandardMaterial3D.new()
	bulb_material.albedo_color = Color(1.0, 0.62, 0.34, 1.0)
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1.0, 0.48, 0.18, 1.0)
	bulb_material.emission_energy_multiplier = LAMP_GLOW_ON_ENERGY
	bulb_material.roughness = 0.42
	imported_lamp_material = bulb_material
	var bulb_glow := MeshInstance3D.new()
	bulb_glow.name = "BedsideLampBulbGlow"
	bulb_glow.mesh = bulb_mesh
	bulb_glow.material_override = bulb_material
	bulb_glow.position = Vector3(-1.33, 1.01, -0.25)
	add_child(bulb_glow)

	# Replace only the old visible lamp pieces. The original light and interaction area stay active.
	for visual_name in ["LampBase", "LampStem", "LampShade"]:
		var old_visual := furniture.get_node_or_null(visual_name) as MeshInstance3D
		if old_visual != null:
			old_visual.visible = false
	furniture.add_child(lamp_model)
	var lamp_light := get_node_or_null("BedsideLampLight") as OmniLight3D
	if lamp_light != null:
		lamp_light.position = Vector3(-1.33, 1.01, -0.25)


func _compute_visible_mesh_bounds_in_space(visual_roots: Array[Node3D], target_space: Node3D) -> AABB:
	if target_space == null:
		return AABB()
	target_space.force_update_transform()
	var found_mesh := false
	var bounds := AABB()
	for visual_root in visual_roots:
		if visual_root == null or not is_instance_valid(visual_root):
			continue
		var mesh_nodes: Array[Node] = []
		if visual_root is MeshInstance3D:
			mesh_nodes.append(visual_root)
		mesh_nodes.append_array(visual_root.find_children("*", "MeshInstance3D", true, false))
		for candidate in mesh_nodes:
			var mesh_instance := candidate as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null or not mesh_instance.is_visible_in_tree():
				continue
			mesh_instance.force_update_transform()
			var local_bounds := mesh_instance.get_aabb()
			if local_bounds.size.length_squared() <= 0.000001:
				continue
			for corner_index in range(8):
				var point := target_space.to_local(mesh_instance.to_global(local_bounds.get_endpoint(corner_index)))
				if not found_mesh:
					bounds = AABB(point, Vector3.ZERO)
					found_mesh = true
				else:
					bounds = bounds.expand(point)
	return bounds if found_mesh else AABB()


func _apply_interaction_area_bounds(
	area: Area3D,
	raw_center: Vector3,
	raw_size: Vector3,
	padding: Vector3,
	max_distance: float
) -> bool:
	if area == null:
		return false
	var collision := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D):
		push_warning("Interaction area %s does not have a BoxShape3D." % area.name)
		return false
	var fitted_shape := (collision.shape as BoxShape3D).duplicate() as BoxShape3D
	fitted_shape.size = Vector3(
		maxf(0.12, raw_size.x + padding.x * 2.0),
		maxf(0.12, raw_size.y + padding.y * 2.0),
		maxf(0.12, raw_size.z + padding.z * 2.0)
	)
	collision.shape = fitted_shape
	area.position = raw_center
	area.rotation = Vector3.ZERO
	area.scale = Vector3.ONE
	collision.position = Vector3.ZERO
	collision.rotation = Vector3.ZERO
	collision.scale = Vector3.ONE
	area.set_meta("interaction_visual_bounds_center", raw_center)
	area.set_meta("interaction_visual_bounds_size", raw_size)
	area.set_meta("interaction_padding", padding)
	area.set_meta("max_interaction_distance", max_distance)
	print("Interaction bounds %s: centre=%s size=%s padding=%s range=%.2f m" % [
		area.name, str(raw_center), str(fitted_shape.size), str(padding), max_distance
	])
	return true


func _fit_interaction_area_to_visuals(
	area_path: String,
	visual_paths: Array[String],
	padding: Vector3,
	max_distance: float
) -> bool:
	var area := get_node_or_null(area_path) as Area3D
	if area == null:
		push_warning("Interaction area is missing: " + area_path)
		return false
	var parent_space := area.get_parent() as Node3D
	if parent_space == null:
		push_warning("Interaction area parent is not Node3D: " + area_path)
		return false
	var visual_roots: Array[Node3D] = []
	for visual_path in visual_paths:
		var visual_root := get_node_or_null(visual_path) as Node3D
		if visual_root != null:
			visual_roots.append(visual_root)
	if visual_roots.is_empty():
		push_warning("No visual roots were found for interaction area: " + area_path)
		return false
	var visual_bounds := _compute_visible_mesh_bounds_in_space(visual_roots, parent_space)
	if visual_bounds.size.length_squared() <= 0.000001:
		push_warning("No visible mesh bounds were found for interaction area: " + area_path)
		return false
	var center := visual_bounds.position + visual_bounds.size * 0.5
	return _apply_interaction_area_bounds(area, center, visual_bounds.size, padding, max_distance)


func _fit_nightstand_interaction_area() -> bool:
	var area := get_node_or_null("BedroomFurniture/NightstandInteraction") as Area3D
	var cabinet := get_node_or_null("BedroomFurniture/OptimizedNightstandModel") as Node3D
	if area == null or cabinet == null:
		push_warning("Nightstand interaction target or imported cabinet is missing.")
		return false
	var parent_space := area.get_parent() as Node3D
	if parent_space == null:
		return false
	var bounds := _compute_visible_mesh_bounds_in_space([cabinet], parent_space)
	if bounds.size.y <= 0.30:
		push_warning("Imported nightstand bounds are too small to create a safe interaction target.")
		return false
	# The lamp sits directly on the cabinet top. Keep the cabinet target on
	# the lower front/body and reserve the upper 0.16 m for the lamp target.
	var top_trim := minf(0.16, bounds.size.y * 0.28)
	var target_size := bounds.size
	target_size.y -= top_trim
	var target_center := bounds.position + bounds.size * 0.5
	target_center.y -= top_trim * 0.5
	return _apply_interaction_area_bounds(
		area,
		target_center,
		target_size,
		Vector3(0.07, 0.06, 0.07),
		2.45
	)


func _fit_furniture_interaction_bounds() -> void:
	# Fit interaction-only Areas to visible models after all imported assets attach.
	# Existing StaticBody3D collision and navigation remain separate and unchanged.
	_apply_interaction_area_bounds(
		get_node_or_null("BedroomFurniture/RearDoor/DoorInteraction") as Area3D,
		door_frame_local_center,
		Vector3(1.50, 2.20, 0.58),
		Vector3(0.04, 0.04, 0.04), 3.2
	)
	# ComputerInteraction is already fitted to the CRT above. Do not expand it
	# to the keyboard/mouse bounds; that would overlap DeskInteraction.
	# The native wardrobe target follows only the fixed carcass, not the
	# closed door leaves. Their hinges swing into the room, so including them
	# would make the aim volume unnecessarily broad near the cabinet front.
	var wardrobe_visual_paths: Array[String] = ["BedroomFurniture/Wardrobe"]
	if get_node_or_null("BedroomFurniture/Wardrobe/OptimizedWardrobeModel/ImportedWardrobeCarcass") != null:
		wardrobe_visual_paths = ["BedroomFurniture/Wardrobe/OptimizedWardrobeModel/ImportedWardrobeCarcass"]
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/WardrobeInteraction",
		wardrobe_visual_paths,
		Vector3(0.07, 0.07, 0.08), 3.0
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/MirrorInteraction",
		["BedroomFurniture/FullLengthMirror"],
		Vector3(0.06, 0.06, 0.10), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/ClockInteraction",
		["BedroomFurniture/WallClock"],
		Vector3(0.06, 0.06, 0.08), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/BookshelfInteraction",
		["BedroomFurniture/Bookshelf"],
		Vector3(0.06, 0.06, 0.08), 3.0
	)
	# Register the window's visual envelope with zero padding. The imported
	# frame is already fitted to the measured wall aperture, so this keeps the
	# interaction ray target exact while preserving the shared bounds diagnostics.
	# WindowInteraction is the shallow glass target, positioned on the pane in
	# _setup_imported_window_visual(). The moving curtain has its own Area3D;
	# do not recenter either target from the broad window visual bounds.
	_fit_nightstand_interaction_area()
	# Desk/chair share one GLB. Keep the inspection target on the desktop only.
	_apply_interaction_area_bounds(
		get_node_or_null("BedroomFurniture/DeskInteraction") as Area3D,
		Vector3(-0.6875, 0.85, -3.20),
		Vector3(2.15, 0.18, 0.78),
		Vector3(0.04, 0.03, 0.04), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/BedInteraction",
		["BedroomFurniture/Bed/OptimizedBedModel"],
		Vector3(0.08, 0.06, 0.08), 2.8
	)
	_fit_interaction_area_to_visuals(
		"BedroomFurniture/LampInteraction",
		["BedroomFurniture/ImportedBedsideLampModel"],
		Vector3(0.08, 0.06, 0.08), 2.8
	)


func _get_interaction_target_range(target: Node) -> float:
	if target != null and target.has_meta("max_interaction_distance"):
		return minf(interaction_distance, float(target.get_meta("max_interaction_distance")))
	return interaction_distance


func _ready() -> void:
	_setup_imported_bed_visual()
	_setup_imported_nightstand_visual()
	_setup_imported_bedside_lamp_visual()
	_setup_imported_bookshelf_visual()
	_setup_imported_bookshelf_book_stack()
	_setup_imported_desk_chair_set_visual()
	_setup_imported_rear_door_visual()
	_setup_wall_clock_visual()
	_setup_imported_wardrobe_visual()
	_setup_imported_window_visual()
	if window_blind_mesh == null:
		_setup_fallback_window_blind()
	_remove_window_moon_geometry()
	_setup_imported_full_length_mirror_visual()
	_setup_live_mirror_reflection()
	_setup_legacy_computer_screen()
	_setup_imported_computer_set_visual()
	_fit_furniture_interaction_bounds()
	_register_interaction_groups()
	_set_computer_screen_power(false, false)
	head.rotation.x = pitch
	safe_spawn_position = player.global_position
	_ensure_input_actions()
	interaction_aim_shape = CapsuleShape3D.new()
	interaction_aim_shape.radius = 0.18
	interaction_aim_query = PhysicsShapeQueryParameters3D.new()
	interaction_aim_query.shape = interaction_aim_shape
	interaction_aim_query.collision_mask = 2
	interaction_aim_query.collide_with_areas = true
	interaction_aim_query.collide_with_bodies = false
	interaction_aim_query.exclude = [player.get_rid()]
	mobile_controls_active = _should_build_mobile_controls()
	_build_hud()
	_init_room_audio()
	if mobile_controls_active:
		_build_mobile_controls()
	computer_requested.connect(_open_computer_terminal)
	# Runtime telemetry is opt-in and only exposed to the automated browser test.
	# Normal players never enable this channel unless they explicitly add ?e2e=1.
	if OS.has_feature("web"):
		e2e_telemetry_enabled = bool(JavaScriptBridge.eval(
			"(function(){try{return new URLSearchParams(window.location.search).get('e2e') === '1' || (window.parent && new URLSearchParams(window.parent.location.search).get('e2e') === '1');}catch(e){return false;}})()",
			true
		))
		JavaScriptBridge.eval("window.__NULLROOM_E2E_ENABLED = " + ("true" if e2e_telemetry_enabled else "false") + ";", true)
	wardrobe_is_open = _legacy_story_flag("wardrobe_opened")
	_set_wardrobe_visual_state(wardrobe_is_open, false)
	clock_event_completed = _legacy_story_flag("clock_ch3_event_seen")
	if clock_event_completed:
		clock_second_hand.rotation_degrees.y = clock_second_base_degrees + 6.0
	if OS.has_feature("web"):
		_notify_web_host("world-ready")

func _exit_tree() -> void:
	# Stop looping ambience and any one-shot audio before the scene releases its
	# AudioStreamPlayers. This also prevents deferred startup from reviving audio
	# after the world has already left the SceneTree.
	for audio_value in room_audio_players.values():
		var audio_player := audio_value as AudioStreamPlayer
		if is_instance_valid(audio_player):
			audio_player.stop()
	room_audio_players.clear()

	# Explicitly end tweens that can hold references to scene nodes or materials.
	for tween_value in [
		lamp_tween,
		subtitle_tween,
		interaction_hint_tween,
		computer_screen_tween,
		computer_screen_light_tween,
		wardrobe_tween
	]:
		var active_tween := tween_value as Tween
		if active_tween != null and is_instance_valid(active_tween):
			active_tween.kill()
	lamp_tween = null
	subtitle_tween = null
	interaction_hint_tween = null
	computer_screen_tween = null
	computer_screen_light_tween = null


func _register_interaction_groups() -> void:
	# Keep interaction areas usable even if a scene import or generated scene
	# variation drops serialized Node groups during runtime instantiation.
	var group_by_area_name := {
		"DoorInteraction": "door_interaction",
		"ComputerInteraction": "computer_interaction",
		"WardrobeInteraction": "wardrobe_interaction",
		"MirrorInteraction": "mirror_interaction",
		"ClockInteraction": "clock_interaction",
		"BookshelfInteraction": "bookshelf_interaction",
		"CurtainInteraction": "curtain_interaction",
		"WindowInteraction": "window_interaction",
		"NightstandInteraction": "nightstand_interaction",
		"DeskInteraction": "desk_interaction",
		"BedInteraction": "bed_interaction",
		"LampInteraction": "lamp_interaction"
	}
	for area_node in find_children("*", "Area3D", true, false):
		var area := area_node as Area3D
		if area == null:
			continue
		var expected_group: String = group_by_area_name.get(str(area.name), "")
		if expected_group.is_empty():
			continue
		if not area.is_in_group(expected_group):
			area.add_to_group(expected_group)


func _should_build_mobile_controls() -> bool:
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("web"):
		# Some Android browsers report incomplete pointer metadata in embedded WebGL/WebAssembly
		# contexts. Include touch-capability, coarse/no-hover media features and the mobile UA
		# fallback so the scene does not accidentally enable mouse-look on a touch device.
		return bool(JavaScriptBridge.eval("!!(navigator.maxTouchPoints > 0 || (window.matchMedia && (window.matchMedia('(pointer: coarse)').matches || window.matchMedia('(hover: none)').matches)) || /Android|iPhone|iPad|iPod/i.test(navigator.userAgent || ''))"))
	return false

func _ensure_input_actions() -> void:
	var bindings := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_ENTER, KEY_KP_ENTER]
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode in bindings[action]:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			InputMap.action_add_event(action, key_event)

func _physics_process(delta: float) -> void:
	# Recover if the player ever leaves the room floor or a collider fails.
	if player.global_position.y < FALL_RECOVERY_Y:
		player.global_position = safe_spawn_position
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	if computer_transition_active or (clock_event_active and clock_event_page == 0):
		_stop_footstep_clip()
		footstep_timer = 0.0
		player.velocity = Vector3.ZERO
		_clear_physics_interaction_target()
		return
	if player_is_seated_at_computer:
		_stop_footstep_clip()
		footstep_timer = 0.0
		player.velocity = Vector3.ZERO
		if not _is_modal_open():
			var seated_input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") + touch_move
			if seated_input.length() > 0.12:
				_stand_from_computer_chair()
		_clear_physics_interaction_target()
		return
	if _is_modal_open():
		_stop_footstep_clip()
		footstep_timer = 0.0
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		if not player.is_on_floor():
			player.velocity.y -= 20.0 * delta
		else:
			player.velocity.y = -0.1
		player.move_and_slide()
		_clear_physics_interaction_target()
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input_dir += touch_move
	input_dir = input_dir.limit_length()
	var movement_basis := player.global_transform.basis
	var direction := (movement_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	player.velocity.x = direction.x * walk_speed
	player.velocity.z = direction.z * walk_speed
	if not player.is_on_floor():
		player.velocity.y -= 20.0 * delta
	else:
		player.velocity.y = -0.1
	player.move_and_slide()
	_update_footstep_audio(delta)
	_refresh_look_target_from_physics(delta)


func _clear_physics_interaction_target() -> void:
	cached_look_target = null
	look_target_refresh_timer = 0.0
	interaction_request_pending = false
	pending_interaction_target = null


func _refresh_look_target_from_physics(delta: float) -> void:
	# PhysicsDirectSpaceState queries are only authoritative after the physics
	# server has synchronized collision transforms. Refresh the reticle target
	# here, not from idle _process(), so an unmoving player can aim reliably.
	look_target_refresh_timer = maxf(0.0, look_target_refresh_timer - delta)
	if (
		look_target_refresh_timer <= 0.0
		or cached_look_target == null
		or not is_instance_valid(cached_look_target)
		or not cached_look_target.is_inside_tree()
		or interaction_request_pending
	):
		# A button/key press always requests a fresh physics-space reticle query.
		# Never execute a stale cached target just because the refresh interval
		# has not elapsed yet.
		view_camera.force_update_transform()
		cached_look_target = _get_look_target()
		look_target_refresh_timer = LOOK_TARGET_REFRESH_INTERVAL
	if interaction_request_pending:
		var target := pending_interaction_target
		if target == null or not is_instance_valid(target) or not target.is_inside_tree() or not _is_interaction_target(target):
			target = cached_look_target
		interaction_request_pending = false
		pending_interaction_target = null
		_interact_with_target(target)

func _process(delta: float) -> void:
	_update_mirror_reflection_camera(delta)
	if computer_return_pending:
		_process_host_return_signal()
	if e2e_telemetry_enabled:
		_process_e2e_commands()
	if clock_event_completed and not clock_event_active:
		var second_hand_progress := fposmod(clock_second_hand.rotation_degrees.y - clock_second_base_degrees + delta * 6.0, 360.0)
		clock_second_hand.rotation_degrees.y = clock_second_base_degrees + second_hand_progress
	if subtitle_panel != null and subtitle_panel.visible and subtitle_time_remaining > 0.0:
		subtitle_time_remaining = maxf(0.0, subtitle_time_remaining - delta)
		if subtitle_time_remaining <= 0.0:
			_hide_interaction_text()
	var modal_open := _is_modal_open()
	var target: Node = cached_look_target
	if modal_open or clock_event_active:
		target = null
	elif target == null or not is_instance_valid(target) or not target.is_inside_tree():
		cached_look_target = null
		target = null
	if e2e_telemetry_enabled:
		e2e_telemetry_elapsed += delta
		if e2e_telemetry_elapsed >= 0.15:
			e2e_telemetry_elapsed = 0.0
			_emit_e2e_telemetry(target, modal_open)
	if crosshair_label != null:
		crosshair_label.visible = not modal_open
	if modal_open or clock_event_active:
		_set_interaction_hint("", "")
		return
	if target == null:
		_set_interaction_hint("", "对准物品后按 E 交互")
		return
	var hint_text := "E / 交互"
	if target.is_in_group("computer_interaction"):
		hint_text = "E / 使用电脑"
	elif target.is_in_group("door_interaction"):
		hint_text = "E / 查看房门"
	elif target.is_in_group("lamp_interaction"):
		hint_text = "E / " + ("关闭床头灯" if bedside_lamp_is_on else "打开床头灯")
	elif target.is_in_group("wardrobe_interaction"):
		hint_text = "E / " + ("关上衣柜" if wardrobe_is_open else "打开衣柜")
	elif target.is_in_group("mirror_interaction"):
		hint_text = "E / 查看镜子"
	elif target.is_in_group("clock_interaction"):
		hint_text = "E / 查看时钟"
	elif target.is_in_group("bookshelf_interaction"):
		hint_text = "E / 检查书柜"
	elif target.is_in_group("curtain_interaction"):
		hint_text = "E / " + ("放下窗帘" if window_blind_is_raised else "拉起窗帘")
	elif target.is_in_group("window_interaction"):
		hint_text = "E / 查看窗户"
	elif target.is_in_group("nightstand_interaction"):
		hint_text = "E / 检查床头柜"
	elif target.is_in_group("desk_interaction"):
		hint_text = "E / 查看书桌"
	elif target.is_in_group("bed_interaction"):
		hint_text = "E / 查看床"
	_set_interaction_hint(str(target.get_instance_id()), hint_text)
func _process_host_return_signal() -> void:
	# The parent host raises this mailbox only after the hidden legacy game returns
	# focus to the live Godot iframe. Restore the computer session explicitly;
	# visibility/rAF resuming alone does not guarantee the modal/seat UI is intact.
	var host_returned := bool(JavaScriptBridge.eval("window.__NULLROOM_HOST_RETURNED_FROM_LEGACY === true", true))
	if not host_returned:
		return
	JavaScriptBridge.eval("window.__NULLROOM_HOST_RETURNED_FROM_LEGACY = false;", true)
	computer_return_pending = false
	touch_move = Vector2.ZERO
	_reset_virtual_joystick()
	if computer_transition_tween != null and is_instance_valid(computer_transition_tween):
		computer_transition_tween.kill()
	computer_transition_tween = null
	computer_transition_active = false
	if computer_seat_pose_valid:
		player.global_position = computer_seated_position
		player.global_rotation = computer_seated_rotation
		head.position = computer_seated_head_position
		pitch = computer_seated_pitch
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = true
	if computer_panel == null or not is_instance_valid(computer_panel):
		_open_computer_terminal()
	else:
		computer_panel.visible = true
		_set_computer_screen_power(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("Computer session restored after returning from legacy game: seated=%s panel=%s" % [
		player_is_seated_at_computer,
		computer_panel != null and is_instance_valid(computer_panel) and computer_panel.visible
	])


func _process_e2e_commands() -> void:
	# Evaluate against the actual iframe window global. The default eval context
	# is a temporary runtime function scope, which is not suitable for this
	# cross-frame E2E command mailbox.
	var command := str(JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND || ''", true))
	if command.is_empty():
		return
	JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND = ''; window.__NULLROOM_E2E_COMMAND_ERROR = ''; window.__NULLROOM_E2E_COMMAND_RESULT = '';", true)
	match command:
		"open-computer":
			_sit_at_computer_chair()
		"click-launch-button":
			if computer_launch_button != null and is_instance_valid(computer_launch_button) and not computer_launch_button.disabled:
				computer_launch_button.pressed.emit()
			else:
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'Launch button is missing or disabled';", true)
		"press-escape":
			# The browser may resume this hidden WebGL iframe without restoring
			# keyboard focus. Route the E2E Escape command through the same shared
			# handler used by _input(), rather than depending on browser focus or
			# Input.parse_input_event() delivery to a background canvas.
			if not _handle_escape_input():
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'Escape handler had no open modal to close';", true)
		"close-computer":
			_close_computer_terminal()
		"toggle-curtain":
			_toggle_window_blind()
		"toggle-wardrobe":
			_toggle_wardrobe_interaction()
		"aim-curtain":
			var curtain_target_path := "BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction"
			if get_node_or_null(curtain_target_path) == null:
				curtain_target_path = "FallbackAnimatedCurtain/CurtainInteraction"
			if not _e2e_aim_at_target(curtain_target_path, Vector3.RIGHT):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'CurtainInteraction target is missing';", true)
		"aim-window":
			if not _e2e_aim_at_target("BedroomFurniture/WindowInteraction", Vector3.RIGHT):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'WindowInteraction target is missing';", true)
		"aim-wardrobe":
			if not _e2e_aim_at_target("BedroomFurniture/WardrobeInteraction", Vector3.LEFT):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'WardrobeInteraction target is missing';", true)
		"aim-mirror":
			if not _e2e_aim_at_mirror():
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'MirrorInteraction is not reachable from the mirror front side';", true)
		"mirror-camera-yaw":
			# Rotate the camera around its own optical origin; the eye position stays fixed.
			view_camera.rotation.y += deg_to_rad(10.0)
			view_camera.force_update_transform()
			cached_look_target = null
			look_target_refresh_timer = 0.0
		"mirror-camera-reset-yaw":
			view_camera.rotation.y -= deg_to_rad(10.0)
			view_camera.force_update_transform()
			cached_look_target = null
			look_target_refresh_timer = 0.0
		"mirror-position-shift":
			var mirror_target := get_node_or_null("BedroomFurniture/MirrorInteraction") as Node3D
			var mirror_normal := mirror_reflection_plane_normal
			if mirror_target == null or mirror_normal.length_squared() < 0.99:
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'Mirror target or front-plane normal is missing';", true)
			else:
				# Move 16 cm straight toward the glass, not sideways along it.
				# Also restore the local eye yaw here, so the move command can
				# realign the player in one operation without a separate mailbox call.
				player.velocity = Vector3.ZERO
				view_camera.rotation.y = 0.0
				player.force_update_transform()
				head.force_update_transform()
				view_camera.force_update_transform()
				player.global_position -= mirror_normal * 0.16
				var mirror_direction := (mirror_target.global_position - view_camera.global_position).normalized()
				player.rotation.y = atan2(-mirror_direction.x, -mirror_direction.z)
				pitch = asin(clampf(mirror_direction.y, -1.0, 1.0))
				head.rotation.x = pitch
				player.force_update_transform()
				head.force_update_transform()
				view_camera.force_update_transform()
		"interact":
			_interact()
		_:
			JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'Unknown E2E command';", true)
	JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_RESULT = " + JSON.stringify(command) + ";", true)


func _e2e_aim_at_target(target_path: String, approach_direction: Vector3) -> bool:
	# E2E-only positioning lets automated checks exercise the real centre-reticle
	# interaction path without depending on a human finger/controller trajectory.
	var target_node := get_node_or_null(target_path) as Node3D
	if target_node == null:
		return false
	var saved_player_height := player.global_position.y
	player.velocity = Vector3.ZERO
	player.global_position = target_node.global_position + approach_direction.normalized() * 2.1
	player.global_position.y = saved_player_height
	player.rotation = Vector3.ZERO
	# The camera is offset from the player's yaw pivot. Rotating the player moves
	# the camera origin, so solve against the updated origin instead of reusing a
	# direction calculated before the player turns.
	head.rotation = Vector3.ZERO
	view_camera.rotation = Vector3.ZERO
	player.force_update_transform()
	head.force_update_transform()
	view_camera.force_update_transform()
	for iteration in range(6):
		var direction := (target_node.global_position - view_camera.global_position).normalized()
		var horizontal_length := Vector2(direction.x, direction.z).length()
		player.rotation.y = atan2(-direction.x, -direction.z)
		pitch = atan2(direction.y, maxf(horizontal_length, 0.0001))
		head.rotation.x = pitch
		player.force_update_transform()
		head.force_update_transform()
		view_camera.force_update_transform()
	cached_look_target = null
	look_target_refresh_timer = 0.0
	return true


func _e2e_aim_at_mirror() -> bool:
	# Derive the approach direction from the actual reflective plane, so the
	# browser test always starts on the correct side even if the mirror rotates.
	var target := get_node_or_null("BedroomFurniture/MirrorInteraction") as Node3D
	if target == null or mirror_reflection_surface == null or not is_instance_valid(mirror_reflection_surface):
		return false
	var front_normal := mirror_reflection_plane_normal
	if front_normal.length_squared() < 0.99:
		return false
	var saved_player_height := player.global_position.y
	player.velocity = Vector3.ZERO
	player.global_position = target.global_position + front_normal * 2.1
	player.global_position.y = saved_player_height
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	view_camera.rotation = Vector3.ZERO
	player.force_update_transform()
	head.force_update_transform()
	view_camera.force_update_transform()

	# The camera is offset from the head pivot. Rotating the player changes the
	# camera's world-space origin, so a one-shot direction computed before yaw
	# is applied is no longer accurate. Iterate using the camera's *updated*
	# origin until its centre ray points at the interaction target.
	for iteration in range(6):
		var direction := (target.global_position - view_camera.global_position).normalized()
		var horizontal_length := Vector2(direction.x, direction.z).length()
		player.rotation.y = atan2(-direction.x, -direction.z)
		pitch = atan2(direction.y, maxf(horizontal_length, 0.0001))
		head.rotation.x = pitch
		player.force_update_transform()
		head.force_update_transform()
		view_camera.force_update_transform()

	cached_look_target = null
	look_target_refresh_timer = 0.0
	return true


func _handle_escape_input() -> bool:
	if not _is_modal_open():
		return false
	_close_computer_terminal()
	return true


func _emit_e2e_telemetry(target: Node, modal_open: bool) -> void:
	var target_name := str(target.name) if target != null and is_instance_valid(target) else ""
	var world_position := player.global_position
	var camera_position := view_camera.global_position
	var clock_target := get_node_or_null("BedroomFurniture/ClockInteraction") as Node3D
	var clock_position := clock_target.global_position if clock_target != null else Vector3.ZERO
	var bed_target := get_node_or_null("BedroomFurniture/BedInteraction") as Node3D
	var bed_position := bed_target.global_position if bed_target != null else Vector3.ZERO
	var master_bus_index := AudioServer.get_bus_index("Master")
	var master_bus_peak_left_db := -120.0
	var master_bus_muted := true
	if master_bus_index >= 0:
		master_bus_peak_left_db = AudioServer.get_bus_peak_volume_left_db(master_bus_index, 0)
		master_bus_muted = AudioServer.is_bus_mute(master_bus_index)
	var ambient_audio_player := room_audio_players.get("ambient") as AudioStreamPlayer
	var clock_audio_player := room_audio_players.get("clock") as AudioStreamPlayer
	var audio_context_state := "native"
	if OS.has_feature("web"):
		audio_context_state = str(JavaScriptBridge.eval(
			"window.__NULLROOM_GODOT_AUDIO_CONTEXT ? window.__NULLROOM_GODOT_AUDIO_CONTEXT.state : 'missing'",
			true
		))
	var wardrobe_left_door_height := 0.0
	var wardrobe_right_door_height := 0.0
	var wardrobe_carcass_height := 0.0
	if wardrobe_imported_closed_model != null and is_instance_valid(wardrobe_imported_closed_model):
		var left_height_mesh := wardrobe_imported_closed_model.find_child("WardrobeDoorLeft", true, false) as MeshInstance3D
		var right_height_mesh := wardrobe_imported_closed_model.find_child("WardrobeDoorRight", true, false) as MeshInstance3D
		var carcass_height_node := wardrobe_imported_closed_model.find_child("ImportedWardrobeCarcass", true, false)
		var carcass_height_bounds := _wardrobe_node_bounds_in_world(carcass_height_node)
		if left_height_mesh != null and right_height_mesh != null and carcass_height_bounds.size.y > 0.01:
			wardrobe_left_door_height = _wardrobe_mesh_bounds_in_world(left_height_mesh).size.y
			wardrobe_right_door_height = _wardrobe_mesh_bounds_in_world(right_height_mesh).size.y
			wardrobe_carcass_height = carcass_height_bounds.size.y
	var mirror_screen_corners: Array = []
	var mirror_fixed_point_screen: Array = []
	var mirror_camera_plane_distance := -1.0
	var mirror_viewport_size := get_viewport().get_visible_rect().size
	if mirror_reflection_surface != null and is_instance_valid(mirror_reflection_surface):
		var mirror_plane_normal := mirror_reflection_plane_normal
		mirror_camera_plane_distance = absf((camera_position - mirror_reflection_plane_point).dot(mirror_plane_normal))
		var mirror_aabb := mirror_reflection_surface.get_aabb()
		for corner_index in range(8):
			var mirror_world_corner := mirror_reflection_surface.global_transform * mirror_aabb.get_endpoint(corner_index)
			if not view_camera.is_position_behind(mirror_world_corner):
				var mirror_screen_corner := view_camera.unproject_position(mirror_world_corner)
				mirror_screen_corners.append([mirror_screen_corner.x, mirror_screen_corner.y])
		# A stable off-centre point lets the browser regression sample the same
		# physical patch of glass before and after a head-only camera rotation.
		# Sample a true point on the broad front face, offset from the crosshair.
		# The GLB may place its thin axis on X, Y or Z, so derive the local
		# normal and choose horizontal/vertical tangent axes from its transform.
		var mirror_local_center := mirror_aabb.get_center()
		var mirror_local_extent := mirror_aabb.size.dot(mirror_reflection_local_plane_normal.abs())
		var fixed_local_point := mirror_local_center + mirror_reflection_local_plane_normal * mirror_local_extent * 0.5
		var horizontal_axis := Vector3.ZERO
		var vertical_axis := Vector3.ZERO
		var horizontal_score := -1.0
		var vertical_score := -1.0
		var local_axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		for local_axis in local_axes:
			if absf(local_axis.dot(mirror_reflection_local_plane_normal)) > 0.8:
				continue
			var axis_extent: float = mirror_aabb.size.dot(local_axis.abs())
			var world_axis: Vector3 = (mirror_reflection_surface.global_basis * local_axis).normalized()
			var horizontal_alignment := Vector2(world_axis.x, world_axis.z).length()
			var vertical_alignment := absf(world_axis.dot(Vector3.UP))
			if horizontal_alignment * axis_extent > horizontal_score:
				horizontal_score = horizontal_alignment * axis_extent
				horizontal_axis = local_axis
			if vertical_alignment * axis_extent > vertical_score:
				vertical_score = vertical_alignment * axis_extent
				vertical_axis = local_axis
		if horizontal_axis != Vector3.ZERO:
			fixed_local_point += horizontal_axis * mirror_aabb.size.dot(horizontal_axis.abs()) * 0.16
		if vertical_axis != Vector3.ZERO:
			fixed_local_point += vertical_axis * mirror_aabb.size.dot(vertical_axis.abs()) * 0.05
		var fixed_world_point := mirror_reflection_surface.global_transform * fixed_local_point
		if view_camera.is_position_in_frustum(fixed_world_point):
			var fixed_screen_point := view_camera.unproject_position(fixed_world_point)
			mirror_fixed_point_screen = [fixed_screen_point.x, fixed_screen_point.y]
	var mirror_material := mirror_reflection_surface.material_override as ShaderMaterial if mirror_reflection_surface != null and is_instance_valid(mirror_reflection_surface) else null
	var blind_material := window_blind_mesh.material_override as StandardMaterial3D if window_blind_mesh != null and is_instance_valid(window_blind_mesh) else null
	var blind_body := window_blind_collision.get_parent() as CollisionObject3D if window_blind_collision != null and is_instance_valid(window_blind_collision) else null
	var window_area := window_glass_interaction_area if window_glass_interaction_area != null and is_instance_valid(window_glass_interaction_area) else get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	var curtain_interaction_world_height := 0.0
	if curtain_interaction_area != null and is_instance_valid(curtain_interaction_area):
		var curtain_interaction_collision := curtain_interaction_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var curtain_interaction_box := curtain_interaction_collision.shape as BoxShape3D if curtain_interaction_collision != null else null
		if curtain_interaction_box != null:
			curtain_interaction_world_height = curtain_interaction_box.size.y * curtain_interaction_collision.global_transform.basis.y.length()
	var curtain_screen_position: Array = []
	if curtain_interaction_area != null and is_instance_valid(curtain_interaction_area) and view_camera.is_position_in_frustum(curtain_interaction_area.global_position):
		var curtain_screen := view_camera.unproject_position(curtain_interaction_area.global_position)
		curtain_screen_position = [curtain_screen.x, curtain_screen.y]
	var window_screen_position: Array = []
	if window_area != null and is_instance_valid(window_area) and view_camera.is_position_in_frustum(window_area.global_position):
		var window_screen := view_camera.unproject_position(window_area.global_position)
		window_screen_position = [window_screen.x, window_screen.y]
	var state := {
		"mirror_reflection_camera_active": mirror_reflection_viewport != null and is_instance_valid(mirror_reflection_viewport) and mirror_reflection_camera != null and is_instance_valid(mirror_reflection_camera) and mirror_reflection_viewport.get_camera_3d() == mirror_reflection_camera,
		"mirror_reflection_render_mode": mirror_reflection_viewport.render_target_update_mode if mirror_reflection_viewport != null and is_instance_valid(mirror_reflection_viewport) else -1,
		"mirror_reflection_render_pending": mirror_reflection_render_pending_frames > 0,
		"mirror_reflection_updates_requested": mirror_reflection_updates_requested,
		"mirror_surface_uses_viewport_texture": mirror_material != null and mirror_material.get_shader_parameter("reflection_texture") is ViewportTexture,
		"mirror_surface_uses_projective_mapping": mirror_material != null and bool(mirror_reflection_surface.get_meta("uses_projective_reflection", false)),
		"mirror_screen_corners": mirror_screen_corners,
		"mirror_fixed_point_screen": mirror_fixed_point_screen,
		"mirror_viewport_size": [mirror_viewport_size.x, mirror_viewport_size.y],
		"mirror_reflection_viewport_size": [mirror_reflection_viewport.size.x, mirror_reflection_viewport.size.y] if mirror_reflection_viewport != null and is_instance_valid(mirror_reflection_viewport) else [0, 0],
		"camera_fov": view_camera.fov,
		"mirror_reflection_fov": mirror_reflection_camera.fov if mirror_reflection_camera != null and is_instance_valid(mirror_reflection_camera) else -1.0,
		"mirror_camera_plane_distance": mirror_camera_plane_distance,
		"ready": true,
		"room_audio_unlocked": room_audio_unlocked,
		"ambient_playing": ambient_audio_player != null and is_instance_valid(ambient_audio_player) and ambient_audio_player.playing,
		"clock_playing": clock_audio_player != null and is_instance_valid(clock_audio_player) and clock_audio_player.playing,
		"master_bus_muted": master_bus_muted,
		"master_bus_peak_left_db": master_bus_peak_left_db,
		"audio_context_state": audio_context_state,
		"position": {
			"x": world_position.x,
			"y": world_position.y,
			"z": world_position.z
		},
		"camera_position": {
			"x": camera_position.x,
			"y": camera_position.y,
			"z": camera_position.z
		},
		"camera_yaw": view_camera.global_rotation.y,
		"clock_target_position": {
			"x": clock_position.x,
			"y": clock_position.y,
			"z": clock_position.z
		},
		"bed_target_position": {
			"x": bed_position.x,
			"y": bed_position.y,
			"z": bed_position.z
		},
		"yaw": player.rotation.y,
		"pitch": pitch,
		"look_target": target_name,
		"modal_open": modal_open,
		"interaction_text_visible": subtitle_panel != null and is_instance_valid(subtitle_panel) and subtitle_panel.visible,
		"interaction_text": subtitle_body.text if subtitle_body != null and is_instance_valid(subtitle_body) else "",
		"mobile_controls": mobile_controls_active,
		"interaction_button_visible": interaction_button != null and is_instance_valid(interaction_button) and interaction_button.visible,
		"interaction_button_rect": [
			interaction_button.get_global_rect().position.x,
			interaction_button.get_global_rect().position.y,
			interaction_button.get_global_rect().size.x,
			interaction_button.get_global_rect().size.y
		] if interaction_button != null and is_instance_valid(interaction_button) and interaction_button.visible else [],
		"interaction_viewport_size": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"interaction_attempt_count": interaction_attempt_count,
		"interaction_button_touch_count": interaction_button_touch_count,
		"interaction_last_target_name": interaction_last_target_name,
		"mobile_world_tap_count": mobile_world_tap_count,
		"mobile_world_tap_last_target": mobile_world_tap_last_target_name,
		"mobile_world_tap_attempt_count": mobile_world_tap_attempt_count,
		"mobile_world_tap_last_screen_position": [mobile_world_tap_last_screen_position.x, mobile_world_tap_last_screen_position.y],
		"window_interaction_count": window_interaction_count,
		"curtain_interaction_screen_position": curtain_screen_position,
		"curtain_interaction_world_height": curtain_interaction_world_height,
		"window_interaction_screen_position": window_screen_position,
		"curtain_interaction_ready": curtain_interaction_area != null and is_instance_valid(curtain_interaction_area) and curtain_interaction_area.monitoring and curtain_interaction_area.input_ray_pickable and curtain_interaction_area.collision_layer == 2,
		"window_blind_toggle_count": window_blind_toggle_count,
		"touch_move": [touch_move.x, touch_move.y],
		"clock_checked_count": clock_checked_count,
		"door_open": door_is_open,
		"lamp_on": bedside_lamp_is_on,
		"wardrobe_open": wardrobe_is_open,
		"wardrobe_left_height": wardrobe_left_door_height,
		"wardrobe_right_height": wardrobe_right_door_height,
		"wardrobe_carcass_height": wardrobe_carcass_height,
		"wardrobe_left_angle": wardrobe_left_door_pivot.rotation_degrees.y if wardrobe_left_door_pivot != null and is_instance_valid(wardrobe_left_door_pivot) else 0.0,
		"wardrobe_right_angle": wardrobe_right_door_pivot.rotation_degrees.y if wardrobe_right_door_pivot != null and is_instance_valid(wardrobe_right_door_pivot) else 0.0,
		"wardrobe_animation_ready": wardrobe_left_door_pivot != null and is_instance_valid(wardrobe_left_door_pivot) and wardrobe_right_door_pivot != null and is_instance_valid(wardrobe_right_door_pivot),
		"window_blind_raised": window_blind_is_raised,
		"window_blind_exists": window_blind_mesh != null and is_instance_valid(window_blind_mesh),
		"window_blind_scale_y": window_blind_mesh.scale.y if window_blind_mesh != null and is_instance_valid(window_blind_mesh) else 0.0,
		"window_blind_material_tint": [blind_material.albedo_color.r, blind_material.albedo_color.g, blind_material.albedo_color.b] if blind_material != null else [],
		"window_blind_uv_scale": [blind_material.uv1_scale.x, blind_material.uv1_scale.y] if blind_material != null else [],
		"window_blind_normal_scale": blind_material.normal_scale if blind_material != null else 0.0,
		"window_blind_roughness": blind_material.roughness if blind_material != null else 0.0,
		"window_blind_pbr_maps_loaded": blind_material != null and blind_material.albedo_texture != null and blind_material.normal_texture != null and blind_material.roughness_texture != null and blind_material.heightmap_texture != null,
		"window_blind_heightmap_enabled": blind_material != null and blind_material.heightmap_enabled,
		"window_blind_heightmap_scale": blind_material.heightmap_scale if blind_material != null else 0.0,
		"window_blind_emission_enabled": blind_material != null and blind_material.emission_enabled,
		"window_blind_emission_energy": blind_material.emission_energy_multiplier if blind_material != null else 0.0,
		"window_blind_emission_texture_loaded": blind_material != null and blind_material.emission_texture != null and blind_material.emission_texture == blind_material.albedo_texture,
		"window_blind_collision_layer": blind_body.collision_layer if blind_body != null else -1,
		"window_interaction_ready": window_area != null and window_area.is_inside_tree() and window_area.input_ray_pickable and window_area.collision_layer == 2,
		"window_interaction_enabled": window_area != null and window_area.monitoring and window_area.monitorable,
		"player_seated": player_is_seated_at_computer,
		"computer_transition_active": computer_transition_active,
		"computer_screen_on": computer_screen_is_on,
		"computer_model_loaded": get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") != null and (get_node("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D).visible,
		"computer_panel_visible": computer_panel != null and is_instance_valid(computer_panel) and computer_panel.visible,
		"computer_bridge_enabled": _is_web_game_bridge_enabled(),
		"computer_launch_available": computer_launch_button != null and is_instance_valid(computer_launch_button) and not computer_launch_button.disabled,
		"e2e_enabled": e2e_telemetry_enabled,
		# Monotonic heartbeat lets browser tests distinguish fresh telemetry from
		# stale state retained while the Godot iframe is hidden behind DARK RUINS.
		"timestamp_msec": Time.get_ticks_msec(),
		"on_floor": player.is_on_floor()
	}
	var payload := JSON.stringify(state)
	JavaScriptBridge.eval("window.__NULLROOM_E2E_STATE = " + payload + "; window.dispatchEvent(new CustomEvent('nullroom-e2e-state', { detail: " + payload + " })); if (window.parent && window.parent !== window) window.parent.postMessage({ type: 'nullroom-e2e-state', version: 1, detail: " + payload + " }, window.location.origin);", true)


func _set_interaction_hint(hint_key: String, hint_text: String) -> void:
	var has_target := not hint_key.is_empty()
	# The action control is contextual: no reachable, visible target means no prompt and no tappable button.
	var should_show := has_target and not _is_modal_open() and not clock_event_active
	var subtitle_visible := subtitle_panel != null and subtitle_panel.visible
	var show_prompt_text := should_show and interaction_button == null and not subtitle_visible
	var display_text := hint_text if has_target else "对准物品后按 E 交互"
	var button_text := hint_text.replace("E / ", "") if has_target else "交互"
	if hint_key == current_hint_key and prompt_label != null and prompt_label.text == display_text and prompt_label.visible == show_prompt_text:
		if interaction_button == null or (interaction_button.text == button_text and interaction_button.visible == should_show and interaction_button.disabled == (not should_show)):
			return
	current_hint_key = hint_key
	if interaction_hint_tween != null and interaction_hint_tween.is_running():
		interaction_hint_tween.kill()
	prompt_label.text = display_text
	prompt_label.visible = show_prompt_text
	if interaction_button != null:
		interaction_button.text = button_text
		interaction_button.visible = should_show
		interaction_button.disabled = not should_show
	if not should_show:
		return
	if show_prompt_text:
		prompt_label.modulate.a = 0.0
		prompt_label.scale = Vector2(0.96, 0.96)
	if interaction_button != null:
		interaction_button.modulate.a = 0.0
		interaction_button.scale = Vector2(0.94, 0.94)
	interaction_hint_tween = create_tween().set_parallel(true)
	interaction_hint_tween.set_trans(Tween.TRANS_BACK)
	interaction_hint_tween.set_ease(Tween.EASE_OUT)
	if show_prompt_text:
		interaction_hint_tween.tween_property(prompt_label, "modulate:a", 1.0, 0.18)
		interaction_hint_tween.tween_property(prompt_label, "scale", Vector2.ONE, 0.24)
	if interaction_button != null:
		interaction_hint_tween.tween_property(interaction_button, "modulate:a", 0.9, 0.18)
		interaction_hint_tween.tween_property(interaction_button, "scale", Vector2.ONE, 0.24)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear_mobile_touch_state()


func _input(event: InputEvent) -> void:
	# Handle Escape before GUI controls can consume it. After returning from the
	# legacy game, focus may remain on a Godot desktop control; _unhandled_input
	# is then not guaranteed to receive the key even though the iframe is active.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _handle_escape_input():
			get_viewport().set_input_as_handled()
			return

	# Browsers may block WebAudio autoplay until a real user gesture.
	# Unlock before routing touch controls so joystick and interaction taps count.
	_unlock_room_audio_from_gesture(event)
	if not mobile_controls_active:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var touch_role := str(mobile_touch_roles.get(touch.index, ""))
		# Do not rely on Button.pressed for Android/WebGL. Some embedded browsers
		# deliver the finger stream to the viewport before Godot's GUI mouse
		# emulation, so a visible prompt can appear clickable but never activate.
		# Capture the whole touch gesture here and invoke the same interaction
		# path exactly once when the finger is released inside the action button.
		if touch.pressed and _is_over_interaction_button(touch.position):
			mobile_touch_roles[touch.index] = "interaction"
			get_viewport().set_input_as_handled()
			return
		if not touch.pressed and touch_role == "interaction":
			mobile_touch_roles.erase(touch.index)
			if _is_over_interaction_button(touch.position) and not _is_modal_open():
				interaction_button_touch_count += 1
				_interact()
			get_viewport().set_input_as_handled()
			return
		var allow_gui := false
		if touch.pressed:
			allow_gui = _is_modal_open() or _is_over_interaction_button(touch.position)
		else:
			allow_gui = touch_role == "ui"
		_handle_mobile_screen_touch(touch)
		if not allow_gui:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if str(mobile_touch_roles.get(drag.index, "")) == "interaction":
			get_viewport().set_input_as_handled()
			return
		var allow_gui := str(mobile_touch_roles.get(drag.index, "")) == "ui"
		_handle_mobile_screen_drag(drag)
		if not allow_gui:
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# Mobile browsers may synthesize mouse events for the same finger gesture.
	# The joystick/look split below is authoritative on touch devices; accepting
	# the synthetic mouse stream as well makes a joystick drag rotate the camera.
	if mobile_controls_active and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and _is_modal_open():
		if computer_panel != null and computer_panel.visible:
			_close_computer_terminal()
		if not OS.has_feature("mobile") and not mobile_controls_active:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("interact"):
		_interact()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_interact()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_view(event.relative * mouse_sensitivity)
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event is InputEventScreenTouch:
		_handle_mobile_screen_touch(event)
		return
	if event is InputEventScreenDrag:
		_handle_mobile_screen_drag(event)
		return
func _handle_mobile_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if mobile_touch_roles.has(event.index):
			_release_mobile_screen_touch(event.index)
		if _is_modal_open() or _is_over_interaction_button(event.position):
			mobile_touch_roles[event.index] = "ui"
			return
		if joystick_base != null and joystick_base.get_global_rect().has_point(event.position):
			if joystick_touch_index == -1:
				joystick_touch_index = event.index
				mobile_touch_roles[event.index] = "move"
				_update_virtual_joystick(event.position)
			else:
				mobile_touch_roles[event.index] = "blocked"
			return
		mobile_touch_start_positions[event.index] = event.position
		mobile_touch_started_at_msec[event.index] = Time.get_ticks_msec()
		if look_touch_index == -1 and event.position.x >= _get_mobile_look_zone_start_x():
			look_touch_index = event.index
			mobile_touch_roles[event.index] = "look"
			look_last_position = event.position
		else:
			# Non-joystick touches are neutral until they become a camera-look drag.
			# A stationary screen tap never activates a world object.
			mobile_touch_roles[event.index] = "idle"
		return
	# World-space finger taps are intentionally not interactions anymore.
	# Fingers outside the joystick only steer the camera; scene actions require
	# the contextual interaction button / keyboard action after reticle selection.
	_release_mobile_screen_touch(event.index)


func _release_mobile_screen_touch(touch_index: int) -> void:
	var role := str(mobile_touch_roles.get(touch_index, ""))
	mobile_touch_roles.erase(touch_index)
	mobile_touch_start_positions.erase(touch_index)
	mobile_touch_started_at_msec.erase(touch_index)
	if role == "move" and touch_index == joystick_touch_index:
		joystick_touch_index = -1
		touch_move = Vector2.ZERO
		_reset_virtual_joystick()
	elif role == "look" and touch_index == look_touch_index:
		look_touch_index = -1
		look_last_position = Vector2.ZERO


func _clear_mobile_touch_state() -> void:
	mobile_touch_roles.clear()
	mobile_touch_start_positions.clear()
	mobile_touch_started_at_msec.clear()
	joystick_touch_index = -1
	look_touch_index = -1
	touch_move = Vector2.ZERO
	look_last_position = Vector2.ZERO
	_reset_virtual_joystick()


func _handle_mobile_screen_drag(event: InputEventScreenDrag) -> void:
	var role := str(mobile_touch_roles.get(event.index, ""))
	if role == "move" and event.index == joystick_touch_index:
		_update_virtual_joystick(event.position)
		return
	if role != "look" or event.index != look_touch_index or _is_modal_open():
		return
	var start_position: Vector2 = mobile_touch_start_positions.get(event.index, event.position)
	var total_drag_distance := start_position.distance_to(event.position)
	# A touchscreen tap often wanders a few pixels while the finger settles.
	# Do not rotate the camera until that motion clearly becomes a drag; otherwise
	# a harmless tap changes the view while its click ray still references the
	# original touch point. The matching release threshold below then treats it
	# as one consistent tap gesture.
	if total_drag_distance <= MOBILE_TAP_MAX_DRIFT_PIXELS:
		look_last_position = event.position
		return
	var look_delta := event.position - look_last_position
	look_last_position = event.position
	if look_delta.length() > MAX_MOBILE_LOOK_STEP_PIXELS:
		return
	if look_delta.length_squared() > 0.0:
		_rotate_view(look_delta * touch_sensitivity)

func _get_mobile_look_zone_start_x(viewport_width: float = -1.0) -> float:
	var width := viewport_width
	if width <= 0.0:
		width = get_viewport().get_visible_rect().size.x
	# Reserve the full joystick width plus a gutter before camera-look begins.
	# The previous 42% split overlapped the joystick on narrow portrait screens.
	var safe_start := width * 0.56
	if joystick_base != null and is_instance_valid(joystick_base):
		safe_start = maxf(safe_start, joystick_base.get_global_rect().end.x + 14.0)
	return safe_start


func _rotate_view(delta: Vector2) -> void:
	player.rotate_y(-delta.x)
	pitch = clamp(pitch - delta.y, deg_to_rad(-80), deg_to_rad(80))
	head.rotation.x = pitch
	# Touch look can rotate the camera without translating the CharacterBody.
	# Propagate those transforms immediately and invalidate the physics-phase
	# target cache so the next physics tick samples the new reticle direction.
	player.force_update_transform()
	head.force_update_transform()
	view_camera.force_update_transform()
	cached_look_target = null
	look_target_refresh_timer = 0.0

func _interact() -> void:
	# The interaction control is an action on the current reticle target, not
	# on whichever object happened to be cached during an earlier frame.
	# Queue the request and force a fresh ray/occlusion/range check in
	# _refresh_look_target_from_physics() on the next physics tick.
	if _is_modal_open() or clock_event_active:
		return
	interaction_request_pending = true
	pending_interaction_target = null
	look_target_refresh_timer = 0.0


func _interact_with_target(target: Node) -> void:
	interaction_attempt_count += 1
	interaction_last_target_name = str(target.name) if target != null and is_instance_valid(target) else ""
	if target == null or _is_modal_open() or clock_event_active:
		return
	# The lamp, wardrobe, and locked rear door each use their matching original
	# recording. Other interactions remain silent until a matching clip exists.
	var has_dedicated_audio := target.is_in_group("lamp_interaction") or target.is_in_group("wardrobe_interaction") or target.is_in_group("clock_interaction") or target.is_in_group("door_interaction")
	if target.is_in_group("door_interaction"):
		_interact_with_locked_door()
	elif target.is_in_group("lamp_interaction"):
		_toggle_bedside_lamp()
	elif target.is_in_group("computer_interaction"):
		if computer_transition_active:
			return
		if not (_legacy_story_flag("dark_ruins_level3_complete") and _legacy_story_flag("clock_ch3_event_seen") and not _legacy_story_flag("computer_ch4_event_seen") and _call_legacy_story("startComputerChapter4Event")):
			_sit_at_computer_chair()
	elif target.is_in_group("wardrobe_interaction"):
		# Physical 3D feedback must never be swallowed by a one-time legacy story event.
		# Trigger the door motion on every interaction, then launch the story beat if due.
		var start_wardrobe_event := (
			_legacy_story_flag("dark_ruins_level2_complete")
			and not _legacy_story_flag("wardrobe_ch2_event_seen")
		)
		_toggle_wardrobe_interaction()
		if start_wardrobe_event:
			_call_legacy_story("startWardrobeChapterEvent")
	elif target.is_in_group("mirror_interaction"):
		if not (_legacy_story_flag("mirror_anomaly_seen") and not _legacy_story_flag("mirror_inspected_after_event") and _call_legacy_story("inspectMirror")):
			_show_interaction_text("镜子", "镜面蒙着一层灰。你的倒影似乎比你的动作慢了半拍。")
	elif target.is_in_group("clock_interaction"):
		_play_room_sound("clock")
		if _legacy_story_flag("dark_ruins_level3_complete") and not _legacy_story_flag("clock_ch3_event_seen"):
			_start_clock_chapter_event()
			if not has_dedicated_audio:
				_play_keyboard_tap()
			return
		clock_checked_count += 1
		var clock_text := "时钟的指针停在 11:10。你盯着它看了一会儿，秒针没有移动。"
		if clock_checked_count > 1:
			clock_text = "秒针仍然停在 11:10。你开始怀疑，这个时间是否从一开始就没有变化。"
		_show_interaction_text("墙上时钟", clock_text)
	elif target.is_in_group("bookshelf_interaction"):
		_show_interaction_text("书柜", "书柜里排列着许多旧书。大部分书脊没有标题，只有最右侧的一本书微微向外凸出。")
	elif target.is_in_group("curtain_interaction"):
		_toggle_window_blind()
	elif target.is_in_group("window_interaction"):
		window_interaction_count += 1
		_show_interaction_text("窗户", "窗玻璃冰冷而光滑。你能看见自己的轮廓，却看不清窗外更深处的东西。")
	elif target.is_in_group("nightstand_interaction"):
		_show_interaction_text("床头柜", "抽屉里只有一把生锈的小钥匙。钥匙上没有编号，也没有对应的锁。")
	elif target.is_in_group("desk_interaction"):
		_show_interaction_text("书桌", "桌面堆着旧书、空杯子和几张纸。键盘上积着灰，唯独回车键干净得像刚被按过。")
	elif target.is_in_group("bed_interaction"):
		_show_interaction_text("床", "床单有被人睡过的褶皱。枕头旁边压着一道很浅的凹痕，像是有人刚刚起身。")
	if not has_dedicated_audio:
		_play_keyboard_tap()

func _get_interaction_area_ray_depth(target: Node3D, origin: Vector3, direction: Vector3) -> float:
	# Measure reach to the near surface of the actual interaction box, not its
	# centre. Expand the box by the same narrow world-space aim tolerance used
	# by the capsule fallback so slightly off-centre mobile aiming still works.
	var collision := target.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D):
		return maxf(0.0, (target.global_position - origin).dot(direction))
	var inverse_basis := collision.global_transform.basis.inverse()
	var local_origin := collision.global_transform.affine_inverse() * origin
	var local_direction := inverse_basis * direction
	var half_size := (collision.shape as BoxShape3D).size * 0.5
	var tolerance := 0.18
	var local_padding := Vector3(
		tolerance * Vector3(inverse_basis.x.x, inverse_basis.y.x, inverse_basis.z.x).length(),
		tolerance * Vector3(inverse_basis.x.y, inverse_basis.y.y, inverse_basis.z.y).length(),
		tolerance * Vector3(inverse_basis.x.z, inverse_basis.y.z, inverse_basis.z.z).length()
	)
	half_size += local_padding
	var t_min := 0.0
	var t_max := INF
	for axis in 3:
		var axis_origin := local_origin[axis]
		var axis_direction := local_direction[axis]
		var extent := half_size[axis]
		if absf(axis_direction) < 0.000001:
			if axis_origin < -extent or axis_origin > extent:
				return INF
			continue
		var first := (-extent - axis_origin) / axis_direction
		var second := (extent - axis_origin) / axis_direction
		if first > second:
			var swap := first
			first = second
			second = swap
		t_min = maxf(t_min, first)
		t_max = minf(t_max, second)
		if t_min > t_max:
			return INF
	if t_max < 0.0:
		return INF
	return maxf(0.0, t_min)


func _get_look_target() -> Node:
	var origin := view_camera.global_position
	var direction := (-view_camera.global_transform.basis.z).normalized()

	var aim_distance := maxf(INTERACTION_AIM_DISTANCE, interaction_distance)
	var end := origin + direction * aim_distance
	var space_state := get_world_3d().direct_space_state

	# First try the exact center ray. Areas are on interaction layer 2; solid
	# furniture and walls are checked separately by _has_clear_interaction_line.
	var ray_query := PhysicsRayQueryParameters3D.create(origin, end)
	ray_query.collide_with_areas = true
	ray_query.collide_with_bodies = false
	ray_query.collision_mask = 2
	ray_query.exclude = [player.get_rid()]
	var ray_hit := space_state.intersect_ray(ray_query)
	if not ray_hit.is_empty():
		var ray_target := _find_interaction_target(ray_hit.get("collider"))
		var ray_position: Vector3 = ray_hit.get("position", end)
		if ray_target != null and origin.distance_to(ray_position) <= _get_interaction_target_range(ray_target):
			if _has_clear_interaction_line(origin, ray_position, ray_target):
				return ray_target

	# Prefer the exact centre-ray result before applying the mobile computer
	# assist. When the reticle is on the tabletop, the desk must stay selected;
	# the assist is only a fallback for a missed/offset computer hit.
	var assisted_computer := _get_mobile_computer_target(origin, direction)
	if assisted_computer != null:
		return assisted_computer

	return _get_interaction_target_from_aim_corridor(origin, direction, aim_distance)


func _get_interaction_target_from_aim_corridor(
	origin: Vector3,
	direction: Vector3,
	aim_distance: float
) -> Node3D:
	if interaction_aim_shape == null or interaction_aim_query == null:
		return null
	var normalized_direction := direction.normalized()
	if normalized_direction.length_squared() < 0.99:
		return null

	# One capsule query provides a narrow 18 cm aim corridor for both reticle
	# selection and direct mobile taps. It avoids a brittle requirement for a
	# fingertip or reticle ray to cross the exact centre of a small Area3D.
	interaction_aim_shape.height = aim_distance + interaction_aim_shape.radius * 2.0
	var reference_up := Vector3.UP
	if absf(normalized_direction.dot(reference_up)) > 0.98:
		reference_up = Vector3.FORWARD
	var aim_x_axis := normalized_direction.cross(reference_up).normalized()
	var aim_z_axis := aim_x_axis.cross(normalized_direction).normalized()
	var aim_basis := Basis(aim_x_axis, normalized_direction, aim_z_axis)
	interaction_aim_query.transform = Transform3D(
		aim_basis,
		origin + normalized_direction * (aim_distance * 0.5)
	)
	var nearby_hits := get_world_3d().direct_space_state.intersect_shape(interaction_aim_query, 64)
	var best_candidate: Node3D = null
	var best_lateral_distance := INF
	var best_depth := INF
	var checked_targets: Dictionary = {}
	for nearby_hit in nearby_hits:
		var candidate := _find_interaction_target(nearby_hit.get("collider"))
		if candidate == null:
			continue
		var candidate_id := candidate.get_instance_id()
		if checked_targets.has(candidate_id):
			continue
		checked_targets[candidate_id] = true
		var candidate_position := candidate.global_position
		var candidate_range := _get_interaction_target_range(candidate)
		var candidate_depth := _get_interaction_area_ray_depth(candidate, origin, normalized_direction)
		if not is_finite(candidate_depth) or candidate_depth > candidate_range:
			continue
		var candidate_center_depth := (candidate_position - origin).dot(normalized_direction)
		var center_ray_point := origin + normalized_direction * candidate_center_depth
		var lateral_distance := candidate_position.distance_to(center_ray_point)
		# Keep solid geometry as an occluder even when the shape query finds an
		# Area behind it. This makes the larger fingertip tolerance safe.
		if not _has_clear_interaction_line(origin, candidate_position, candidate):
			continue
		if _is_better_interaction_candidate(
			lateral_distance, candidate_depth, best_lateral_distance, best_depth
		):
			best_candidate = candidate
			best_lateral_distance = lateral_distance
			best_depth = candidate_depth
	return best_candidate


func _is_better_interaction_candidate(
	candidate_lateral: float,
	candidate_depth: float,
	best_lateral: float,
	best_depth: float
) -> bool:
	# The exact centre ray is resolved before this fallback. Within its narrow
	# capsule corridor, prefer the target closest to the reticle axis; when two
	# candidates are within 5 mm laterally, choose the nearer one along the ray.
	var lateral_delta := candidate_lateral - best_lateral
	if lateral_delta < -0.005:
		return true
	if absf(lateral_delta) <= 0.005:
		return candidate_depth < best_depth
	return false


func _get_mobile_computer_target(origin: Vector3, direction: Vector3) -> Node3D:
	if not mobile_controls_active or _is_modal_open() or player_is_seated_at_computer:
		return null
	var computer_target := get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Area3D
	if computer_target == null or not computer_target.is_inside_tree() or not computer_target.monitoring:
		return null

	var offset := computer_target.global_position - origin
	var distance := offset.length()
	var maximum_distance := minf(_get_interaction_target_range(computer_target), MOBILE_COMPUTER_AIM_DISTANCE)
	if distance < 0.1 or distance > maximum_distance:
		return null

	# Assistance must follow the full 3D reticle direction. A horizontal-only
	# check can select the computer while the camera is aimed well above/below it.
	var aim_direction := direction.normalized()
	var target_direction := offset / distance
	if aim_direction.dot(target_direction) < 0.70:
		return null
	if not _has_clear_interaction_line(origin, computer_target.global_position, computer_target):
		return null
	return computer_target


func _find_interaction_target(collider: Object) -> Node3D:
	if not collider is Node3D:
		return null
	var node := collider as Node3D
	while node != null:
		if _is_interaction_target(node):
			return node
		node = node.get_parent() as Node3D
	return null

func _is_interaction_target(node: Node) -> bool:
	return node.is_in_group("computer_interaction") or node.is_in_group("door_interaction") or node.is_in_group("lamp_interaction") or node.is_in_group("wardrobe_interaction") or node.is_in_group("mirror_interaction") or node.is_in_group("clock_interaction") or node.is_in_group("bookshelf_interaction") or node.is_in_group("curtain_interaction") or node.is_in_group("window_interaction") or node.is_in_group("nightstand_interaction") or node.is_in_group("desk_interaction") or node.is_in_group("bed_interaction")


func _append_collision_rids_recursive(node: Node, exclusions: Array[RID]) -> void:
	if node is CollisionObject3D:
		var collision_rid := (node as CollisionObject3D).get_rid()
		if not exclusions.has(collision_rid):
			exclusions.append(collision_rid)
	for child in node.get_children():
		_append_collision_rids_recursive(child, exclusions)


func _has_clear_interaction_line(origin: Vector3, target_position: Vector3, target: Node) -> bool:
	# The target's own furniture assembly must not hide its interaction Area3D.
	# Ignore collision objects owned by the desk/computer/chair assembly, but keep
	# walls, room geometry, and unrelated furniture as real line-of-sight blockers.
	var exclusions: Array[RID] = [player.get_rid()]
	var owning_body: Node = null
	if target.is_in_group("computer_interaction"):
		var desk_assembly := get_node_or_null("BedroomFurniture/Desk")
		var chair_assembly := get_node_or_null("BedroomFurniture/DeskChair")
		if desk_assembly != null:
			_append_collision_rids_recursive(desk_assembly, exclusions)
		if chair_assembly != null:
			_append_collision_rids_recursive(chair_assembly, exclusions)
	elif target.is_in_group("desk_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/Desk")
	elif target.is_in_group("bed_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/Bed")
	elif target.is_in_group("door_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/RearDoor/Hinge/DoorBody")
	elif target.is_in_group("wardrobe_interaction"):
		# The imported wardrobe has separate AnimatableBody3D colliders for
		# its moving leaves. Exclude the complete assembly, not only its root
		# (which is a Node3D and may not itself own a collision RID).
		var wardrobe_assembly := get_node_or_null("BedroomFurniture/Wardrobe")
		if wardrobe_assembly != null:
			_append_collision_rids_recursive(wardrobe_assembly, exclusions)
	elif target.is_in_group("bookshelf_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/Bookshelf")
	elif target.is_in_group("nightstand_interaction") or target.is_in_group("lamp_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/BedsideTableCollision")
	elif target.is_in_group("window_interaction") or target.is_in_group("curtain_interaction"):
		# Glass and moving cloth share the aperture. Ignore its wall supports
		# and the curtain body while retaining unrelated geometry blockers:
		# the cloth is a visual/physical curtain, not an occluder for its own control.
		for wall_path in [
			"Room/LeftWall",
			"Room/LeftWallFront",
			"Room/LeftWallSill",
			"Room/LeftWallHeader"
		]:
			var aperture_wall := get_node_or_null(wall_path) as CollisionObject3D
			if aperture_wall != null:
				exclusions.append(aperture_wall.get_rid())
		for curtain_body_path in [
			"BedroomFurniture/Curtains/NewRollerBlind/AnimatedCurtainCollision",
			"FallbackAnimatedCurtain/FallbackCurtainCollision"
		]:
			var curtain_body := get_node_or_null(curtain_body_path) as CollisionObject3D
			if curtain_body != null:
				exclusions.append(curtain_body.get_rid())
	if owning_body != null:
		# Imported furniture roots are often plain Node3D containers; recurse
		# uniformly so both root and nested collision bodies are excluded.
		_append_collision_rids_recursive(owning_body, exclusions)

	var blocker_query := PhysicsRayQueryParameters3D.create(origin, target_position)
	blocker_query.collide_with_areas = false
	blocker_query.collide_with_bodies = true
	blocker_query.collision_mask = 1
	blocker_query.exclude = exclusions
	var blocker_hit := get_world_3d().direct_space_state.intersect_ray(blocker_query)
	if blocker_hit.is_empty():
		return true
	var blocker_position: Vector3 = blocker_hit.get("position", target_position)
	var blocker_distance := origin.distance_to(blocker_position)
	var target_distance := origin.distance_to(target_position)
	# Allow only a tiny physics precision margin. A 10 cm tolerance could
	# incorrectly treat a wall edge or nearby furniture as if it were the target.
	return blocker_distance >= target_distance - 0.02


func _keep_door_locked() -> void:
	door_is_open = false
	if door_hinge != null and is_instance_valid(door_hinge):
		door_hinge.rotation = Vector3.ZERO

func _interact_with_locked_door() -> void:
	# The rear door stays locked, but the original keys recording is its
	# mechanical lock sound and plays whenever the player tries the handle.
	_play_room_sound("door_lock")
	_keep_door_locked()
	_show_interaction_text("房门", "门锁住了。把手被卡住，门没有打开。")


func _toggle_door() -> void:
	# Compatibility shim for old callers: the rear door is permanently locked.
	_keep_door_locked()

func _init_room_audio() -> void:
	# Keep the game's own master bus audible. Browser output still obeys the
	# device's media volume, but a muted/attenuated Godot Master bus must not
	# silently suppress every room sound.
	var master_bus_index := AudioServer.get_bus_index("Master")
	if master_bus_index >= 0:
		AudioServer.set_bus_mute(master_bus_index, false)
		AudioServer.set_bus_volume_db(master_bus_index, 0.0)

	var volume_by_name := {
		"ambient": -22.0,
		"footsteps_a": -10.0,
		"footsteps_b": -10.0,
		"wardrobe": -12.0,
		"door_lock": -14.0,
		"lamp_switch": -15.0,
		"clock": -24.0
	}
	for audio_name in ROOM_AUDIO_FILES:
		var audio_path: String = ROOM_AUDIO_FILES[audio_name]
		if not ResourceLoader.exists(audio_path):
			push_warning("Room audio asset is not imported yet: " + audio_path)
			continue
		var stream := load(audio_path) as AudioStream
		if stream == null:
			push_warning("Room audio asset could not be loaded: " + audio_path)
			continue
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = audio_name == "ambient"
		var player_audio := AudioStreamPlayer.new()
		player_audio.name = "RoomAudio_" + audio_name
		player_audio.stream = stream
		player_audio.volume_db = volume_by_name.get(audio_name, -10.0)
		player_audio.bus = "Master"
		player_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		player_audio.stream_paused = false
		add_child(player_audio)
		room_audio_players[audio_name] = player_audio
	room_sfx_cutoff_timer = Timer.new()
	room_sfx_cutoff_timer.name = "RoomSfxCutoffTimer"
	room_sfx_cutoff_timer.one_shot = true
	room_sfx_cutoff_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	room_sfx_cutoff_timer.timeout.connect(_stop_active_room_sfx)
	add_child(room_sfx_cutoff_timer)
	if OS.has_feature("web"):
		# Do not consume the browser's autoplay attempt during scene startup.
		room_audio_unlocked = false
	else:
		room_audio_unlocked = true
		call_deferred("_start_room_ambience")

func _unlock_room_audio_from_gesture(event: InputEvent) -> void:
	if room_audio_unlocked:
		return
	var is_user_gesture := false
	if event is InputEventScreenTouch:
		is_user_gesture = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		is_user_gesture = (event as InputEventMouseButton).pressed
	elif event is InputEventKey:
		var key_event := event as InputEventKey
		is_user_gesture = key_event.pressed and not key_event.echo
	if not is_user_gesture:
		return
	room_audio_unlocked = true
	_start_room_ambience()

func _start_room_ambience() -> void:
	if not is_inside_tree():
		return
	# Only the quiet room tone is continuous. The clock recording is a one-shot
	# inspection effect, not a second full-volume background loop.
	for loop_name in ["ambient"]:
		var loop_player: AudioStreamPlayer = room_audio_players.get(loop_name)
		if loop_player == null or not is_instance_valid(loop_player) or loop_player.stream == null:
			push_warning("Room loop could not start (" + loop_name + "): player or stream is missing.")
			continue
		loop_player.stream_paused = false
		if not loop_player.playing:
			loop_player.play()
		if not loop_player.playing:
			push_warning("Room loop did not enter the playing state: " + loop_name)

func _play_keyboard_tap() -> void:
	# The original source set contains no keyboard-tap recording. Keep this
	# compatibility callback silent rather than substituting a modified sound.
	pass

func _play_room_sound(audio_name: String) -> void:
	var audio_player: AudioStreamPlayer = room_audio_players.get(audio_name) as AudioStreamPlayer
	if audio_player == null or not is_instance_valid(audio_player):
		push_warning("Room sound player is unavailable: " + audio_name)
		return
	if audio_player.stream == null:
		push_warning("Room sound has no loaded stream: " + audio_name)
		return
	if not is_inside_tree():
		push_warning("Room sound requested while the world is outside the SceneTree: " + audio_name)
		return
	audio_player.stream_paused = false
	if audio_name != "ambient":
		# Keep foreground effects distinct: footsteps and an earlier interaction
		# sound must not continue underneath a new door/wardrobe/clock effect.
		_stop_footstep_clip()
		if room_sfx_cutoff_timer != null and is_instance_valid(room_sfx_cutoff_timer):
			room_sfx_cutoff_timer.stop()
		for active_name in room_audio_players:
			if active_name == "ambient":
				continue
			var active_player := room_audio_players.get(active_name) as AudioStreamPlayer
			if active_player != null and is_instance_valid(active_player):
				active_player.stop()
		active_room_sfx_name = audio_name
	audio_player.play()
	if audio_name != "ambient" and room_sfx_cutoff_timer != null and is_instance_valid(room_sfx_cutoff_timer):
		var maximum_duration := float(ROOM_SFX_MAX_DURATION.get(audio_name, 0.8))
		room_sfx_cutoff_timer.start(maximum_duration)
	if not audio_player.playing:
		push_warning("Room sound did not start playback: " + audio_name)


func _stop_active_room_sfx() -> void:
	if active_room_sfx_name.is_empty():
		return
	var active_player := room_audio_players.get(active_room_sfx_name) as AudioStreamPlayer
	if active_player != null and is_instance_valid(active_player):
		active_player.stop()
	active_room_sfx_name = ""

func _stop_room_sound(audio_name: String) -> void:
	var audio_player: AudioStreamPlayer = room_audio_players.get(audio_name)
	if audio_player == null:
		return
	audio_player.stop()

func _play_footstep() -> void:
	if not room_audio_unlocked and OS.has_feature("web"):
		return
	footstep_variant = (footstep_variant + 1) % 2
	var audio_key := "footsteps_a" if footstep_variant == 1 else "footsteps_b"
	var previous_key := "footsteps_b" if audio_key == "footsteps_a" else "footsteps_a"
	_stop_room_sound(previous_key)
	var footsteps_player := room_audio_players.get(audio_key) as AudioStreamPlayer
	if footsteps_player == null or not is_instance_valid(footsteps_player) or footsteps_player.stream == null:
		push_warning("Wooden footstep clip is unavailable: " + audio_key)
		return
	footsteps_player.stream_paused = false
	footsteps_player.play()

func _stop_footstep_clip() -> void:
	for audio_key in ["footsteps_a", "footsteps_b"]:
		_stop_room_sound(audio_key)

func _update_footstep_audio(delta: float) -> void:
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var should_play_footsteps := player.is_on_floor() and horizontal_speed >= 0.35 and not _is_modal_open() and not player_is_seated_at_computer
	if should_play_footsteps:
		footstep_timer = maxf(0.0, footstep_timer - delta)
		if footstep_timer <= 0.0:
			_play_footstep()
			var speed_ratio := clampf(horizontal_speed / maxf(walk_speed, 0.1), 0.0, 1.0)
			footstep_timer = lerpf(FOOTSTEP_INTERVAL_MAX, FOOTSTEP_INTERVAL_MIN, speed_ratio)
	else:
		footstep_timer = 0.0
		_stop_footstep_clip()

func _toggle_bedside_lamp() -> void:
	bedside_lamp_is_on = not bedside_lamp_is_on
	_play_room_sound("lamp_switch")
	if lamp_tween != null and lamp_tween.is_running():
		lamp_tween.kill()
	lamp_tween = create_tween()
	lamp_tween.set_trans(Tween.TRANS_SINE)
	lamp_tween.set_ease(Tween.EASE_IN_OUT)
	var target_energy := LAMP_ON_ENERGY if bedside_lamp_is_on else 0.0
	var target_glow := LAMP_GLOW_ON_ENERGY if bedside_lamp_is_on else 0.0
	lamp_tween.tween_property(bedside_lamp_light, "light_energy", target_energy, 0.22)
	lamp_tween.parallel().tween_property(lamp_shade_material, "emission_energy_multiplier", target_glow, 0.22)
	if imported_lamp_material != null:
		lamp_tween.parallel().tween_property(imported_lamp_material, "emission_energy_multiplier", target_glow, 0.22)
	_show_interaction_text("床头灯", "你" + ("打开" if bedside_lamp_is_on else "关闭") + "了床头灯。")
func _get_cjk_ui_font() -> Font:
	# The compact font is generated during CI/Web export and is intentionally
	# not committed. Native Android projects therefore need a platform fallback.
	if ResourceLoader.exists(CJK_UI_FONT_PATH):
		var embedded_font := load(CJK_UI_FONT_PATH) as Font
		if embedded_font != null:
			return embedded_font

	var fallback_font := SystemFont.new()
	fallback_font.font_names = PackedStringArray([
		"Noto Sans CJK SC",
		"Noto Sans SC",
		"Source Han Sans SC",
		"Noto Sans CJK JP",
		"Noto Sans JP",
		"Droid Sans Fallback",
		"sans-serif"
	])
	fallback_font.allow_system_fallback = true
	return fallback_font


func _build_ui_theme() -> void:
	interface_theme = Theme.new()
	interface_theme.default_font = _get_cjk_ui_font()
	interface_theme.default_font_size = 16


func _apply_ui_theme(control: Control) -> void:
	if control != null and interface_theme != null:
		control.theme = interface_theme


func _build_hud() -> void:
	_build_ui_theme()
	var layer := CanvasLayer.new()
	layer.name = "InteractionUI"
	add_child(layer)

	prompt_label = Label.new()
	prompt_label.anchor_left = 0.5
	prompt_label.anchor_right = 0.5
	prompt_label.anchor_top = 1.0
	prompt_label.anchor_bottom = 1.0
	prompt_label.offset_left = -180
	prompt_label.offset_right = 180
	prompt_label.offset_top = -104
	prompt_label.offset_bottom = -58
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.text = "对准物品后按 E 交互"
	prompt_label.visible = false
	prompt_label.modulate.a = 0.78
	prompt_label.add_theme_font_size_override("font_size", 22)
	prompt_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	_apply_ui_theme(prompt_label)
	layer.add_child(prompt_label)

	# Object descriptions use a quiet subtitle strip instead of a blocking modal.
	subtitle_panel = PanelContainer.new()
	subtitle_panel.name = "InteractionSubtitle"
	subtitle_panel.visible = false
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_ui_theme(subtitle_panel)
	var subtitle_style := StyleBoxFlat.new()
	# Keep this as plain on-screen text, not a second dialogue card.
	subtitle_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	subtitle_style.border_color = Color(0.0, 0.0, 0.0, 0.0)
	subtitle_style.set_border_width_all(0)
	subtitle_style.set_corner_radius_all(0)
	subtitle_style.content_margin_left = 0.0
	subtitle_style.content_margin_right = 0.0
	subtitle_style.content_margin_top = 0.0
	subtitle_style.content_margin_bottom = 0.0
	subtitle_panel.add_theme_stylebox_override("panel", subtitle_style)
	layer.add_child(subtitle_panel)

	var subtitle_column := VBoxContainer.new()
	subtitle_column.add_theme_constant_override("separation", 4)
	subtitle_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.add_child(subtitle_column)

	subtitle_heading = Label.new()
	subtitle_heading.add_theme_font_size_override("font_size", 13)
	subtitle_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_heading.add_theme_color_override("font_color", Color(0.84, 0.75, 0.61, 1.0))
	subtitle_heading.add_theme_color_override("font_outline_color", Color(0.008, 0.012, 0.017, 0.98))
	subtitle_heading.add_theme_constant_override("outline_size", 3)
	subtitle_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_column.add_child(subtitle_heading)

	subtitle_body = Label.new()
	subtitle_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_body.custom_minimum_size = Vector2(0.0, 54.0)
	subtitle_body.add_theme_font_size_override("font_size", 17 if not mobile_controls_active else 16)
	subtitle_body.add_theme_color_override("font_color", Color(0.96, 0.96, 0.93, 1.0))
	subtitle_body.add_theme_color_override("font_outline_color", Color(0.008, 0.012, 0.017, 0.98))
	subtitle_body.add_theme_constant_override("outline_size", 3)
	subtitle_body.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	subtitle_body.add_theme_constant_override("shadow_offset_x", 1)
	subtitle_body.add_theme_constant_override("shadow_offset_y", 2)
	subtitle_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_column.add_child(subtitle_body)

	_layout_interaction_text()
	get_viewport().size_changed.connect(_layout_interaction_text)

	# A small, persistent center reticle makes the raycast target direction explicit.
	crosshair_label = Label.new()
	crosshair_label.name = "CenterCrosshair"
	crosshair_label.text = "＋"
	crosshair_label.anchor_left = 0.5
	crosshair_label.anchor_right = 0.5
	crosshair_label.anchor_top = 0.5
	crosshair_label.anchor_bottom = 0.5
	crosshair_label.offset_left = -8.0
	crosshair_label.offset_top = -13.0
	crosshair_label.offset_right = 8.0
	crosshair_label.offset_bottom = 13.0
	crosshair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair_label.add_theme_font_size_override("font_size", 18)
	crosshair_label.add_theme_color_override("font_color", Color(0.94, 0.91, 0.82, 0.88))
	crosshair_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_ui_theme(crosshair_label)
	layer.add_child(crosshair_label)

func _show_interaction_text(heading_text: String, body_text: String, duration: float = -1.0) -> void:
	if subtitle_panel == null or not is_instance_valid(subtitle_panel):
		return
	subtitle_heading.text = heading_text
	subtitle_body.text = body_text
	subtitle_time_remaining = duration if duration > 0.0 else clampf(3.0 + float(body_text.length()) * 0.055, 4.0, 7.5)
	if subtitle_tween != null and subtitle_tween.is_running():
		subtitle_tween.kill()
	subtitle_panel.visible = true
	subtitle_panel.modulate.a = 0.0
	subtitle_tween = create_tween()
	subtitle_tween.set_trans(Tween.TRANS_CUBIC)
	subtitle_tween.set_ease(Tween.EASE_OUT)
	subtitle_tween.tween_property(subtitle_panel, "modulate:a", 1.0, 0.22)

func _hide_interaction_text() -> void:
	if subtitle_panel == null or not is_instance_valid(subtitle_panel) or not subtitle_panel.visible:
		return
	subtitle_time_remaining = 0.0
	if subtitle_tween != null and subtitle_tween.is_running():
		subtitle_tween.kill()
	subtitle_tween = create_tween()
	subtitle_tween.set_trans(Tween.TRANS_CUBIC)
	subtitle_tween.set_ease(Tween.EASE_IN)
	subtitle_tween.tween_property(subtitle_panel, "modulate:a", 0.0, 0.24)
	subtitle_tween.finished.connect(func() -> void:
		if is_instance_valid(subtitle_panel):
			subtitle_panel.visible = false
			subtitle_panel.modulate.a = 1.0
	)

func _layout_interaction_text() -> void:
	if subtitle_panel == null or not is_instance_valid(subtitle_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.y <= 0.0:
		return
	var panel_width := maxf(240.0, minf(760.0, viewport_size.x - 32.0))
	var panel_height := 112.0 if mobile_controls_active else 108.0
	subtitle_panel.anchor_left = 0.5
	subtitle_panel.anchor_right = 0.5
	subtitle_panel.offset_left = -panel_width * 0.5
	subtitle_panel.offset_right = panel_width * 0.5
	# Pin interaction text to the bottom safe band on both desktop and touch.
	# A fixed bottom anchor avoids the panel drifting toward the reticle on tall/mobile viewports.
	subtitle_panel.anchor_top = 1.0
	subtitle_panel.anchor_bottom = 1.0
	subtitle_panel.offset_top = -(panel_height + 30.0)
	subtitle_panel.offset_bottom = -30.0
func _show_wardrobe_panel() -> void:
	if wardrobe_is_open:
		_show_interaction_text("衣柜", "柜门打开了。里面没有衣物，只有一面朝向墙壁的旧照片。照片中的房间与你所在的房间一模一样。")
	else:
		_show_interaction_text("衣柜", "你把柜门合上了。木头表面留着几道新鲜的划痕，像是有人从里面用指甲抓出来的。")
func _setup_fallback_window_blind() -> void:
	# Keep a real window opening even when the uploaded frame cannot be loaded.
	# The fallback must move the legacy glass/frame onto the measured aperture;
	# leaving those nodes at their old furniture-space coordinates buries them
	# behind the differently-scaled room wall.
	var rear_wall := get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
	var sill := get_node_or_null("Room/LeftWallSill/Collision") as CollisionShape3D
	var header := get_node_or_null("Room/LeftWallHeader/Collision") as CollisionShape3D
	if rear_wall == null or sill == null or header == null:
		push_error("Fallback curtain could not measure the wall opening.")
		return
	var rear_shape := rear_wall.shape as BoxShape3D
	var sill_shape := sill.shape as BoxShape3D
	var header_shape := header.shape as BoxShape3D
	if rear_shape == null or sill_shape == null or header_shape == null:
		push_error("Fallback curtain requires BoxShape3D wall supports.")
		return
	var rear_scale := rear_wall.global_transform.basis.get_scale()
	var sill_scale := sill.global_transform.basis.get_scale()
	var header_scale := header.global_transform.basis.get_scale()
	var opening_near_z := sill.global_position.z - sill_shape.size.z * absf(sill_scale.z) * 0.5
	var opening_far_z := sill.global_position.z + sill_shape.size.z * absf(sill_scale.z) * 0.5
	var opening_bottom_y := sill.global_position.y + sill_shape.size.y * absf(sill_scale.y) * 0.5
	var opening_top_y := header.global_position.y - header_shape.size.y * absf(header_scale.y) * 0.5
	var opening_width := opening_far_z - opening_near_z
	var opening_height := opening_top_y - opening_bottom_y
	if opening_width <= 0.25 or opening_height <= 0.25:
		push_error("Fallback curtain measured an invalid wall opening.")
		return

	var wall_inner_face_x := rear_wall.global_position.x + rear_shape.size.x * absf(rear_scale.x) * 0.5
	var opening_center_y := (opening_bottom_y + opening_top_y) * 0.5
	var opening_center_z := (opening_near_z + opening_far_z) * 0.5
	var window_root := get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_glass := window_root.get_node_or_null("Glass") as MeshInstance3D if window_root != null else null
	var night_view := window_root.get_node_or_null("DistantNightView") as Node3D if window_root != null else null
	if window_glass != null:
		_apply_window_glass_material(window_glass)
	var legacy_frame := window_root.get_node_or_null("Frame") as MeshInstance3D if window_root != null else null

	# Refit the old frame and transparent layers in world space. BedroomFurniture
	# and Room deliberately have different X scales, so copying the old local
	# position is not sufficient to align the pane with the wall opening.
	if window_root != null and window_glass != null:
		window_root.global_rotation = Vector3(0.0, PI * 0.5, 0.0)
		var window_parent := window_root.get_parent() as Node3D
		if legacy_frame != null and legacy_frame.mesh != null and window_parent != null:
			var frame_bounds := legacy_frame.get_aabb()
			var parent_scale := window_parent.global_transform.basis.get_scale()
			if frame_bounds.size.x > 0.001 and frame_bounds.size.y > 0.001:
				window_root.scale.x = opening_width / maxf(frame_bounds.size.x * absf(parent_scale.z), 0.0001)
				window_root.scale.y = opening_height / maxf(frame_bounds.size.y * absf(parent_scale.y), 0.0001)
		var glass_offset_world := 0.055 * window_root.global_transform.basis.z.length()
		window_root.global_position = Vector3(
			wall_inner_face_x - glass_offset_world,
			opening_center_y,
			opening_center_z
		)
		var glass_bounds := window_glass.get_aabb()
		var glass_world_width := glass_bounds.size.x * window_glass.global_transform.basis.x.length()
		var glass_world_height := glass_bounds.size.y * window_glass.global_transform.basis.y.length()
		if glass_world_width > 0.001 and glass_world_height > 0.001:
			window_glass.scale.x *= opening_width * 1.02 / glass_world_width
			window_glass.scale.y *= opening_height * 1.02 / glass_world_height
		window_glass.visible = true

		var night_sky := night_view.get_node_or_null("Sky") as MeshInstance3D if night_view != null else null
		if night_sky != null and night_sky.mesh != null:
			var sky_bounds := night_sky.get_aabb()
			var sky_world_width := sky_bounds.size.x * night_sky.global_transform.basis.x.length()
			var sky_world_height := sky_bounds.size.y * night_sky.global_transform.basis.y.length()
			if sky_world_width > 0.001 and sky_world_height > 0.001:
				night_view.scale.x *= opening_width * 1.02 / sky_world_width
				night_view.scale.y *= opening_height * 1.02 / sky_world_height
			night_view.visible = true
		if legacy_frame != null:
			legacy_frame.visible = false
		var previous_fallback_frame := get_node_or_null("FallbackClearWindowFrameAssembly")
		if previous_fallback_frame != null:
			previous_fallback_frame.queue_free()
		var fallback_frame_depth := 0.06
		var fallback_frame_material := _make_window_pbr_material(
			"res://Wood036_2K-JPG_Color.jpg",
			"res://Wood036_2K-JPG_NormalGL.jpg",
			"res://Wood036_2K-JPG_Roughness.jpg",
			Color(0.86, 0.72, 0.56, 1.0),
			Vector3(2.0, 2.0, 1.0),
			0.84,
			0.48
		)
		var fallback_frame_root := Node3D.new()
		fallback_frame_root.name = "FallbackClearWindowFrameAssembly"
		add_child(fallback_frame_root)
		fallback_frame_root.global_transform = Transform3D(
			Basis.from_euler(Vector3(0.0, PI * 0.5, 0.0)),
			Vector3(wall_inner_face_x + fallback_frame_depth * 0.5, opening_center_y, opening_center_z)
		)
		if not _populate_clear_window_frame_rails(
			fallback_frame_root, opening_width, opening_height, fallback_frame_depth, fallback_frame_material
		):
			fallback_frame_root.queue_free()
			push_error("Could not create the fallback open timber window frame.")
		var preserved_window_layers: Array = []
		preserved_window_layers.append(window_glass)
		if night_view != null:
			preserved_window_layers.append(night_view)
		_set_mesh_visibility_recursive_except_many(window_root, false, preserved_window_layers)

	# The fallback fabric is deliberately on the room side of the plaster face,
	# not at the old Curtains node position (which is behind the wall).
	var curtain_root := Node3D.new()
	curtain_root.name = "FallbackAnimatedCurtain"
	add_child(curtain_root)
	curtain_root.global_position = Vector3(
		wall_inner_face_x + 0.065,
		opening_center_y,
		opening_center_z
	)
	curtain_root.global_rotation = Vector3(0.0, PI * 0.5, 0.0)

	var fabric := _make_fabric086_curtain_material(Color(0.24, 0.25, 0.28, 1.0))
	if fabric == null:
		return
	var pleat_material := StandardMaterial3D.new()
	pleat_material.albedo_color = Color(0.045, 0.05, 0.06, 1.0)
	pleat_material.roughness = 0.96
	var fallback_hem_material := fabric.duplicate() as StandardMaterial3D
	fallback_hem_material.resource_name = "NULL_ROOM_Fabric086_FallbackHem"
	fallback_hem_material.albedo_color = Color(0.27, 0.28, 0.31, 1.0)

	var roller := MeshInstance3D.new()
	roller.name = "CurtainRoller"
	var roller_mesh := CylinderMesh.new()
	roller_mesh.top_radius = 0.035
	roller_mesh.bottom_radius = 0.035
	roller_mesh.height = opening_width * 0.94
	roller.mesh = roller_mesh
	roller.rotation.z = PI * 0.5
	roller.position.y = opening_height * 0.46
	roller.material_override = pleat_material
	curtain_root.add_child(roller)

	var cloth := MeshInstance3D.new()
	cloth.name = "FallbackCurtainCloth"
	var cloth_width := opening_width * 0.94
	var cloth_height := opening_height * 0.94
	var cloth_mesh := _build_pleated_curtain_mesh(cloth_width, cloth_height, 0.048, 16)
	cloth.mesh = cloth_mesh
	cloth.material_override = fabric
	cloth.set_meta("uses_fabric086_pbr", true)
	cloth.set_meta("has_analytic_normals_and_tangents", true)
	cloth.set_meta("curtain_fold_count", 16)
	cloth.visible = true
	curtain_root.add_child(cloth)
	var hem := MeshInstance3D.new()
	hem.name = "FallbackCurtainHem"
	var hem_mesh := BoxMesh.new()
	hem_mesh.size = Vector3(cloth_width * 0.98, 0.028, 0.035)
	hem.mesh = hem_mesh
	hem.position.y = -cloth_height * 0.48
	hem.material_override = fallback_hem_material
	cloth.add_child(hem)

	var fallback_blind_body := StaticBody3D.new()
	fallback_blind_body.name = "FallbackCurtainCollision"
	fallback_blind_body.collision_layer = 0
	fallback_blind_body.collision_mask = 0
	curtain_root.add_child(fallback_blind_body)
	var fallback_blind_collision := CollisionShape3D.new()
	fallback_blind_collision.name = "CurtainClothCollider"
	var fallback_blind_box := BoxShape3D.new()
	fallback_blind_box.size = Vector3(cloth_width * 0.94, cloth_height * 0.94, 0.055)
	fallback_blind_collision.shape = fallback_blind_box
	fallback_blind_collision.position = cloth.position
	fallback_blind_body.add_child(fallback_blind_collision)
	window_blind_collision = fallback_blind_collision
	window_blind_collision_full_height = fallback_blind_box.size.y

	# Remove every old static curtain part (folds, hems, rod and ties too), not
	# just the two large cloth panels. Otherwise those pieces can remain buried
	# in the plaster and form a second, immovable curtain silhouette.
	var old_curtains := get_node_or_null("BedroomFurniture/Curtains")
	if old_curtains != null:
		for old_mesh_node in old_curtains.find_children("*", "MeshInstance3D", true, false):
			var old_mesh := old_mesh_node as MeshInstance3D
			if old_mesh != null:
				old_mesh.visible = false

	# Fallback mode uses the same two independent interaction targets.
	var window_area := get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	_configure_window_glass_interaction_area(
		window_area,
		window_glass,
		opening_width,
		opening_height,
		Vector3(0.0, PI * 0.5, 0.0)
	)
	curtain_interaction_area = _create_curtain_interaction_area(
		curtain_root,
		cloth,
		cloth_width,
		cloth_height,
		0.16
	)

	window_blind_mesh = cloth
	window_blind_lowered_position = Vector3.ZERO
	window_blind_raised_position = Vector3(0.0, opening_height * 0.46, 0.0)
	print("Fallback animated curtain placed in front of the wall opening: plane X=%.3f, glass plane X=%.3f, opening=%s." % [
		curtain_root.global_position.x,
		window_glass.global_position.x if window_glass != null else -999.0,
		Vector2(opening_width, opening_height)
	])

func _toggle_window_blind() -> void:
	if window_blind_mesh == null or not is_instance_valid(window_blind_mesh):
		_setup_fallback_window_blind()
	if window_blind_mesh == null or not is_instance_valid(window_blind_mesh):
		_show_interaction_text("窗帘", "窗帘的拉绳卡住了。")
		return
	window_blind_toggle_count += 1
	window_blind_is_raised = not window_blind_is_raised
	# The glass must not overlap the fabric while the cloth moves. It becomes
	# ray-pickable only after the cloth has fully reached its raised position.
	if window_glass_interaction_area != null and is_instance_valid(window_glass_interaction_area):
		window_glass_interaction_area.monitoring = false
		window_glass_interaction_area.monitorable = false
	if window_blind_tween != null and is_instance_valid(window_blind_tween):
		window_blind_tween.kill()
	window_blind_tween = create_tween()
	window_blind_tween.set_parallel(true)
	window_blind_tween.set_trans(Tween.TRANS_CUBIC)
	window_blind_tween.set_ease(Tween.EASE_IN_OUT)
	var target_position := window_blind_raised_position if window_blind_is_raised else window_blind_lowered_position
	var target_scale_y := 0.07 if window_blind_is_raised else 1.0
	window_blind_tween.tween_property(window_blind_mesh, "position", target_position, 0.82)
	window_blind_tween.tween_property(window_blind_mesh, "scale:y", target_scale_y, 0.82)
	if curtain_interaction_area != null and is_instance_valid(curtain_interaction_area):
		window_blind_tween.tween_property(curtain_interaction_area, "position", target_position, 0.82)
		var interaction_collision := curtain_interaction_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var current_interaction_box := interaction_collision.shape as BoxShape3D if interaction_collision != null else null
		if current_interaction_box != null:
			# Tween a minimum-size hotspot at the roller instead of shrinking the
			# Area transform to 7% with the cloth. The glass target is kept below
			# this strip so both controls remain independently touchable.
			var full_hitbox_height := float(curtain_interaction_area.get_meta(
				"full_cloth_hitbox_height",
				current_interaction_box.size.y
			))
			var target_hitbox_height := full_hitbox_height
			if window_blind_is_raised:
				var hitbox_world_scale_y := interaction_collision.global_transform.basis.y.length()
				target_hitbox_height = maxf(
					full_hitbox_height * target_scale_y,
					CURTAIN_RAISED_HOTSPOT_HEIGHT / maxf(hitbox_world_scale_y, 0.0001)
				)
			var animated_interaction_box := current_interaction_box.duplicate() as BoxShape3D
			interaction_collision.shape = animated_interaction_box
			window_blind_tween.tween_property(animated_interaction_box, "size:y", target_hitbox_height, 0.82)
	if window_blind_collision != null and is_instance_valid(window_blind_collision) and window_blind_collision.shape is BoxShape3D:
		var collider_box := window_blind_collision.shape as BoxShape3D
		window_blind_tween.tween_property(collider_box, "size:y", window_blind_collision_full_height * target_scale_y, 0.82)
		window_blind_tween.tween_property(window_blind_collision, "position:y", target_position.y, 0.82)
	window_blind_tween.finished.connect(_sync_window_glass_interaction_availability, CONNECT_ONE_SHOT)
	_show_interaction_text("窗帘", "你把窗帘拉了起来。" if window_blind_is_raised else "你把窗帘放了下来。")


func _toggle_wardrobe_interaction() -> void:
	wardrobe_is_open = not wardrobe_is_open
	# Keep the shared save flag in sync, but let the 3D world own the actual
	# door state and animation rather than delegating them to the legacy game.
	_set_legacy_wardrobe_state(wardrobe_is_open)
	_play_room_sound("wardrobe")
	_set_wardrobe_visual_state(wardrobe_is_open, true)
	_show_wardrobe_panel()

func _is_modal_open() -> bool:
	# Only the dedicated computer desktop is modal. Object descriptions no longer block play.
	return computer_panel != null and computer_panel.visible
func _start_clock_chapter_event() -> void:
	if clock_event_active:
		return
	clock_event_active = true
	clock_event_page = 0
	_show_interaction_text("墙上时钟", "你走近墙上的时钟。它仍停在 11:10。你把耳朵凑近，听见里面传来极轻的滴答声。", 4.0)
	await get_tree().create_timer(4.0).timeout
	if not is_inside_tree():
		return

	_show_interaction_text("墙上时钟", "秒针突然倒退。房间里的声音逐渐消失，钟面深处似乎有什么东西正在苏醒。", 5.2)
	await _play_clock_mechanism_sequence()
	if not is_inside_tree():
		return
	clock_event_page = 1

	var pages := [
		"秒针动了。它没有向前，而是倒退了一格。紧接着，分针也轻轻颤了一下。房间里的环境声在那一瞬间全部消失。",
		"钟面玻璃上浮起一层薄雾。雾气从内侧扩散，像是有人站在钟壳里面呼吸。你伸手擦拭，雾气却没有消失。",
		"雾气中慢慢显出一行字：“你记得自己是什么时候醒来的吗？”你还没来得及看清最后一个字，时钟突然响了一声。",
		"声音很轻，却像是从房间每个角落同时传来。再看时，钟面恢复原样，时间仍是 11:10。只有秒针开始缓慢移动。"
	]
	for page_text in pages:
		var page_duration := clampf(3.8 + float(page_text.length()) * 0.052, 4.8, 7.0)
		_show_interaction_text("墙上时钟", page_text, page_duration)
		await get_tree().create_timer(page_duration + 0.2).timeout
		if not is_inside_tree():
			return

	clock_event_page = pages.size() + 1
	clock_event_active = false
	clock_event_completed = true
	_set_legacy_clock_event_seen()
	_show_interaction_text("墙上时钟", "你退后一步。秒针仍在走动，时针却像被钉在 11:10。你忽然意识到，时间并没有停下，只是某个时刻一直没有过去。", 7.0)
	_play_room_sound("ambient")
func _set_legacy_clock_event_seen() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){try{var api=window.parent&&window.parent.NULLROOM_LEGACY_STORY;if(api&&api.setClockChapterEventSeen)api.setClockChapterEventSeen();}catch(e){}})()")

func _play_clock_mechanism_sequence() -> void:
	# The clock anomaly briefly suppresses room ambience until the event resolves.
	_stop_room_sound("ambient")
	# 先让秒针倒退，再让分针和时针出现迟滞，最后急速追赶并定格。
	var camera_start := view_camera.position
	var camera_fov := view_camera.fov
	var light_energy := bedside_lamp_light.light_energy
	var first := create_tween()
	first.set_trans(Tween.TRANS_SINE)
	first.set_ease(Tween.EASE_IN_OUT)
	first.tween_property(view_camera, "fov", maxf(48.0, camera_fov - 10.0), 1.25)
	first.parallel().tween_property(view_camera, "position:z", camera_start.z - 0.10, 1.25)
	first.tween_property(clock_second_hand, "rotation_degrees:y", clock_second_base_degrees - 6.0, 0.42)
	first.tween_property(clock_second_hand, "rotation_degrees:y", clock_second_base_degrees + 18.0, 0.18)
	first.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", clock_minute_base_degrees + 4.0, 0.55)
	await first.finished

	var stutter := create_tween()
	stutter.tween_property(clock_second_hand, "rotation_degrees:y", clock_second_base_degrees - 24.0, 0.24)
	stutter.tween_property(clock_second_hand, "rotation_degrees:y", clock_second_base_degrees + 118.0, 0.34)
	stutter.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", clock_minute_base_degrees + 32.0, 0.75)
	stutter.tween_property(clock_second_hand, "rotation_degrees:y", clock_second_base_degrees + 310.0, 0.38)
	stutter.parallel().tween_property(clock_hour_hand, "rotation_degrees:y", clock_hour_base_degrees + 3.0, 0.82)
	await stutter.finished

	var surge := create_tween()
	surge.set_trans(Tween.TRANS_CUBIC)
	surge.set_ease(Tween.EASE_IN)
	surge.tween_property(clock_second_hand, "rotation_degrees:y", clock_second_base_degrees + 1080.0, 1.55)
	surge.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", clock_minute_base_degrees + 360.0, 1.55)
	surge.parallel().tween_property(clock_hour_hand, "rotation_degrees:y", clock_hour_base_degrees + 360.0, 1.55)
	surge.parallel().tween_property(bedside_lamp_light, "light_energy", light_energy * 0.18, 0.45)
	await surge.finished

	var snap := create_tween()
	snap.set_trans(Tween.TRANS_BACK)
	snap.set_ease(Tween.EASE_OUT)
	snap.tween_property(clock_second_hand, "rotation_degrees:y", clock_second_base_degrees, 0.24)
	snap.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", clock_minute_base_degrees, 0.32)
	snap.parallel().tween_property(clock_hour_hand, "rotation_degrees:y", clock_hour_base_degrees, 0.36)
	snap.parallel().tween_property(bedside_lamp_light, "light_energy", light_energy, 0.55)
	snap.parallel().tween_property(view_camera, "fov", camera_fov, 0.65)
	snap.parallel().tween_property(view_camera, "position", camera_start, 0.65)
	await snap.finished
	await get_tree().create_timer(0.45).timeout
	# 之后由 _process 驱动秒针，恢复持续的一秒一格。

func _set_computer_seat_phase(next_phase: String) -> void:
	computer_seat_phase = next_phase
	if computer_seat_phase_history.is_empty() or computer_seat_phase_history.back() != next_phase:
		computer_seat_phase_history.append(next_phase)
	while computer_seat_phase_history.size() > 12:
		computer_seat_phase_history.pop_front()


func _sit_at_computer_chair() -> void:
	if computer_transition_active:
		return
	if player_is_seated_at_computer:
		computer_requested.emit()
		return

	computer_chair = get_node_or_null("BedroomFurniture/ComputerChairMotionRoot/DeskChair") as Node3D
	var seat := computer_chair.get_node_or_null("Seat") as Marker3D if computer_chair != null else null
	if computer_chair == null or seat == null or not bool(seat.get_meta("non_visual_seat_anchor", false)):
		# The old renderable seat mesh is deliberately replaced with a Marker3D.
		# Do not fall back to a MeshInstance check or the chair can never enter its sit animation.
		computer_requested.emit()
		return

	computer_transition_active = true
	computer_seat_phase_history.clear()
	touch_move = Vector2.ZERO
	_reset_virtual_joystick()
	pre_computer_seat_position = player.global_position
	pre_computer_seat_rotation = player.global_rotation
	pre_computer_seat_head_position = head.position
	pre_computer_seat_pitch = pitch

	# Pull one shared transform: the chair body, four collision legs and the
	# split imported mesh cannot drift apart because they have separate parents.
	if computer_chair_motion_root != null and is_instance_valid(computer_chair_motion_root) and not computer_chair_is_pulled:
		_set_computer_seat_phase("pulling_chair")
		computer_chair_motion_active = true
		computer_transition_tween = create_tween()
		computer_transition_tween.tween_property(
			computer_chair_motion_root,
			"global_position",
			computer_chair_pulled_position,
			COMPUTER_CHAIR_PULL_SECONDS
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		computer_transition_tween.finished.connect(func():
			if not computer_transition_active:
				return
			computer_chair_is_pulled = true
			computer_chair_motion_active = false
			computer_transition_tween = null
			_set_computer_seat_phase("sitting")
			_animate_player_into_computer_chair()
		)
	else:
		computer_chair_is_pulled = true
		_set_computer_seat_phase("sitting")
		_animate_player_into_computer_chair()


func _animate_player_into_computer_chair() -> void:
	if not computer_transition_active:
		return
	var chair := computer_chair
	var seat := chair.get_node_or_null("Seat") as Marker3D if chair != null else null
	var seat_collision := chair.get_node_or_null("SeatCollision") as CollisionShape3D if chair != null else null
	if (
		chair == null
		or seat == null
		or not bool(seat.get_meta("non_visual_seat_anchor", false))
		or seat_collision == null
		or not (seat_collision.shape is BoxShape3D)
	):
		computer_transition_active = false
		computer_requested.emit()
		return

	# The marker is at the cushion centre; derive the sitting height from the
	# real fitted seat collider, not from the removed render-only placeholder.
	var seat_collision_box := seat_collision.shape as BoxShape3D
	var seat_collision_scale_y := absf(seat_collision.global_transform.basis.get_scale().y)
	var seat_top := seat_collision.global_position.y + seat_collision_box.size.y * 0.5 * seat_collision_scale_y
	var capsule := player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var capsule_half_height := 0.85
	if capsule != null and capsule.shape is CapsuleShape3D:
		capsule_half_height = (capsule.shape as CapsuleShape3D).height * 0.5
	var seated_position := chair.global_position
	seated_position.y = seat_top + capsule_half_height
	# Face the actual monitor rather than inheriting a possibly misaligned chair
	# export rotation. This gives the camera a deliberate second stage after pull-out.
	var seated_yaw := chair.global_rotation.y
	var screen_target := get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Node3D
	if screen_target != null:
		var screen_direction := screen_target.global_position - seated_position
		if Vector2(screen_direction.x, screen_direction.z).length() > 0.05:
			seated_yaw = atan2(-screen_direction.x, -screen_direction.z)

	computer_transition_tween = create_tween().set_parallel(true)
	var sit_tween := computer_transition_tween
	sit_tween.tween_property(player, "global_position", seated_position, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	sit_tween.tween_property(player, "global_rotation:y", seated_yaw, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	sit_tween.tween_property(head, "position:y", COMPUTER_SEATED_HEAD_Y, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	sit_tween.tween_property(head, "position:z", pre_computer_seat_head_position.z - 0.035, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	sit_tween.tween_property(head, "rotation:x", pre_computer_seat_pitch - deg_to_rad(2.5), COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	sit_tween.finished.connect(func():
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = true
		computer_seated_position = player.global_position
		computer_seated_rotation = player.global_rotation
		computer_seated_head_position = head.position
		computer_seated_pitch = pitch
		computer_seat_pose_valid = true
		_set_computer_seat_phase("seated")
		computer_transition_active = false
		computer_transition_tween = null
		computer_requested.emit()
	)


func _stand_from_computer_chair() -> void:
	if not player_is_seated_at_computer:
		return
	# Complete the stand-up first. The chair must stay extended until the
	# player/camera have returned to their normal standing pose.
	if computer_transition_tween != null and is_instance_valid(computer_transition_tween):
		computer_transition_tween.kill()
	computer_transition_tween = null
	computer_transition_active = true
	_set_computer_seat_phase("standing")
	computer_transition_tween = create_tween().set_parallel(true)
	var stand_tween := computer_transition_tween
	stand_tween.tween_property(player, "global_position", pre_computer_seat_position, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stand_tween.tween_property(player, "global_rotation", pre_computer_seat_rotation, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stand_tween.tween_property(head, "position", pre_computer_seat_head_position, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stand_tween.tween_property(head, "rotation:x", pre_computer_seat_pitch, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stand_tween.finished.connect(func():
		pitch = pre_computer_seat_pitch
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = false
		_set_computer_seat_phase("stowing_chair")
		computer_transition_tween = null
		_animate_computer_chair_back_under_desk()
	)


func _animate_computer_chair_back_under_desk() -> void:
	if computer_chair == null or not is_instance_valid(computer_chair):
		computer_chair_is_pulled = false
		computer_chair_motion_active = false
		_set_computer_seat_phase("idle")
		computer_transition_active = false
		computer_transition_tween = null
		return

	computer_chair_motion_active = true
	if computer_chair_motion_root == null or not is_instance_valid(computer_chair_motion_root):
		computer_chair_motion_active = false
		computer_transition_active = false
		_set_computer_seat_phase("idle")
		return
	computer_transition_tween = create_tween()
	var return_tween := computer_transition_tween
	return_tween.tween_property(
		computer_chair_motion_root,
		"global_position",
		computer_chair_stowed_position,
		COMPUTER_CHAIR_RETURN_SECONDS
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	return_tween.finished.connect(func():
		computer_chair_is_pulled = false
		computer_chair_motion_active = false
		_set_computer_seat_phase("idle")
		computer_transition_active = false
		computer_transition_tween = null
		if not mobile_controls_active and not _is_modal_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)


func _restore_computer_chair_pulled_pose() -> void:
	if computer_chair_motion_root != null and is_instance_valid(computer_chair_motion_root):
		computer_chair_motion_root.global_position = computer_chair_pulled_position
	computer_chair_is_pulled = true
	computer_chair_motion_active = false
	_set_computer_seat_phase("seated")

func _open_computer_terminal() -> void:
	_hide_interaction_text()
	if computer_panel != null:
		computer_panel.visible = true
		_set_computer_screen_power(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	var layer := get_node_or_null("InteractionUI") as CanvasLayer
	if layer == null:
		push_warning("Computer terminal could not open because InteractionUI is missing.")
		return

	var viewport_size := get_viewport().get_visible_rect().size
	var compact_layout := viewport_size.x < 560.0 or viewport_size.y < 420.0
	var title_font_size := 14 if compact_layout else 17
	var body_font_size := 13 if compact_layout else 15
	var page_spacing := 10 if compact_layout else 14

	computer_panel = PanelContainer.new()
	computer_panel.name = "ComputerTerminal"
	_apply_ui_theme(computer_panel)
	computer_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	computer_panel.offset_left = 18.0
	computer_panel.offset_top = 18.0
	computer_panel.offset_right = -18.0
	computer_panel.offset_bottom = -18.0
	computer_panel.visible = true
	computer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_computer_screen_power(true)

	var desktop_style := StyleBoxFlat.new()
	desktop_style.bg_color = Color(0.025, 0.045, 0.058, 0.98)
	desktop_style.border_color = Color(0.24, 0.48, 0.53, 0.95)
	desktop_style.set_border_width_all(2)
	desktop_style.set_corner_radius_all(8)
	desktop_style.content_margin_left = 14.0 if compact_layout else 22.0
	desktop_style.content_margin_right = 14.0 if compact_layout else 22.0
	desktop_style.content_margin_top = 12.0 if compact_layout else 18.0
	desktop_style.content_margin_bottom = 12.0 if compact_layout else 18.0
	computer_panel.add_theme_stylebox_override("panel", desktop_style)
	layer.add_child(computer_panel)

	var desktop := VBoxContainer.new()
	desktop.add_theme_constant_override("separation", page_spacing)
	computer_panel.add_child(desktop)

	var title_bar := HBoxContainer.new()
	title_bar.add_theme_constant_override("separation", 8)
	desktop.add_child(title_bar)

	var system_mark := Label.new()
	system_mark.text = "NR"
	system_mark.add_theme_font_size_override("font_size", 19 if not compact_layout else 16)
	system_mark.add_theme_color_override("font_color", Color(0.42, 0.86, 0.88))
	title_bar.add_child(system_mark)

	var heading := Label.new()
	heading.text = "NULL ROOM  /  PERSONAL COMPUTER"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("font_size", title_font_size)
	heading.add_theme_color_override("font_color", Color(0.88, 0.93, 0.91))
	title_bar.add_child(heading)

	var power_state := Label.new()
	power_state.text = "● ONLINE"
	power_state.add_theme_font_size_override("font_size", 11 if compact_layout else 13)
	power_state.add_theme_color_override("font_color", Color(0.45, 0.86, 0.65))
	title_bar.add_child(power_state)

	desktop.add_child(HSeparator.new())

	var tabs := TabContainer.new()
	tabs.name = "ComputerDesktopTabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.tab_changed.connect(_on_computer_tab_changed)
	tabs.add_theme_font_size_override("font_size", 12 if compact_layout else 14)
	desktop.add_child(tabs)

	var home_page := VBoxContainer.new()
	home_page.name = "HomeTab"
	home_page.add_theme_constant_override("separation", page_spacing)
	tabs.add_child(home_page)
	tabs.set_tab_title(tabs.get_tab_count() - 1, "桌面")

	var welcome := Label.new()
	welcome.text = "欢迎回来。"
	welcome.add_theme_font_size_override("font_size", 23 if not compact_layout else 19)
	welcome.add_theme_color_override("font_color", Color(0.91, 0.95, 0.92))
	home_page.add_child(welcome)

	var home_description := Label.new()
	home_description.text = "NULL ROOM 工作站  /  本地应用程序"
	home_description.add_theme_font_size_override("font_size", body_font_size)
	home_description.add_theme_color_override("font_color", Color(0.58, 0.72, 0.73))
	home_page.add_child(home_description)

	var recent_card := PanelContainer.new()
	recent_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var recent_style := StyleBoxFlat.new()
	recent_style.bg_color = Color(0.055, 0.09, 0.105, 0.98)
	recent_style.border_color = Color(0.16, 0.32, 0.36, 0.9)
	recent_style.set_border_width_all(1)
	recent_style.set_corner_radius_all(7)
	recent_style.content_margin_left = 14.0
	recent_style.content_margin_right = 14.0
	recent_style.content_margin_top = 12.0
	recent_style.content_margin_bottom = 12.0
	recent_card.add_theme_stylebox_override("panel", recent_style)
	home_page.add_child(recent_card)

	var recent_content := VBoxContainer.new()
	recent_content.add_theme_constant_override("separation", 9)
	recent_card.add_child(recent_content)

	var recent_heading := Label.new()
	recent_heading.text = "最近使用"
	recent_heading.add_theme_font_size_override("font_size", 12)
	recent_heading.add_theme_color_override("font_color", Color(0.48, 0.72, 0.75))
	recent_content.add_child(recent_heading)

	var recent_game_title := Label.new()
	recent_game_title.text = "DARK RUINS"
	recent_game_title.add_theme_font_size_override("font_size", 21 if not compact_layout else 18)
	recent_game_title.add_theme_color_override("font_color", Color(0.9, 0.86, 0.75))
	recent_content.add_child(recent_game_title)

	var recent_game_details := Label.new()
	recent_game_details.text = "NULL ROOM 游戏库中的主游戏。保存进度由原游戏统一管理。"
	recent_game_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recent_game_details.add_theme_font_size_override("font_size", body_font_size)
	recent_game_details.add_theme_color_override("font_color", Color(0.78, 0.84, 0.82))
	recent_content.add_child(recent_game_details)

	var open_library_button := Button.new()
	open_library_button.name = "OpenLibraryButton"
	open_library_button.text = "打开游戏库"
	open_library_button.custom_minimum_size = Vector2(0, 42)
	recent_content.add_child(open_library_button)
	open_library_button.pressed.connect(func() -> void:
		tabs.current_tab = 1
	)

	var library_page := VBoxContainer.new()
	library_page.name = "LibraryTab"
	library_page.add_theme_constant_override("separation", page_spacing)
	tabs.add_child(library_page)
	tabs.set_tab_title(tabs.get_tab_count() - 1, "游戏库")

	var library_heading := Label.new()
	library_heading.text = "游戏库"
	library_heading.add_theme_font_size_override("font_size", 22 if not compact_layout else 19)
	library_heading.add_theme_color_override("font_color", Color(0.91, 0.95, 0.92))
	library_page.add_child(library_heading)

	var game_card := PanelContainer.new()
	game_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.065, 0.105, 0.12, 0.98)
	card_style.border_color = Color(0.16, 0.32, 0.36, 0.9)
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 16.0
	card_style.content_margin_right = 16.0
	card_style.content_margin_top = 14.0
	card_style.content_margin_bottom = 14.0
	game_card.add_theme_stylebox_override("panel", card_style)
	library_page.add_child(game_card)

	var game_info := VBoxContainer.new()
	game_info.add_theme_constant_override("separation", 9)
	game_card.add_child(game_info)

	var game_title := Label.new()
	game_title.text = "DARK RUINS"
	game_title.add_theme_font_size_override("font_size", 23 if not compact_layout else 20)
	game_title.add_theme_color_override("font_color", Color(0.9, 0.86, 0.75))
	game_info.add_child(game_title)

	var status := Label.new()
	status.text = "已安装  ·  NULL ROOM 游戏库"
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color(0.62, 0.75, 0.74))
	game_info.add_child(status)

	var details := Label.new()
	details.text = "从这台电脑启动游戏。运行期间，卧室会暂时切换到游戏画面；返回时会保留当前电脑桌面和坐姿。"
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_theme_font_size_override("font_size", body_font_size)
	details.add_theme_color_override("font_color", Color(0.78, 0.84, 0.82))
	game_info.add_child(details)

	var bridge_enabled := _is_web_game_bridge_enabled()
	var bridge_status := Label.new()
	if bridge_enabled:
		bridge_status.text = "连接状态：游戏窗口桥接已连接。"
	elif OS.has_feature("web"):
		bridge_status.text = "连接状态：3D 房间尚未完成加载，请稍后重试。"
	else:
		bridge_status.text = "连接状态：当前运行环境不支持网页游戏窗口切换。"
	bridge_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bridge_status.add_theme_font_size_override("font_size", 12)
	bridge_status.add_theme_color_override("font_color", Color(0.72, 0.78, 0.76))
	game_info.add_child(bridge_status)

	var start_button := Button.new()
	start_button.name = "LaunchDarkRuinsButton"
	start_button.text = "启动 DARK RUINS" if bridge_enabled else "游戏入口暂不可用"
	start_button.disabled = not bridge_enabled
	start_button.custom_minimum_size = Vector2(0, 46)
	game_info.add_child(start_button)
	computer_launch_button = start_button
	start_button.pressed.connect(_play_keyboard_tap)
	start_button.pressed.connect(_start_legacy_game)

	var settings_page := VBoxContainer.new()
	settings_page.name = "SettingsTab"
	settings_page.add_theme_constant_override("separation", page_spacing)
	tabs.add_child(settings_page)
	tabs.set_tab_title(tabs.get_tab_count() - 1, "设置")

	var settings_heading := Label.new()
	settings_heading.text = "系统设置"
	settings_heading.add_theme_font_size_override("font_size", 22 if not compact_layout else 19)
	settings_heading.add_theme_color_override("font_color", Color(0.91, 0.95, 0.92))
	settings_page.add_child(settings_heading)

	var settings_description := Label.new()
	settings_description.text = "这里的选项只影响 DARK RUINS 游戏内的移动控制，不会改变卧室中的行走方式。"
	settings_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_description.add_theme_font_size_override("font_size", body_font_size)
	settings_description.add_theme_color_override("font_color", Color(0.72, 0.80, 0.78))
	settings_page.add_child(settings_description)

	var move_mode_status := Label.new()
	move_mode_status.text = "当前游戏控制方式：" + ("虚拟摇杆" if _get_game_move_mode() == "joystick" else "十字键")
	move_mode_status.add_theme_font_size_override("font_size", body_font_size)
	move_mode_status.add_theme_color_override("font_color", Color(0.86, 0.91, 0.88))
	settings_page.add_child(move_mode_status)

	var move_mode_button := Button.new()
	move_mode_button.name = "MoveModeButton"
	move_mode_button.text = "切换游戏控制方式"
	move_mode_button.custom_minimum_size = Vector2(0, 44)
	settings_page.add_child(move_mode_button)
	move_mode_button.pressed.connect(_play_keyboard_tap)
	move_mode_button.pressed.connect(func() -> void:
		_toggle_game_move_mode(move_mode_button)
		move_mode_button.text = "切换游戏控制方式"
		move_mode_status.text = "当前游戏控制方式：" + ("虚拟摇杆" if _get_game_move_mode() == "joystick" else "十字键")
	)

	var settings_note := Label.new()
	settings_note.text = "设置会保存在当前设备中。"
	settings_note.add_theme_font_size_override("font_size", 12)
	settings_note.add_theme_color_override("font_color", Color(0.52, 0.65, 0.66))
	settings_page.add_child(settings_note)

	desktop.add_child(HSeparator.new())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	desktop.add_child(footer)

	var footer_note := Label.new()
	footer_note.text = "ESC 关闭电脑" if not mobile_controls_active else "关闭电脑以离开座位"
	footer_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_note.add_theme_font_size_override("font_size", 11 if compact_layout else 12)
	footer_note.add_theme_color_override("font_color", Color(0.55, 0.68, 0.68))
	footer.add_child(footer_note)

	var close_button := Button.new()
	close_button.name = "ShutdownComputerButton"
	close_button.text = "关机并起身"
	close_button.custom_minimum_size = Vector2(128 if compact_layout else 150, 44)
	footer.add_child(close_button)
	close_button.pressed.connect(_play_keyboard_tap)
	close_button.pressed.connect(_close_computer_terminal)

	tabs.current_tab = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func _on_computer_tab_changed(_tab_index: int) -> void:
	_play_keyboard_tap()


func _legacy_story_flag(flag_name: String) -> bool:
	if not OS.has_feature("web"):
		return false
	var js := "(function(){try{var api=window.parent&&window.parent.NULLROOM_LEGACY_STORY;return !!(api&&api.getSaveFlag('%s'));}catch(e){return false;}})()" % flag_name
	return bool(JavaScriptBridge.eval(js))

func _set_legacy_wardrobe_state(is_open: bool) -> void:
	if OS.has_feature("web"):
		var value := "true" if is_open else "false"
		JavaScriptBridge.eval("(function(){try{var api=window.parent&&window.parent.NULLROOM_LEGACY_STORY;if(api)api.setWardrobeOpened(%s);}catch(e){}})()" % value)

func _call_legacy_story(method_name: String) -> bool:
	if not OS.has_feature("web"):
		return false
	var allowed := ["inspectMirror", "startWardrobeChapterEvent", "startClockChapterEvent", "startComputerChapter4Event"]
	if not allowed.has(method_name):
		return false
	var js := "(function(){try{var api=window.parent&&window.parent.NULLROOM_LEGACY_STORY;return !!(api&&api.%s());}catch(e){return false;}})()" % method_name
	return bool(JavaScriptBridge.eval(js))

func _is_web_game_bridge_enabled() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("!!(window.parent && window.parent.NULLROOM_GODOT_HOST && window.parent.NULLROOM_GODOT_HOST.enabled && window.parent.NULLROOM_GODOT_HOST.ready)"))

func _start_legacy_game() -> void:
	if not OS.has_feature("web"):
		return
	# The button is enabled only after the host bridge has been validated while
	# the computer panel is built. Do not synchronously re-read parent JS here:
	# send the launch request as a one-way message from the user's click handler.
	computer_return_pending = true
	_notify_web_host("computer")

func _get_game_move_mode() -> String:
	if OS.has_feature("web"):
		var stored_mode = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('nullroom_move_mode') || 'dpad';}catch(e){return 'dpad';}})()")
		return "joystick" if stored_mode == "joystick" else "dpad"
	var settings := ConfigFile.new()
	if settings.load("user://nullroom_settings.cfg") == OK:
		return "joystick" if settings.get_value("controls", "game_move_mode", "dpad") == "joystick" else "dpad"
	return "dpad"

func _set_game_move_mode(mode: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){try{localStorage.setItem('nullroom_move_mode', '%s');}catch(e){}})()" % mode)
	else:
		var settings := ConfigFile.new()
		settings.load("user://nullroom_settings.cfg")
		settings.set_value("controls", "game_move_mode", mode)
		settings.save("user://nullroom_settings.cfg")

func _game_move_mode_label() -> String:
	return "DARK RUINS 移动方式：虚拟摇杆（点击切换十字键）" if _get_game_move_mode() == "joystick" else "DARK RUINS 移动方式：十字键（点击切换摇杆）"

func _toggle_game_move_mode(button: Button) -> void:
	var next_mode := "joystick" if _get_game_move_mode() == "dpad" else "dpad"
	_set_game_move_mode(next_mode)
	button.text = _game_move_mode_label()

func _close_computer_terminal() -> void:
	_set_computer_screen_power(false)
	if computer_panel != null:
		computer_panel.visible = false
	if player_is_seated_at_computer:
		_stand_from_computer_chair()
	elif not mobile_controls_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_mobile_controls() -> void:
	var layer := get_node("InteractionUI") as CanvasLayer

	# Large analog joystick: movement only. Other actions remain separate buttons.
	joystick_base = Panel.new()
	joystick_base.name = "VirtualJoystickBase"
	_apply_ui_theme(joystick_base)
	joystick_base.anchor_left = 0.0
	joystick_base.anchor_right = 0.0
	joystick_base.anchor_top = 1.0
	joystick_base.anchor_bottom = 1.0
	joystick_base.offset_left = 26.0
	joystick_base.offset_top = -222.0
	joystick_base.offset_right = 216.0
	joystick_base.offset_bottom = -32.0
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.055, 0.075, 0.085, 0.58)
	base_style.border_color = Color(0.72, 0.78, 0.78, 0.72)
	base_style.set_border_width_all(2)
	base_style.set_corner_radius_all(95)
	joystick_base.add_theme_stylebox_override("panel", base_style)
	layer.add_child(joystick_base)

	joystick_knob = Panel.new()
	joystick_knob.name = "VirtualJoystickKnob"
	joystick_knob.position = Vector2(57.0, 57.0)
	joystick_knob.size = Vector2(76.0, 76.0)
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.68, 0.75, 0.76, 0.72)
	knob_style.border_color = Color(0.9, 0.93, 0.9, 0.9)
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(40)
	joystick_knob.add_theme_stylebox_override("panel", knob_style)
	joystick_base.add_child(joystick_knob)

	interaction_button = Button.new()
	interaction_button.name = "InteractionButton"
	_apply_ui_theme(interaction_button)
	interaction_button.text = "交互"
	interaction_button.visible = false
	interaction_button.disabled = true
	interaction_button.anchor_left = 1.0
	interaction_button.anchor_right = 1.0
	interaction_button.anchor_top = 1.0
	interaction_button.anchor_bottom = 1.0
	interaction_button.offset_left = -154.0
	interaction_button.offset_top = -154.0
	interaction_button.offset_right = -24.0
	interaction_button.offset_bottom = -28.0
	interaction_button.add_theme_font_size_override("font_size", 24)
	interaction_button.modulate = Color(1, 1, 1, 0.9)
	layer.add_child(interaction_button)
	interaction_button.pressed.connect(_interact)

	var hint := Label.new()
	_apply_ui_theme(hint)
	hint.text = "右半屏滑动：转动视角"
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -270.0
	hint.offset_top = -30.0
	hint.offset_right = -18.0
	hint.offset_bottom = -8.0
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.85, 0.82, 0.76, 0.7))
	layer.add_child(hint)

func _is_over_interaction_button(screen_position: Vector2) -> bool:
	return interaction_button != null and interaction_button.visible and interaction_button.get_global_rect().has_point(screen_position)

func _update_virtual_joystick(screen_position: Vector2) -> void:
	if joystick_base == null or joystick_knob == null:
		return
	var center := joystick_base.global_position + joystick_base.size * 0.5
	var displacement := (screen_position - center).limit_length(JOYSTICK_RADIUS)
	var strength := displacement.length() / JOYSTICK_RADIUS
	touch_move = displacement / JOYSTICK_RADIUS
	if strength < 0.12:
		touch_move = Vector2.ZERO
	joystick_knob.position = joystick_base.size * 0.5 - joystick_knob.size * 0.5 + displacement

func _reset_virtual_joystick() -> void:
	if joystick_base == null or joystick_knob == null:
		return
	joystick_knob.position = joystick_base.size * 0.5 - joystick_knob.size * 0.5

func _set_touch_move(direction: Vector2, pressed: bool) -> void:
	if pressed:
		touch_move += direction
	else:
		touch_move -= direction
	touch_move = touch_move.limit_length()


func _report_startup_stage(stage_name: String) -> void:
	if startup_started_at_msec <= 0:
		startup_started_at_msec = Time.get_ticks_msec()
	var elapsed_ms := Time.get_ticks_msec() - startup_started_at_msec
	print("[NULL ROOM STARTUP] %s (%d ms)" % [stage_name, elapsed_ms])
	if OS.has_feature("web"):
		var payload := JSON.stringify({
			"type": "nullroom-godot",
			"action": "startup-stage",
			"detail": stage_name,
			"elapsed_ms": elapsed_ms,
			"version": 1
		})
		JavaScriptBridge.eval("window.parent.postMessage(" + payload + ", window.location.origin);", true)


func _notify_web_host(action: String) -> void:
	if OS.has_feature("web"):
		var script := "window.parent.postMessage({type:'nullroom-godot', action:'%s', version:1}, window.location.origin);" % action
		JavaScriptBridge.eval(script)

