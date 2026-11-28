extends Node3D

signal computer_requested

@export var interaction_distance: float = 4.8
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

const LAMP_ON_ENERGY: float = 1.05
const LAMP_GLOW_ON_ENERGY: float = 0.8
const BED_MODEL_PATH: String = "res://assets/bed/bed.glb"
# The imported GLB is centered on X/Z with its base at Y=0.
# Scaled beneath BedroomFurniture/Bed, this fits the existing bed footprint.
const BED_MODEL_SCALE := Vector3(3.425, 2.0, 3.5)
const NIGHTSTAND_MODEL_PATH: String = "res://assets/furniture/bedside_cabinet.glb"
# Source model is about 100 x 96 x 93 units. Under BedroomFurniture's 0.8 scale,
# this gives a compact bedside cabinet of roughly 0.60 x 0.58 x 0.53 metres.
const NIGHTSTAND_MODEL_SCALE := Vector3(0.0075, 0.0060, 0.0071)
const BEDSIDE_LAMP_MODEL_PATH: String = "res://assets/furniture/bedside_lamp.glb"
# 63.45 x 100 x 62.87 source units become about 30.4 x 48 x 30.2 cm in the room.
const BEDSIDE_LAMP_MODEL_SCALE := Vector3(0.006, 0.006, 0.006)
const DESK_CHAIR_SET_MODEL_PATH: String = "res://assets/furniture/desk_chair_set.glb"
# Parent Desk scale 0.85 and BedroomFurniture X/Z scale 0.8 are included in these dimensions.
const DESK_CHAIR_SET_SCALE := Vector3(2.43, 1.45, 2.5)
const DESK_CHAIR_SET_TOP_ALIGNMENT_Z := 0.573
const COMPUTER_SET_MODEL_PATH: String = "res://assets/furniture/computer_set.glb"
# The model is scaled to fit the desk while retaining its original screen-facing +Z orientation.
const COMPUTER_SET_SCALE := Vector3(0.875, 0.875, 0.875)
const COMPUTER_SET_TABLETOP_Y: float = 0.89
# The GLB bounds are offset toward +Z; this centers the assembly on the tabletop depth.
const COMPUTER_SET_DEPTH_ALIGNMENT_Z: float = -0.065

var door_is_open := false
var bedside_lamp_is_on := true
var wardrobe_is_open := false
var clock_checked_count := 0
var clock_event_active := false
var clock_event_page := 0
var clock_event_completed := false
var clock_event_button: Button
var clock_event_body: Label
@onready var clock_hour_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/HourHandPivot
@onready var clock_minute_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/MinuteHandPivot
@onready var clock_second_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/SecondHandPivot
@onready var clock_camera_light: OmniLight3D = $Room/CeilingAmbientLight
var lamp_tween: Tween
var imported_lamp_material: BaseMaterial3D
var inspection_tween: Tween
var interaction_hint_tween: Tween
var current_hint_key := ""
var prompt_label: Label
var crosshair_label: Label
var computer_panel: PanelContainer
var computer_screen_material: BaseMaterial3D
var computer_screen_light: OmniLight3D
var computer_screen_tween: Tween
var computer_screen_light_tween: Tween
var computer_screen_shader_material: ShaderMaterial
var computer_screen_is_on := false
var inspection_panel: PanelContainer
var touch_move := Vector2.ZERO
var touch_look := Vector2.ZERO
var computer_transition_active := false
var player_is_seated_at_computer := false
var pre_computer_seat_position := Vector3.ZERO
var pre_computer_seat_rotation := Vector3.ZERO
var pre_computer_seat_head_position := Vector3.ZERO
var pre_computer_seat_pitch := 0.0
var joystick_touch_index := -1
var look_touch_index := -1
var mobile_controls_active := false
var joystick_base: Panel
var joystick_knob: Panel
var interaction_button: Button
const JOYSTICK_RADIUS: float = 58.0
const INTERACTION_AIM_DISTANCE: float = 6.0
const COMPUTER_SEAT_TRANSITION_SECONDS: float = 0.72
# The capsule centre sits half a capsule above the seat; this places the camera eye 0.74 m above the seat.
const COMPUTER_SEATED_HEAD_Y: float = -0.61
var pitch := deg_to_rad(-3.0)
var room_audio_players: Dictionary = {}
var footstep_timer := 0.0
var footstep_variant := 0
var safe_spawn_position := Vector3.ZERO
const FALL_RECOVERY_Y := -3.0

const ROOM_AUDIO_FILES := {
	"ambient": "res://ambient_night_room_loop.wav",
	"footstep_01": "res://footstep_wood_01.wav",
	"footstep_02": "res://footstep_wood_02.wav",
	"lamp": "res://lamp_switch_soft.wav",
	"door": "res://door_wood_creak.wav",
	"keyboard_01": "res://keyboard_tap_01.wav",
	"keyboard_02": "res://keyboard_tap_02.wav",
	"keyboard_03": "res://keyboard_tap_03.wav"
}

func _setup_imported_bed_visual() -> void:
	# Keep the current procedural bed as a safe fallback until bed.glb is present
	# and successfully imported by Godot.
	if not ResourceLoader.exists(BED_MODEL_PATH):
		return
	var bed := get_node_or_null("BedroomFurniture/Bed") as StaticBody3D
	if bed == null:
		push_warning("Optimized bed model was found, but BedroomFurniture/Bed is missing.")
		return
	var bed_scene := load(BED_MODEL_PATH) as PackedScene
	if bed_scene == null:
		push_warning("Optimized bed model could not be loaded; keeping the existing bed visuals.")
		return
	var imported_model := bed_scene.instantiate() as Node3D
	if imported_model == null:
		push_warning("Optimized bed scene has no Node3D root; keeping the existing bed visuals.")
		return
	imported_model.name = "OptimizedBedModel"
	imported_model.position = Vector3.ZERO
	imported_model.scale = BED_MODEL_SCALE
	# Replace visible geometry only. The StaticBody3D, collision shape, and
	# sibling BedInteraction Area3D remain untouched.
	for child in bed.get_children():
		if child is MeshInstance3D:
			var visual_child := child as MeshInstance3D
			visual_child.visible = false
	bed.add_child(imported_model)


func _setup_imported_nightstand_visual() -> void:
	# Optional custom cabinet: keep the procedural fallback if the GLB is absent
	# or fails to import, and preserve the existing collision/interaction nodes.
	if not ResourceLoader.exists(NIGHTSTAND_MODEL_PATH):
		return
	var furniture := get_node_or_null("BedroomFurniture") as Node3D
	var collision_body := get_node_or_null("BedroomFurniture/BedsideTableCollision") as StaticBody3D
	if furniture == null or collision_body == null:
		push_warning("Bedside cabinet model was found, but its furniture/collision nodes are missing.")
		return
	var cabinet_scene := load(NIGHTSTAND_MODEL_PATH) as PackedScene
	if cabinet_scene == null:
		push_warning("Bedside cabinet model could not be loaded; keeping the existing bedside table.")
		return
	var cabinet := cabinet_scene.instantiate() as Node3D
	if cabinet == null:
		push_warning("Bedside cabinet scene has no Node3D root; keeping the existing bedside table.")
		return
	cabinet.name = "OptimizedNightstandModel"
	cabinet.position = Vector3(-1.55, 0.0, -0.3125)
	cabinet.scale = NIGHTSTAND_MODEL_SCALE
	furniture.add_child(cabinet)

	# Hide only the old decorative meshes. The StaticBody3D and Area3D remain active.
	for child in furniture.get_children():
		if child is MeshInstance3D:
			var child_name := str(child.name)
			if child_name.begins_with("BedsideTable") or child_name.begins_with("Nightstand"):
				(child as MeshInstance3D).visible = false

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
			resized_area_shape.size = Vector3(1.05, 0.80, 1.2)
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

func _setup_imported_desk_chair_set_visual() -> void:
	# The supplied GLB is a combined desk-and-chair assembly. Keep the existing
	# desk/chair meshes as a safe fallback and preserve their physics/interactions.
	if not ResourceLoader.exists(DESK_CHAIR_SET_MODEL_PATH):
		return
	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var chair := get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
	if desk == null or chair == null:
		push_warning("Desk-chair set was found, but the original desk/chair nodes are missing.")
		return
	var set_scene := load(DESK_CHAIR_SET_MODEL_PATH) as PackedScene
	if set_scene == null:
		push_warning("Desk-chair set could not be loaded; keeping the original furniture visuals.")
		return
	var imported_set := set_scene.instantiate() as Node3D
	if imported_set == null:
		push_warning("Desk-chair set has no Node3D root; keeping the original furniture visuals.")
		return
	var seat_marker := chair.get_node_or_null("Seat") as MeshInstance3D
	if seat_marker == null or seat_marker.mesh == null:
		push_warning("Original chair seat marker is missing; keeping the original furniture visuals.")
		return

	imported_set.name = "ImportedDeskChairSet"
	imported_set.position = Vector3(0.0, 0.0, DESK_CHAIR_SET_TOP_ALIGNMENT_Z)
	imported_set.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	imported_set.scale = DESK_CHAIR_SET_SCALE

	# Re-center the hidden chair physics/seat marker on the chair contained in the set.
	chair.position.x = desk.position.x - 0.13
	seat_marker.position.y = 0.547

	# Fit the physical seat just below the imported cushion surface so the
	# seated player capsule rests on the model instead of overlapping it.
	var seat_collision := chair.get_node_or_null("SeatCollision") as CollisionShape3D
	if seat_collision != null and seat_collision.shape is BoxShape3D:
		seat_collision.position.y = 0.547
		var fitted_seat_shape := (seat_collision.shape as BoxShape3D).duplicate() as BoxShape3D
		fitted_seat_shape.size.y = 0.13
		seat_collision.shape = fitted_seat_shape

	# Hide only legacy visible meshes. StaticBody3D collision shapes and Areas stay active.
	for child in desk.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = false
	for child in chair.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = false
	desk.add_child(imported_set)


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
	computer_screen_light.light_color = Color(0.24, 0.62, 0.82, 1.0)
	computer_screen_light.light_energy = 0.0
	computer_screen_light.omni_range = 0.78
	computer_screen_light.shadow_enabled = false
	desk.add_child(computer_screen_light)


func _setup_imported_computer_screen_surface(imported_set: Node3D) -> bool:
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

				var vertex_a := source_vertices[index_a]
				var vertex_b := source_vertices[index_b]
				var vertex_c := source_vertices[index_c]
				var face_cross := (vertex_b - vertex_a).cross(vertex_c - vertex_a)
				if face_cross.length_squared() < 0.000000000000000001:
					continue
				var face_normal := face_cross.normalized()
				if absf(face_normal.z) < 0.78:
					continue
				var center := (vertex_a + vertex_b + vertex_c) / 3.0
				# Keep the measured CRT-glass region of the committed computer_set.glb.
				if center.x < -0.275 or center.x > 0.025:
					continue
				if center.y < 0.245 or center.y > 0.475 or center.z < 0.06:
					continue

				var outward_normal := face_normal
				if face_normal.z >= 0.0:
					for vertex_index in [index_a, index_b, index_c]:
						positive_vertices.append(source_vertices[vertex_index] + outward_normal * 0.001)
						positive_normals.append(outward_normal)
						positive_uvs.append(source_uvs[vertex_index])
					positive_triangle_count += 1
				else:
					outward_normal = -face_normal
					for vertex_index in [index_a, index_b, index_c]:
						negative_vertices.append(source_vertices[vertex_index] + outward_normal * 0.001)
						negative_normals.append(outward_normal)
						negative_uvs.append(source_uvs[vertex_index])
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
	vec3 live_color = vec3(0.035, 0.22, 0.30) * scanline;
	ALBEDO = mix(off_color, live_color, crt_power);
	EMISSION = vec3(0.02, 0.20, 0.32) * crt_power;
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
			source_mesh.add_child(screen_overlay)
			return true

	push_warning("Imported computer CRT glass could not be isolated; the legacy screen remains available as a fallback.")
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
		var target_light_energy := 0.16 if is_on else 0.0
		if not animate:
			computer_screen_light.light_energy = target_light_energy
		else:
			computer_screen_light_tween = create_tween()
			computer_screen_light_tween.tween_property(computer_screen_light, "light_energy", target_light_energy, 0.42 if is_on else 0.20)


func _setup_imported_computer_set_visual() -> void:
	# Optional retro computer assembly. Keep the original desk equipment as a
	# fallback until the GLB is present and successfully instantiated.
	if not ResourceLoader.exists(COMPUTER_SET_MODEL_PATH):
		return
	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	if desk == null:
		push_warning("Computer model was found, but BedroomFurniture/Desk is missing.")
		return
	var computer_scene := load(COMPUTER_SET_MODEL_PATH) as PackedScene
	if computer_scene == null:
		push_warning("Computer model could not be loaded; keeping the original desk equipment.")
		return
	var computer_set := computer_scene.instantiate() as Node3D
	if computer_set == null:
		push_warning("Computer model has no Node3D root; keeping the original desk equipment.")
		return

	computer_set.name = "ImportedVintageComputerSet"
	computer_set.position = Vector3(0.0, COMPUTER_SET_TABLETOP_Y, COMPUTER_SET_DEPTH_ALIGNMENT_Z)
	computer_set.scale = COMPUTER_SET_SCALE

	# Hide only old monitor/keyboard meshes. Desk collision and ComputerInteraction stay active.
	var legacy_monitor := desk.get_node_or_null("ComputerMonitor") as Node3D
	if legacy_monitor != null:
		legacy_monitor.visible = false
	for child in desk.get_children():
		if child is MeshInstance3D:
			var visual_name := str(child.name)
			if visual_name == "Keyboard" or visual_name == "Mouse" or visual_name.begins_with("Key_") or visual_name.begins_with("Mouse"):
				(child as MeshInstance3D).visible = false

	# Put the aim area in front of the CRT screen, keeping the original interaction group.
	var computer_interaction := desk.get_node_or_null("ComputerInteraction") as Area3D
	if computer_interaction != null:
		computer_interaction.position = Vector3(-0.16, 1.20, 0.22)
		var interaction_shape := computer_interaction.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if interaction_shape != null and interaction_shape.shape is BoxShape3D:
			var fitted_interaction_shape := (interaction_shape.shape as BoxShape3D).duplicate() as BoxShape3D
			fitted_interaction_shape.size = Vector3(1.1, 1.1, 0.95)
			interaction_shape.shape = fitted_interaction_shape

	# Keep the soft blue screen spill off until the player opens the computer.
	desk.add_child(computer_set)
	if computer_screen_light == null:
		computer_screen_light = OmniLight3D.new()
		computer_screen_light.name = "ComputerScreenLight"
		desk.add_child(computer_screen_light)
	computer_screen_light.position = Vector3(-0.16, 1.18, 0.30)
	computer_screen_light.light_color = Color(0.24, 0.62, 0.82, 1.0)
	computer_screen_light.light_energy = 0.0
	computer_screen_light.omni_range = 0.78
	computer_screen_light.shadow_enabled = false
	if not _setup_imported_computer_screen_surface(computer_set) and legacy_monitor != null:
		legacy_monitor.visible = true

func _setup_imported_bedside_lamp_visual() -> void:
	# Keep the procedural lamp if the optional GLB is missing or cannot be prepared.
	if not ResourceLoader.exists(BEDSIDE_LAMP_MODEL_PATH):
		return
	var furniture := get_node_or_null("BedroomFurniture") as Node3D
	if furniture == null:
		push_warning("Bedside lamp model was found, but BedroomFurniture is missing.")
		return
	var lamp_scene := load(BEDSIDE_LAMP_MODEL_PATH) as PackedScene
	if lamp_scene == null:
		push_warning("Bedside lamp model could not be loaded; keeping the existing lamp.")
		return
	var lamp_model := lamp_scene.instantiate() as Node3D
	if lamp_model == null:
		push_warning("Bedside lamp scene has no Node3D root; keeping the existing lamp.")
		return
	lamp_model.name = "ImportedBedsideLampModel"
	lamp_model.position = Vector3(-1.6625, 0.578, -0.3125)
	lamp_model.scale = BEDSIDE_LAMP_MODEL_SCALE

	# Preserve the imported PBR textures while adding switchable warm emission.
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
			lamp_material.emission_enabled = true
			lamp_material.emission = Color(1.0, 0.58, 0.32, 1.0)
			lamp_material.emission_energy_multiplier = LAMP_GLOW_ON_ENERGY
			mesh_instance.set_surface_override_material(surface_index, lamp_material)
			if imported_lamp_material == null:
				imported_lamp_material = lamp_material
			material_count += 1
	if material_count == 0:
		push_warning("Bedside lamp has no compatible PBR material; keeping the existing lamp.")
		return

	# Replace only the old visible lamp pieces. The original light and interaction area stay active.
	for visual_name in ["LampBase", "LampStem", "LampShade"]:
		var old_visual := furniture.get_node_or_null(visual_name) as MeshInstance3D
		if old_visual != null:
			old_visual.visible = false
	furniture.add_child(lamp_model)
	var lamp_light := get_node_or_null("BedsideLampLight") as OmniLight3D
	if lamp_light != null:
		lamp_light.position = Vector3(-1.33, 0.96, -0.25)

func _ready() -> void:
	_setup_imported_bed_visual()
	_setup_imported_nightstand_visual()
	_setup_imported_bedside_lamp_visual()
	_setup_imported_desk_chair_set_visual()
	_setup_legacy_computer_screen()
	_setup_imported_computer_set_visual()
	_register_interaction_groups()
	_set_computer_screen_power(false, false)
	head.rotation.x = pitch
	safe_spawn_position = player.global_position
	_ensure_input_actions()
	_build_hud()
	_init_room_audio()
	mobile_controls_active = _should_build_mobile_controls()
	if mobile_controls_active:
		_build_mobile_controls()
	computer_requested.connect(_open_computer_terminal)
	wardrobe_is_open = _legacy_story_flag("wardrobe_opened")
	clock_event_completed = _legacy_story_flag("clock_ch3_event_seen")
	if clock_event_completed:
		clock_second_hand.rotation_degrees.y = 6.0
	_notify_web_host("world-ready")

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
	if computer_transition_active or clock_event_active:
		player.velocity = Vector3.ZERO
		return
	if player_is_seated_at_computer:
		player.velocity = Vector3.ZERO
		if not _is_modal_open():
			var seated_input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") + touch_move
			if seated_input.length() > 0.12:
				_stand_from_computer_chair()
		return
	if _is_modal_open():
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		if not player.is_on_floor():
			player.velocity.y -= 20.0 * delta
		else:
			player.velocity.y = -0.1
		player.move_and_slide()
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

func _process(_delta: float) -> void:
	if clock_event_completed and not clock_event_active:
		clock_second_hand.rotation_degrees.y = fposmod(clock_second_hand.rotation_degrees.y + _delta * 6.0, 360.0)
	var target := _get_look_target()
	var modal_open := _is_modal_open()
	if crosshair_label != null:
		crosshair_label.visible = not modal_open
	if modal_open:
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
		hint_text = "E / 调查衣柜"
	elif target.is_in_group("mirror_interaction"):
		hint_text = "E / 查看镜子"
	elif target.is_in_group("clock_interaction"):
		hint_text = "E / 查看时钟"
	elif target.is_in_group("bookshelf_interaction"):
		hint_text = "E / 检查书柜"
	elif target.is_in_group("window_interaction"):
		hint_text = "E / 查看窗户"
	elif target.is_in_group("nightstand_interaction"):
		hint_text = "E / 检查床头柜"
	elif target.is_in_group("desk_interaction"):
		hint_text = "E / 查看书桌"
	elif target.is_in_group("bed_interaction"):
		hint_text = "E / 查看床"
	_set_interaction_hint(str(target.get_instance_id()), hint_text)

func _set_interaction_hint(hint_key: String, hint_text: String) -> void:
	var has_target := not hint_key.is_empty()
	# The action control is contextual: no reachable, visible target means no prompt and no tappable button.
	var should_show := has_target and not _is_modal_open()
	var show_prompt_text := should_show and interaction_button == null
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

func _unhandled_input(event: InputEvent) -> void:
	# Mobile browsers may synthesize mouse events for the same finger gesture.
	# The joystick/look split below is authoritative on touch devices; accepting
	# the synthetic mouse stream as well makes a joystick drag rotate the camera.
	if mobile_controls_active and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and _is_modal_open():
		if inspection_panel != null and inspection_panel.visible:
			_close_inspection_panel()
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
		if _is_modal_open() or _is_over_interaction_button(event.position):
			return
		if joystick_base != null and joystick_base.get_global_rect().has_point(event.position):
			if joystick_touch_index == -1:
				joystick_touch_index = event.index
				_update_virtual_joystick(event.position)
			# A touch that begins inside the movement control is never also a look gesture.
			return
		if look_touch_index == -1 and event.position.x >= _get_mobile_look_zone_start_x():
			look_touch_index = event.index
		return

	if event.index == joystick_touch_index:
		joystick_touch_index = -1
		touch_move = Vector2.ZERO
		_reset_virtual_joystick()
	if event.index == look_touch_index:
		look_touch_index = -1

func _handle_mobile_screen_drag(event: InputEventScreenDrag) -> void:
	if event.index == joystick_touch_index:
		_update_virtual_joystick(event.position)
		return
	if event.index == look_touch_index and not _is_modal_open():
		_rotate_view(event.relative * touch_sensitivity)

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
	var target := _get_look_target()
	if target == null or _is_modal_open():
		return
	if target.is_in_group("door_interaction"):
		_show_inspection_panel("房门", "门外是一条陌生的走廊。\n\n你试着转动门把手，门锁没有任何反应。暂时无法进入。")
	elif target.is_in_group("lamp_interaction"):
		_toggle_bedside_lamp()
	elif target.is_in_group("computer_interaction"):
		if not (_legacy_story_flag("dark_ruins_level3_complete") and _legacy_story_flag("clock_ch3_event_seen") and not _legacy_story_flag("computer_ch4_event_seen") and _call_legacy_story("startComputerChapter4Event")):
			_sit_at_computer_chair()
	elif target.is_in_group("wardrobe_interaction"):
		if not (_legacy_story_flag("dark_ruins_level2_complete") and not _legacy_story_flag("wardrobe_ch2_event_seen") and _call_legacy_story("startWardrobeChapterEvent")):
			wardrobe_is_open = _legacy_story_flag("wardrobe_opened") or wardrobe_is_open
			_show_wardrobe_panel()
	elif target.is_in_group("mirror_interaction"):
		if not (_legacy_story_flag("mirror_anomaly_seen") and not _legacy_story_flag("mirror_inspected_after_event") and _call_legacy_story("inspectMirror")):
			_show_inspection_panel("镜子", "镜面蒙着一层灰。你的倒影似乎比你的动作慢了半拍。")
	elif target.is_in_group("clock_interaction"):
		if _legacy_story_flag("dark_ruins_level3_complete") and not _legacy_story_flag("clock_ch3_event_seen"):
			_start_clock_chapter_event()
			return
		clock_checked_count += 1
		var clock_text := "时钟的指针停在 11:10。你盯着它看了一会儿，秒针没有移动。"
		if clock_checked_count > 1:
			clock_text = "秒针仍然停在 11:10。你开始怀疑，这个时间是否从一开始就没有变化。"
		_show_inspection_panel("墙上时钟", clock_text)
	elif target.is_in_group("bookshelf_interaction"):
		_show_inspection_panel("书柜", "书柜里排列着许多旧书。大部分书脊没有标题，只有最右侧的一本书微微向外凸出。")
	elif target.is_in_group("window_interaction"):
		_show_inspection_panel("窗户", "窗外没有街道、建筑，也没有天空。只有一片没有尽头的黑暗。玻璃上没有你的倒影。")
	elif target.is_in_group("nightstand_interaction"):
		_show_inspection_panel("床头柜", "抽屉里只有一把生锈的小钥匙。钥匙上没有编号，也没有对应的锁。")
	elif target.is_in_group("desk_interaction"):
		_show_inspection_panel("书桌", "桌面堆着旧书、空杯子和几张纸。键盘上积着灰，唯独回车键干净得像刚被按过。")
	elif target.is_in_group("bed_interaction"):
		_show_inspection_panel("床", "床单有被人睡过的褶皱。枕头旁边压着一道很浅的凹痕，像是有人刚刚起身。")

func _get_look_target() -> Node:
	var origin := view_camera.global_position
	var direction := -view_camera.global_transform.basis.z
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
		if ray_target != null and origin.distance_to(ray_position) <= interaction_distance:
			# The desk's broad interaction volume can overlap the monitor volume.
			# On touch devices, prefer the computer when the player is close and
			# facing the desk, even if the ray first catches the desk body area.
			if ray_target.is_in_group("desk_interaction"):
				var assisted_computer := _get_mobile_computer_target(origin, direction)
				if assisted_computer != null:
					return assisted_computer
			if _has_clear_interaction_line(origin, ray_position, ray_target):
				return ray_target

	# A forgiving narrow cone is also queried when the center ray hit a
	# non-interactable Area3D or an occluded target. This avoids false negatives
	# from small/offset interaction volumes on touch screens.
	var aim_shape := SphereShape3D.new()
	aim_shape.radius = 0.30
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = aim_shape
	shape_query.collision_mask = 2
	shape_query.collide_with_areas = true
	shape_query.collide_with_bodies = false
	shape_query.exclude = [player.get_rid()]
	var checked_targets: Dictionary = {}
	for step in range(0, int(ceil(interaction_distance * 2.0)) + 1):
		var aim_step := float(step) * 0.5
		if aim_step > interaction_distance:
			break
		shape_query.transform = Transform3D(Basis.IDENTITY, origin + direction * aim_step)
		var best_candidate: Node3D = null
		var best_lateral_distance := INF
		var best_depth := INF
		for nearby_hit in space_state.intersect_shape(shape_query, 24):
			var candidate := _find_interaction_target(nearby_hit.get("collider"))
			if candidate == null:
				continue
			var candidate_id := candidate.get_instance_id()
			if checked_targets.has(candidate_id):
				continue
			checked_targets[candidate_id] = true
			var candidate_position := candidate.global_position
			if origin.distance_to(candidate_position) > interaction_distance:
				continue
			var candidate_offset := candidate_position - origin
			var candidate_depth := candidate_offset.dot(direction)
			if candidate_depth < 0.0 or candidate_depth > interaction_distance:
				continue
			var closest_ray_point := origin + direction * candidate_depth
			var lateral_distance := candidate_position.distance_to(closest_ray_point)
			if not _has_clear_interaction_line(origin, candidate_position, candidate):
				continue
			if lateral_distance < best_lateral_distance or (is_equal_approx(lateral_distance, best_lateral_distance) and candidate_depth < best_depth):
				best_candidate = candidate
				best_lateral_distance = lateral_distance
				best_depth = candidate_depth
		if best_candidate != null:
			if best_candidate.is_in_group("desk_interaction"):
				var assisted_computer := _get_mobile_computer_target(origin, direction)
				if assisted_computer != null:
					return assisted_computer
			return best_candidate

	# Mobile players should not have to pixel-hunt the monitor's interaction
	# volume. Near the desk, a clear line of sight and a reasonable facing angle
	# are enough to expose the contextual "使用电脑" button.
	return _get_mobile_computer_target(origin, direction)


func _get_mobile_computer_target(origin: Vector3, direction: Vector3) -> Node3D:
	if not mobile_controls_active or _is_modal_open() or player_is_seated_at_computer:
		return null
	var computer_target := get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Area3D
	if computer_target == null or not computer_target.is_inside_tree() or not computer_target.monitoring:
		return null

	var offset := computer_target.global_position - origin
	var distance := offset.length()
	if distance < 0.1 or distance > interaction_distance:
		return null

	var horizontal_forward := Vector3(direction.x, 0.0, direction.z)
	var horizontal_to_target := Vector3(offset.x, 0.0, offset.z)
	if horizontal_forward.length_squared() < 0.0001 or horizontal_to_target.length_squared() < 0.0001:
		return null
	var facing_alignment := horizontal_forward.normalized().dot(horizontal_to_target.normalized())
	if facing_alignment < 0.48:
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
	return node.is_in_group("computer_interaction") or node.is_in_group("door_interaction") or node.is_in_group("lamp_interaction") or node.is_in_group("wardrobe_interaction") or node.is_in_group("mirror_interaction") or node.is_in_group("clock_interaction") or node.is_in_group("bookshelf_interaction") or node.is_in_group("window_interaction") or node.is_in_group("nightstand_interaction") or node.is_in_group("desk_interaction") or node.is_in_group("bed_interaction")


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
		owning_body = get_node_or_null("BedroomFurniture/Wardrobe")
	elif target.is_in_group("bookshelf_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/Bookshelf")
	elif target.is_in_group("nightstand_interaction") or target.is_in_group("lamp_interaction"):
		owning_body = get_node_or_null("BedroomFurniture/BedsideTableCollision")
	if owning_body is CollisionObject3D:
		exclusions.append((owning_body as CollisionObject3D).get_rid())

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
	return blocker_distance >= target_distance - 0.10


func _toggle_door() -> void:
	door_is_open = not door_is_open
	_play_room_sound("door")
	var target_angle := deg_to_rad(door_open_angle if door_is_open else 0.0)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(door_hinge, "rotation:y", target_angle, 0.65)

func _init_room_audio() -> void:
	var volume_by_name := {
		"ambient": -14.0,
		"footstep_01": -10.0,
		"footstep_02": -10.0,
		"lamp": -16.0,
		"door": -14.0,
		"keyboard_01": -17.0,
		"keyboard_02": -17.0,
		"keyboard_03": -17.0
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
		if audio_name == "ambient" and stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		var player_audio := AudioStreamPlayer.new()
		player_audio.name = "RoomAudio_" + audio_name
		player_audio.stream = stream
		player_audio.volume_db = volume_by_name.get(audio_name, -18.0)
		player_audio.bus = "Master"
		add_child(player_audio)
		room_audio_players[audio_name] = player_audio
	if room_audio_players.has("ambient"):
		call_deferred("_start_room_ambience")

func _start_room_ambience() -> void:
	var ambient_player: AudioStreamPlayer = room_audio_players.get("ambient")
	if ambient_player == null or not is_instance_valid(ambient_player) or ambient_player.stream == null:
		push_warning("Room ambience could not start: audio player or stream is missing.")
		return
	ambient_player.play()
	if not ambient_player.playing:
		push_warning("Room ambience player did not enter the playing state.")

func _play_keyboard_tap() -> void:
	var variant := randi_range(1, 3)
	_play_room_sound("keyboard_%02d" % variant)

func _play_room_sound(audio_name: String) -> void:
	var audio_player: AudioStreamPlayer = room_audio_players.get(audio_name)
	if audio_player == null:
		return
	if audio_name != "ambient":
		audio_player.stop()
	audio_player.play()

func _stop_room_sound(audio_name: String) -> void:
	var audio_player: AudioStreamPlayer = room_audio_players.get(audio_name)
	if audio_player == null:
		return
	audio_player.stop()

func _update_footstep_audio(delta: float) -> void:
	if not player.is_on_floor():
		footstep_timer = 0.0
		return
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if horizontal_speed < 0.35 or _is_modal_open() or player_is_seated_at_computer:
		footstep_timer = 0.0
		return
	footstep_timer -= delta
	if footstep_timer <= 0.0:
		var sound_name := "footstep_01" if footstep_variant == 0 else "footstep_02"
		_play_room_sound(sound_name)
		footstep_variant = 1 - footstep_variant
		footstep_timer = 0.43

func _toggle_bedside_lamp() -> void:
	_play_room_sound("lamp")
	bedside_lamp_is_on = not bedside_lamp_is_on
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

func _build_hud() -> void:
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
	layer.add_child(prompt_label)

	# A small, persistent center reticle makes the raycast target direction explicit.
	# Interaction text and the mobile action button remain hidden until this ray hits an interactable.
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
	layer.add_child(crosshair_label)

func _show_wardrobe_panel() -> void:
	var body_text := "衣柜门紧闭着。木头表面有几道新鲜的划痕，像是有人从里面用指甲抓出来的。"
	if wardrobe_is_open:
		body_text = "柜门已经打开。里面没有衣物，只有一面朝向墙壁的旧照片。照片中的房间与你所在的房间一模一样。"
	_show_inspection_panel("衣柜", body_text)
	var column := inspection_panel.get_child(0) as VBoxContainer
	var action_button := Button.new()
	action_button.text = "关上柜门" if wardrobe_is_open else "拉开柜门"
	action_button.custom_minimum_size = Vector2(0, 48)
	column.add_child(action_button)
	action_button.pressed.connect(_toggle_wardrobe_inspection)

func _toggle_wardrobe_inspection() -> void:
	wardrobe_is_open = not wardrobe_is_open
	_set_legacy_wardrobe_state(wardrobe_is_open)
	_show_wardrobe_panel()

func _is_modal_open() -> bool:
	return (computer_panel != null and computer_panel.visible) or (inspection_panel != null and inspection_panel.visible)

func _get_modal_panel_width() -> float:
	var viewport_width := get_viewport().get_visible_rect().size.x
	return maxf(1.0, minf(440.0, viewport_width - 32.0))

func _show_inspection_panel(heading_text: String, body_text: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := get_node("InteractionUI") as CanvasLayer
	var panel_width := _get_modal_panel_width()
	if inspection_panel == null:
		inspection_panel = PanelContainer.new()
		inspection_panel.name = "InspectionPanel"
		inspection_panel.anchor_left = 0.5
		inspection_panel.anchor_top = 0.5
		inspection_panel.anchor_right = 0.5
		inspection_panel.anchor_bottom = 0.5
		layer.add_child(inspection_panel)
	inspection_panel.offset_left = -panel_width * 0.5
	inspection_panel.offset_top = -145
	inspection_panel.offset_right = panel_width * 0.5
	inspection_panel.offset_bottom = 145
	inspection_panel.visible = true
	if inspection_tween != null and inspection_tween.is_running():
		inspection_tween.kill()
	inspection_panel.pivot_offset = Vector2(panel_width * 0.5, 145.0)
	inspection_panel.modulate.a = 0.0
	inspection_panel.scale = Vector2(0.965, 0.965)
	inspection_tween = create_tween()
	inspection_tween.set_parallel(true)
	inspection_tween.set_trans(Tween.TRANS_CUBIC)
	inspection_tween.set_ease(Tween.EASE_OUT)
	inspection_tween.tween_property(inspection_panel, "modulate:a", 1.0, 0.20)
	inspection_tween.tween_property(inspection_panel, "scale", Vector2.ONE, 0.24)
	for child in inspection_panel.get_children():
		inspection_panel.remove_child(child)
		child.queue_free()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	inspection_panel.add_child(column)
	var heading := Label.new()
	heading.text = heading_text
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	column.add_child(heading)
	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(maxf(160.0, panel_width - 48.0), 120)
	body.add_theme_font_size_override("font_size", 17)
	column.add_child(body)
	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.custom_minimum_size = Vector2(0, 50)
	column.add_child(close_button)
	close_button.pressed.connect(_close_inspection_panel)

func _close_inspection_panel() -> void:
	if inspection_panel == null or not inspection_panel.visible:
		return
	if inspection_tween != null and inspection_tween.is_running():
		inspection_tween.kill()
	inspection_tween = create_tween()
	inspection_tween.set_parallel(true)
	inspection_tween.set_trans(Tween.TRANS_CUBIC)
	inspection_tween.set_ease(Tween.EASE_IN)
	inspection_tween.tween_property(inspection_panel, "modulate:a", 0.0, 0.14)
	inspection_tween.tween_property(inspection_panel, "scale", Vector2(0.98, 0.98), 0.14)
	inspection_tween.finished.connect(func():
		if is_instance_valid(inspection_panel):
			inspection_panel.visible = false
			inspection_panel.modulate.a = 1.0
			inspection_panel.scale = Vector2.ONE
		if not mobile_controls_active:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)

func _start_clock_chapter_event() -> void:
	if clock_event_active:
		return
	clock_event_active = true
	clock_event_page = 0
	_show_inspection_panel("墙上时钟", "你走近墙上的时钟。它仍停在 11:10。你把耳朵凑近，听见里面传来极轻的滴答声。")
	var column := inspection_panel.get_child(0) as VBoxContainer
	clock_event_body = column.get_child(1) as Label
	var close_button := column.get_child(2) as Button
	close_button.queue_free()
	clock_event_button = Button.new()
	clock_event_button.text = "继续"
	clock_event_button.custom_minimum_size = Vector2(0, 50)
	column.add_child(clock_event_button)
	clock_event_button.pressed.connect(_advance_clock_chapter_event)

func _advance_clock_chapter_event() -> void:
	if not clock_event_active or clock_event_button == null:
		return
	if clock_event_page == 0:
		clock_event_button.disabled = true
		clock_event_button.text = "时钟正在异常运转…"
		await _play_clock_mechanism_sequence()
		clock_event_page = 1
		clock_event_body.text = "秒针动了。它没有向前，而是倒退了一格。紧接着，分针也轻轻颤了一下。房间里的环境声在那一瞬间全部消失。"
		clock_event_button.disabled = false
		clock_event_button.text = "继续"
		return
	clock_event_page += 1
	var pages := [
		"",
		"秒针动了。它没有向前，而是倒退了一格。紧接着，分针也轻轻颤了一下。房间里的环境声在那一瞬间全部消失。",
		"钟面玻璃上浮起一层薄雾。雾气从内侧扩散，像是有人站在钟壳里面呼吸。你伸手擦拭，雾气却没有消失。",
		"雾气中慢慢显出一行字：\n\n“你记得自己是什么时候醒来的吗？”\n\n你还没来得及看清最后一个字，时钟突然响了一声。",
		"声音很轻，却像是从房间每个角落同时传来。再看时，钟面恢复原样，时间仍是 11:10。只有秒针开始缓慢移动。"
	]
	if clock_event_page < pages.size():
		clock_event_body.text = pages[clock_event_page]
		return
	clock_event_active = false
	clock_event_completed = true
	_set_legacy_clock_event_seen()
	clock_event_body.text = "你退后一步。秒针仍在走动，时针却像被钉在 11:10。\n\n你忽然意识到，时间并没有停下，只是某个时刻一直没有过去。"
	clock_event_button.text = "关闭"
	clock_event_button.pressed.disconnect(_advance_clock_chapter_event)
	clock_event_button.pressed.connect(_close_inspection_panel)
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
	var light_energy := clock_camera_light.light_energy
	var first := create_tween()
	first.set_trans(Tween.TRANS_SINE)
	first.set_ease(Tween.EASE_IN_OUT)
	first.tween_property(view_camera, "fov", maxf(48.0, camera_fov - 10.0), 1.25)
	first.parallel().tween_property(view_camera, "position:z", camera_start.z - 0.10, 1.25)
	first.tween_property(clock_second_hand, "rotation_degrees:y", -6.0, 0.42)
	first.tween_property(clock_second_hand, "rotation_degrees:y", 18.0, 0.18)
	first.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", 64.0, 0.55)
	await first.finished

	var stutter := create_tween()
	stutter.tween_property(clock_second_hand, "rotation_degrees:y", -24.0, 0.24)
	stutter.tween_property(clock_second_hand, "rotation_degrees:y", 118.0, 0.34)
	stutter.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", 92.0, 0.75)
	stutter.tween_property(clock_second_hand, "rotation_degrees:y", 310.0, 0.38)
	stutter.parallel().tween_property(clock_hour_hand, "rotation_degrees:y", 338.0, 0.82)
	await stutter.finished

	var surge := create_tween()
	surge.set_trans(Tween.TRANS_CUBIC)
	surge.set_ease(Tween.EASE_IN)
	surge.tween_property(clock_second_hand, "rotation_degrees:y", 1080.0, 1.55)
	surge.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", 420.0, 1.55)
	surge.parallel().tween_property(clock_hour_hand, "rotation_degrees:y", 695.0, 1.55)
	surge.parallel().tween_property(clock_camera_light, "light_energy", light_energy * 0.18, 0.45)
	await surge.finished

	var snap := create_tween()
	snap.set_trans(Tween.TRANS_BACK)
	snap.set_ease(Tween.EASE_OUT)
	snap.tween_property(clock_second_hand, "rotation_degrees:y", 0.0, 0.24)
	snap.parallel().tween_property(clock_minute_hand, "rotation_degrees:y", 60.0, 0.32)
	snap.parallel().tween_property(clock_hour_hand, "rotation_degrees:y", 335.0, 0.36)
	snap.parallel().tween_property(clock_camera_light, "light_energy", light_energy, 0.55)
	snap.parallel().tween_property(view_camera, "fov", camera_fov, 0.65)
	snap.parallel().tween_property(view_camera, "position", camera_start, 0.65)
	await snap.finished
	await get_tree().create_timer(0.45).timeout
	# 之后由 _process 驱动秒针，恢复持续的一秒一格。

func _sit_at_computer_chair() -> void:
	if computer_transition_active:
		return
	if player_is_seated_at_computer:
		computer_requested.emit()
		return

	var chair := get_node_or_null("BedroomFurniture/DeskChair") as Node3D
	var seat: MeshInstance3D = null
	if chair != null:
		seat = chair.get_node_or_null("Seat") as MeshInstance3D
	if chair == null or seat == null or seat.mesh == null:
		# Keep the computer usable if a future scene variant omits the chair.
		computer_requested.emit()
		return

	computer_transition_active = true
	touch_move = Vector2.ZERO
	_reset_virtual_joystick()
	pre_computer_seat_position = player.global_position
	pre_computer_seat_rotation = player.global_rotation
	pre_computer_seat_head_position = head.position
	pre_computer_seat_pitch = pitch

	var seat_scale_y := seat.global_transform.basis.get_scale().y
	var seat_top := seat.global_position.y + seat.mesh.get_aabb().size.y * 0.5 * seat_scale_y
	var capsule := player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var capsule_half_height := 0.85
	if capsule != null and capsule.shape is CapsuleShape3D:
		capsule_half_height = (capsule.shape as CapsuleShape3D).height * 0.5
	var seated_position := chair.global_position
	seated_position.y = seat_top + capsule_half_height

	var tween := create_tween().set_parallel(true)
	tween.tween_property(player, "global_position", seated_position, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(player, "global_rotation:y", chair.global_rotation.y, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(head, "position:y", COMPUTER_SEATED_HEAD_Y, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(head, "position:z", pre_computer_seat_head_position.z - 0.035, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(head, "rotation:x", pre_computer_seat_pitch - deg_to_rad(2.5), COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(func():
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = true
		computer_transition_active = false
		computer_requested.emit()
	)

func _stand_from_computer_chair() -> void:
	if computer_transition_active or not player_is_seated_at_computer:
		return
	computer_transition_active = true
	var tween := create_tween().set_parallel(true)
	tween.tween_property(player, "global_position", pre_computer_seat_position, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(player, "global_rotation", pre_computer_seat_rotation, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(head, "position", pre_computer_seat_head_position, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(head, "rotation:x", pre_computer_seat_pitch, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(func():
		pitch = pre_computer_seat_pitch
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = false
		computer_transition_active = false
		if not mobile_controls_active and not _is_modal_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)

func _open_computer_terminal() -> void:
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

	# Keep the title bar compact enough for narrow phones while retaining the
	# same status information on desktop and tablet layouts.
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

	# TabContainer replaces the old decorative, non-interactive sidebar.
	# Its pages naturally use the available width, including portrait phones.
	var tabs := TabContainer.new()
	tabs.name = "ComputerDesktopTabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 12 if compact_layout else 14)
	desktop.add_child(tabs)

	# HOME / DESKTOP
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
	open_library_button.pressed.connect(_play_keyboard_tap)
	open_library_button.pressed.connect(func() -> void:
		tabs.current_tab = 1
	)

	# GAME LIBRARY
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
		bridge_status.text = "连接状态：当前网页尚未启用游戏窗口桥接。"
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
	start_button.pressed.connect(_play_keyboard_tap)
	start_button.pressed.connect(_start_legacy_game)

	# SYSTEM SETTINGS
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
	return bool(JavaScriptBridge.eval("!!(window.parent && window.parent.NULLROOM_GODOT_HOST && window.parent.NULLROOM_GODOT_HOST.enabled)"))

func _start_legacy_game() -> void:
	if not _is_web_game_bridge_enabled():
		return
	# The host swaps the visible iframe. Keep the desktop and seated state intact
	# so returning from DARK RUINS resumes at the computer instead of a blank UI.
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


func _notify_web_host(action: String) -> void:
	if OS.has_feature("web"):
		var script := "window.parent.postMessage({type:'nullroom-godot', action:'%s', version:1}, '*');" % action
		JavaScriptBridge.eval(script)
