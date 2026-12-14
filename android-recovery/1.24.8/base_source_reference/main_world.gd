extends Node3D

const NullRoomAuthorText = preload("res://nullroom_author_text.gd")

const MirrorFall := preload("res://mirror_story_visual.gd")
const MIRROR_UPRIGHT := 0
const MIRROR_CLOSE_GAME := 1
const MIRROR_INSPECT := 2
const MIRROR_DONE := 3
var mirror_event_stage := MIRROR_UPRIGHT
var mirror_has_fallen := false
var mirror_objective: CanvasLayer
var mirror_objective_text := ""
var mirror_crash_audio: AudioStreamPlayer
var _mirror_line := ""
var _mirror_previous_layer: int
var _mirror_previous_mode: Node.ProcessMode
var _mirror_previous_bus: StringName

const WINDOW_GLASS_LIGHT_LAYER := 17
# The west wall only opens at the window. Shadow-free outdoor scenery
# gets a dedicated camera layer; its probe and light links stay on.
const WEST_SCENERY_LAYER := 16
const WEST_SCENERY_BIT := 1 << (WEST_SCENERY_LAYER - 1)
var _west_window_bounds := AABB()
var _west_room_bounds := AABB()
const Prologue := preload("res://room_prologue.gd")
const Loading := preload("res://native_loading.gd")
const BedWake := preload("res://bed_wake_pose.gd")
const TissueShot := preload("res://bedside_tissue.gd")
const BedroomDepth := preload("res://bedroom_depth_lighting.gd")
var bedside_tissues: Node3D
var wake_tissue_busy := false
var wake_tissue_taken := false
var native_prologue_active := false
var wake_phase := "idle"
var wake_lids: ShaderMaterial
var wake_saved_joystick := false
var wake_tween: Tween
var wake_saved_character_visible := false

const DialogueUIScene := preload("res://dialogue/scenes/DialogueUI.tscn")

signal computer_requested

@export var interaction_distance: float = 2.25
@export var door_open_angle: float = -92.0
@export var walk_speed: float = 3.2
const LookSettings = preload("res://look_settings.gd")
const RoomPause = preload("res://room_pause.gd")
const NativeInterface := preload("res://native_ui_quality.gd")
const CLOUDGAZER_CAP_MASK: Texture2D = preload("res://cloudgazer_cap_mask.res")
var room_pause: RoomPause
var _default_mouse_look: float
var _default_touch_look: float
var _default_shadow_size: int
var _default_mirror_shadows: int
var graphics_quality := 1

@export var mouse_sensitivity: float = 0.0025
@export var touch_sensitivity: float = 0.004

@onready var player: CharacterBody3D = $Player
@onready var view_camera: Camera3D = $Player/Head/Camera3D
@onready var head: Node3D = $Player/Head
@onready var door_hinge: Node3D = $BedroomFurniture/RearDoor/Hinge
@onready var bedside_lamp_light: OmniLight3D = $BedsideLampLight
@onready var lamp_shade_material: StandardMaterial3D = $BedroomFurniture/LampShade.material_override as StandardMaterial3D
var mirror_reflection_surface: MeshInstance3D
var mirror_reflection_viewport: SubViewport
var mirror_reflection_camera: Camera3D
var mobile_window_exterior: Node3D
var mirror_reflection_material: ShaderMaterial
var mirror_reflection_local_plane_normal := Vector3.ZERO
var mirror_reflection_plane_normal := Vector3.ZERO
var mirror_reflection_plane_point := Vector3.ZERO
var mirror_reflection_world_corners := PackedVector3Array()
var mirror_reflection_needs_refresh := true
var mirror_reflection_update_accumulator: float = 0.0
var mirror_reflection_render_pending_frames: int = 0
var mirror_reflection_updates_requested: int = 0
const MIRROR_REFLECTION_MOBILE_UPDATE_FPS: float = 30.0
const MIRROR_REFLECTION_DESKTOP_UPDATE_FPS: float = 60.0
const MIRROR_REFLECTION_MAX_DISTANCE: float = 12.0
const MIRROR_REFLECTION_MOBILE_MIN_HEIGHT: int = 512
const MIRROR_REFLECTION_MOBILE_MAX_HEIGHT: int = 720
const MIRROR_REFLECTION_MOBILE_VIEW_SCALE: float = 0.80
const MIRROR_REFLECTION_DESKTOP_HEIGHT: int = 1024
const MIRROR_REFLECTION_MAX_WIDTH: int = 2048

# Keep the lamp at the restrained opening-scene brightness after every switch cycle.
const LAMP_ON_ENERGY: float = BedroomDepth.BEDSIDE_ON_ENERGY
const LAMP_GLOW_ON_ENERGY: float = BedroomDepth.BULB_ON_ENERGY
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
const WARDROBE_DOOR_OUTER_REVEAL_WORLD: float = 0.024
const WARDROBE_DOOR_SEAM_GAP_WORLD: float = 0.012
const WARDROBE_DOOR_FRONT_RECESS_WORLD: float = 0.018
# Door leaves occupy 1.70 m of the measured 1.96 m carcass, leaving 60 mm below and 200 mm above.
const WARDROBE_DOOR_HEIGHT_RATIO: float = 1.70 / 1.96
const BedsideDrawer = preload("res://bedside_drawer.gd")
var bedside_drawers: Array[BedsideDrawer] = []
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
# The combined desk/chair export was undersized in the room. Increase its
# horizontal footprint by about 10% and its height by about 12%; the matching
# seat/collider adjustments below keep the chair usable and planted on the floor.
const DESK_CHAIR_SET_SCALE := Vector3(2.67, 1.62, 2.75)
const DESK_CHAIR_SET_TOP_ALIGNMENT_Z := 0.573
const DESK_CHAIR_VERTICAL_FIT := 1.62 / 1.45
const DESK_CHAIR_HORIZONTAL_FIT := 1.10
const DESK_CHAIR_SEAT_HEIGHT: float = 0.547 * DESK_CHAIR_VERTICAL_FIT
const DESK_CHAIR_BACK_HEIGHT: float = 1.13 * DESK_CHAIR_VERTICAL_FIT
const DESK_CHAIR_BACK_DEPTH: float = 0.36 * DESK_CHAIR_HORIZONTAL_FIT
const COMPUTER_SET_MODEL_PATH: String = "res://assets/furniture/vintage_computer_set_20261206.glb"
# Keep the uploaded computer about 12% larger while retaining its uniform
# world-space proportions after the Desk and BedroomFurniture parent scales.
const COMPUTER_SET_SCALE := Vector3(1.1859, 0.9492, 1.1859)
# The desk surface rises in step with the combined furniture model's new Y scale.
const COMPUTER_SET_TABLETOP_Y: float = 0.82 * DESK_CHAIR_VERTICAL_FIT
# Centre the new model's measured source bounds on the desktop.
const COMPUTER_SET_ALIGNMENT_X: float = -0.0717
const COMPUTER_SET_DEPTH_ALIGNMENT_Z: float = -0.0250

const REAR_DOOR_MODEL_PATH: String = "res://assets/furniture/rear_door.glb"
const WALL_CLOCK_MODEL_PATH: String = "res://assets/furniture/optimized_wall_clock.glb"
const WINDOW_FRAME_MODEL_PATH: String = "res://assets/furniture/20261203203413_990d241e.glb"
const FULL_LENGTH_MIRROR_MODEL_PATH: String = "res://assets/furniture/full_length_mirror_optimized.glb"
const FULL_LENGTH_MIRROR_TARGET_HEIGHT: float = 2.04
const PLAYER_CHARACTER_MODEL_PATH: String = "res://assets/characters/Meshy_AI_Cloudgazer_Walk.glb"
const PLAYER_CHARACTER_MODEL_SCALE: float = 0.895
const BEDROOM_FLOOR_TOP_Y: float = 0.15
const PLAYER_CAMERA_FIRST_PERSON_POSITION := Vector3(0.0, 0.55, 0.0)
const PLAYER_CAMERA_SEATED_POSITION := Vector3(0.0, 0.50, 0.35)
const COMPUTER_CHAIR_VISUAL_TARGET_WORLD_SCALE: float = 1.55
const DESK_CHAIR_REGION_MAX_SOURCE_X: float = -0.08
const DESK_CHAIR_COMPONENT_X_TOLERANCE: float = 0.025
const DESK_CHAIR_POSITION_WELD_SCALE: float = 100000.0
const DESK_REGION_HORIZONTAL_SCALE: float = 1.18
const COMPUTER_CHAIR_STOW_DISTANCE: float = 0.42
const COMPUTER_CHAIR_PULL_SECONDS: float = 0.56
const COMPUTER_CHAIR_RETURN_SECONDS: float = 0.58
const WINDOW_EXTERIOR_GENERATOR = preload("res://window_exterior.gd")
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
var curtain_interaction_area: Area3D
var window_glass_interaction_area: Area3D
var window_interaction_count: int = 0
var mobile_world_tap_attempt_count: int = 0
var mobile_world_tap_last_screen_position := Vector2.ZERO
var window_blind_collision: CollisionShape3D
var window_blind_collision_full_height: float = 0.0
var window_blind_tween: Tween
var window_blind_lowered_position := Vector3.ZERO
var window_blind_raised_position := Vector3.ZERO
var door_frame_local_center := Vector3(0.525, 0.0, 0.0)
var clock_checked_count := 0
@onready var clock_hour_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/HourHandPivot
@onready var clock_minute_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/MinuteHandPivot
@onready var clock_second_hand: Node3D = $BedroomFurniture/WallClock/ClockHands/SecondHandPivot
var lamp_tween: Tween
var imported_lamp_material: BaseMaterial3D
var interaction_hint_tween: Tween
var current_hint_key := ""
var prompt_label: Label
var crosshair_label: Label
const RoomInk := preload("res://room_hud.gd")
var focus_ink: RoomInk
var key_ink: RoomInk
var movement_ink: RoomInk
var thumb_ink: RoomInk
var action_ink: RoomInk
var mobile_look_hint: Label
var look_hint_distance := 0.0
var computer_panel: PanelContainer
var computer_launch_button: Button
var computer_screen_material: BaseMaterial3D
var computer_screen_light: OmniLight3D
var computer_screen_tween: Tween
var computer_screen_light_tween: Tween
var computer_screen_shader_material: ShaderMaterial
var computer_screen_overlay: MeshInstance3D
var computer_desktop_preview: SubViewport
var computer_screen_is_on := false
var touch_move := Vector2.ZERO
var computer_transition_active := false
var computer_transition_tween: Tween
var player_is_seated_at_computer := false
var computer_return_pending := false
const NATIVE_DARK_RUINS_PATH := "res://minigames/dark_ruins/game/main.tscn"
var native_dark_ruins: Node
var native_dark_ruins_layer: CanvasLayer
var native_dark_ruins_display: SubViewportContainer
var native_dark_ruins_view: SubViewport
var native_ui_enabled := true
var native_room_processing: Node.ProcessMode
var native_room_disable_3d := false
var _loading_room_viewport: Viewport
var _loading_room_shade: ColorRect
var native_desktop_render_mask := -1
signal native_dark_ruins_result(result: String, level: int)
var computer_seat_pose_valid := false
var computer_seated_position := Vector3.ZERO
var computer_seated_rotation := Vector3.ZERO
var computer_seated_head_position := Vector3.ZERO
var computer_seated_pitch := 0.0
var pre_computer_seat_position := Vector3.ZERO
var pre_computer_seat_rotation := Vector3.ZERO
var pre_computer_seat_head_position := Vector3.ZERO
var pre_computer_seat_pitch := 0.0
var computer_ui: Dictionary = {}
var computer_page_name := "home"
var computer_clock_timer: Timer
var computer_open_tween: Tween
var computer_font: Font
# Computer desktop palette: classic Windows 95/98 system colours.
const COMPUTER_UI_BASE := Color(0.0, 0.502, 0.502, 1.0)      # desktop teal
const COMPUTER_UI_BAR := Color(0.753, 0.753, 0.753, 1.0)     # button face / window silver
const COMPUTER_UI_WINDOW := Color(0.753, 0.753, 0.753, 1.0)
const COMPUTER_UI_BORDER := Color(0.502, 0.502, 0.502, 1.0)  # shadow grey
const COMPUTER_UI_ACCENT := Color(0.0, 0.0, 0.502, 1.0)      # title-bar navy (section captions)
const COMPUTER_UI_AMBER := Color(0.502, 0.376, 0.0, 1.0)
const COMPUTER_UI_TEXT := Color(0.0, 0.0, 0.0, 1.0)
const COMPUTER_UI_MUTED := Color(0.376, 0.376, 0.376, 1.0)
const COMPUTER_UI_GOOD := Color(0.0, 0.502, 0.0, 1.0)
const COMPUTER_UI_WARN := Color(0.627, 0.376, 0.0, 1.0)
const COMPUTER_UI_DANGER := Color(0.627, 0.0, 0.0, 1.0)
const COMPUTER_TASKBAR_HEIGHT := 36.0
const COMPUTER_PAGE_ORDER := ["home", "library", "settings", "power"]
const COMPUTER_PAGE_TITLES := {"home": "桌面", "library": "游戏库", "settings": "系统设置", "power": "关机"}
const COMPUTER_SCANLINE_SHADER := "shader_type canvas_item;\nuniform float line_strength = 0.035;\nuniform float vignette_strength = 0.28;\nvoid fragment() {\nfloat scan = 0.5 + 0.5 * sin(UV.y * 120.0 * 6.28318);\nfloat dark_line = (1.0 - scan) * line_strength;\nfloat edge = distance(UV, vec2(0.5));\nfloat vignette = smoothstep(0.38, 0.95, edge) * vignette_strength;\nCOLOR = vec4(0.0, 0.0, 0.0, clamp(dark_line + vignette, 0.0, 0.8));\n}\n"
var joystick_touch_index := -1
var look_touch_index := -1
var look_last_position := Vector2.ZERO
var mobile_touch_roles: Dictionary = {}
var mobile_world_tap_count: int = 0
var mobile_world_tap_last_target_name: String = ""
var mobile_controls_active := false
var e2e_telemetry_enabled := false
var startup_started_at_msec: int = 0
const CloudgazerGait = preload("res://cloudgazer_gait.gd")
var player_character_root: Node3D
var player_character_animation_player: AnimationPlayer
var player_character_skeleton: Skeleton3D
var player_character_walk_animation_name: String = "Walk"
var player_character_is_walking: bool = false
var pre_computer_seat_camera_position := PLAYER_CAMERA_FIRST_PERSON_POSITION
var computer_seated_camera_position := PLAYER_CAMERA_SEATED_POSITION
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
var force_mobile_asset_budget_for_tests := false
var look_target_refresh_timer := 0.0
var cached_look_target: Node
var interaction_request_pending := false
var pending_interaction_target: Node
var interaction_aim_shape: CapsuleShape3D
var interaction_aim_query: PhysicsShapeQueryParameters3D
var e2e_telemetry_elapsed := 0.0
var interface_theme: Theme
var dialogue_ui: DialogueUI
var room_dialogue_body: RichTextLabel
var room_dialogue_context: Label
var dialogue_owns_room_input := false
var room_caption_layer: DialogueUI
var room_caption_card: PanelContainer
var room_caption_text: RichTextLabel
var room_caption_footer: Label
var room_caption_fade: Tween
var room_caption_context := ""
var dialogue_previous_joystick_visible: bool = true
var dialogue_previous_interaction_button_visible: bool = true
var dialogue_previous_interaction_button_disabled: bool = false
var joystick_base: Panel
var joystick_knob: Panel
var interaction_button: Button
var interaction_attempt_count: int = 0
var interaction_button_touch_count: int = 0
var interaction_last_target_name: String = ""
var window_blind_toggle_count: int = 0
const JOYSTICK_RADIUS: float = 58.0
const FURNITURE_REACH: float = 1.0
const COMPUTER_DESK_REACH: float = 1.10
const MOBILE_LOOK_JUMP_CHECK_PIXELS: float = 240.0
const CURTAIN_RAISED_HOTSPOT_HEIGHT: float = 0.30
const CJK_UI_FONT_PATH: String = "res://assets/fonts/null_room_cjk_ui_subset.ttf"
const COMPUTER_SEAT_TRANSITION_SECONDS: float = 0.72
const FOOTSTEP_INTERVAL_MIN: float = 0.42
const FOOTSTEP_INTERVAL_MAX: float = 0.56
const MOBILE_COMPUTER_TRIANGLE_BUDGET: int = 550000
const MOBILE_DESK_CHAIR_TRIANGLE_BUDGET: int = 180000
const MOBILE_MIRROR_TRIANGLE_BUDGET: int = 200000
const OPTIMIZED_MIRROR_TRIANGLES: int = 191950
const LOOK_TARGET_REFRESH_INTERVAL: float = 0.10
# The capsule centre sits half a capsule above the seat; this places the camera eye 0.74 m above the seat.
const COMPUTER_SEATED_HEAD_Y: float = -0.61
var pitch := deg_to_rad(-3.0)
var room_audio_players: Dictionary = {}
var room_audio_unlocked := false
enum WorldAudioMode { BEDROOM, COMPUTER, MINIGAME }
const BEDROOM_AUDIO_BUS := "NULL_ROOM_Bedroom"
var world_audio_mode := WorldAudioMode.BEDROOM
var minigame_audio_active := false
var master_muted_before_minigame := false
var web_game_audio_poll := 0.0
var footstep_timer := 0.0
var footstep_motion_grace: float = 0.0
var room_sfx_cutoff_timer: Timer
var active_room_sfx_name := ""
var footstep_variant := 0
var real_footstep_clips: Array[AudioStream] = []
var footstep_was_moving := false
var audio_resume_poll := 0.0
var safe_spawn_position := Vector3.ZERO
const FALL_RECOVERY_Y := -3.0

# Preserve original recorded Foley. Use independent movement and interaction channels.
# Add 6.0206 dB to double the original linear signal amplitude while
# preserving the relative balance between the room's audio tracks.
const ROOM_AUDIO_GAIN_DOUBLING_DB: float = 6.0206

const ROOM_AUDIO_FILES := {
	# Restore the original recordings from the project's source audio set.
	# Original MP3 is retained as fallback; Web export also extracts genuine recorded impacts.
	"ambient": "res://Audio/BedroomFoley/ambient.ogg",
	"computer_idle": "res://Audio/BedroomFoley/computer_idle.ogg",
	"footsteps": "res://Audio/NULL_ROOM_Audio/freesound_community-footsteps-on-wooden-floor-26822 (1).mp3",
	"wardrobe": "res://Audio/BedroomFoley/wardrobe.wav",
	"door_lock": "res://Audio/BedroomFoley/door_lock.wav",
	"lamp_switch": "res://Audio/BedroomFoley/lamp_switch.wav",
	"clock": "res://Audio/BedroomFoley/clock.ogg",
	"drawer": "res://Audio/BedroomFoley/drawer.wav",
	"keyboard": "res://Audio/BedroomFoley/keyboard.wav",
	"keyboard_b": "res://Audio/BedroomFoley/keyboard_b.wav",
	"keyboard_c": "res://Audio/BedroomFoley/keyboard_c.wav",
	"mirror": "res://Audio/BedroomFoley/mirror.wav",
	"wardrobe_close": "res://Audio/BedroomFoley/wardrobe_close.wav",
	"chair_pull": "res://Audio/BedroomFoley/chair_pull.wav",
	"chair_push": "res://Audio/BedroomFoley/chair_push.wav",
	"curtain_raise": "res://Audio/BedroomFoley/curtain_raise.wav",
	"curtain_lower": "res://Audio/BedroomFoley/curtain_lower.wav"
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
	for piece in ["UpperDrawer", "LowerDrawer"]:
		var panel := cabinet.find_child(piece, true, false) as MeshInstance3D
		if panel == null:
			push_error("Missing articulated bedside cabinet mesh: " + piece)
			continue
		var drawer := BedsideDrawer.new()
		drawer.name = piece + "Slide"
		collision_body.add_child(drawer)
		drawer.mount(panel)
		drawer.slide_finished.connect(_on_bedside_drawer_slide_finished)
		bedside_drawers.append(drawer)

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

func _setup_bedside_tissues() -> void:
	var furniture := get_node("BedroomFurniture") as Node3D
	var cabinet := furniture.get_node_or_null("OptimizedNightstandModel") as Node3D
	if cabinet == null:
		return
	var box_bounds := _compute_visible_mesh_bounds_in_space([cabinet], self)
	if box_bounds.size.length_squared() < 0.001:
		return
	bedside_tissues = TissueShot.new()
	bedside_tissues.name = "BedsideTissues"
	furniture.add_child(bedside_tissues)
	# Real GLB dimensions are in meters; do not squash them with room furniture.
	bedside_tissues.top_level = true
	var top := to_global(Vector3(box_bounds.get_center().x - 0.042, box_bounds.end.y + 0.002, box_bounds.end.z - 0.094))
	bedside_tissues.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-9.0)), top)


func _count_mesh_triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	# Imported GLBs store the surface lengths as metadata. Reading whole
	# surfaces only to count faces can copy index and vertex data at startup.
	var imported_mesh := mesh as ArrayMesh
	if imported_mesh == null:
		# Primitive meshes do not expose ArrayMesh surface metadata to scripts.
		return int(mesh.get_faces().size() / 3)
	var triangles := 0
	for surface_index in range(imported_mesh.get_surface_count()):
		if imported_mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var element_count := imported_mesh.surface_get_array_index_len(surface_index)
		if element_count <= 0:
			element_count = imported_mesh.surface_get_array_len(surface_index)
		triangles += int(element_count / 3)
	return triangles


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
		if mesh_instance != null:
			triangle_count += _count_mesh_triangles(mesh_instance.mesh)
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
		if mesh_instance != null:
			book_stack_triangle_count += _count_mesh_triangles(mesh_instance.mesh)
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


func _get_desk_chair_model_path() -> String:
	if _should_use_mobile_asset_budget():
		return DESK_CHAIR_SET_MOBILE_MODEL_PATH
	# High normally uses the bundled original. Older Web exports may lack it.
	if ResourceLoader.exists(DESK_CHAIR_SET_MODEL_PATH):
		return DESK_CHAIR_SET_MODEL_PATH
	return DESK_CHAIR_SET_MOBILE_MODEL_PATH


func _setup_imported_desk_chair_set_visual() -> void:
	var selected_model_path := _get_desk_chair_model_path()
	var use_mobile_asset := selected_model_path == DESK_CHAIR_SET_MOBILE_MODEL_PATH
	# Keep the procedural visible fallback until a valid replacement exists.
	var desk := get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var chair := get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
	if desk == null or chair == null:
		push_error("Desk/chair integration requires the original desk and chair physics bodies.")
		return
	if not ResourceLoader.exists(selected_model_path):
		push_error("Required desk/chair model is missing: " + selected_model_path + ". Keeping original furniture visible.")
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
			if mesh_instance != null:
				mobile_triangle_count += _count_mesh_triangles(mesh_instance.mesh)
		if mobile_triangle_count <= 0 or mobile_triangle_count > MOBILE_DESK_CHAIR_TRIANGLE_BUDGET:
			imported_set.free()
			push_error("Simplified mobile desk/chair export rejected by geometry budget (%d / %d triangles); keeping original furniture visible." % [
				mobile_triangle_count, MOBILE_DESK_CHAIR_TRIANGLE_BUDGET
			])
			return
	if not _adjust_imported_desk_chair_regions(imported_set):
		imported_set.free()
		push_error("Desk/chair GLB does not expose the expected desk/chair regions; refusing an unadjusted furniture set.")
		return
	var seat_node := chair.get_node_or_null("Seat")
	var seat_marker := seat_node as Marker3D
	if seat_marker == null:
		var legacy_seat_mesh := seat_node as MeshInstance3D
		if legacy_seat_mesh == null or legacy_seat_mesh.mesh == null:
			imported_set.free()
			push_error("Original chair seat anchor is missing; keeping original furniture visible.")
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
	return graphics_quality != 2 and (force_mobile_asset_budget_for_tests or OS.has_feature("web") or OS.has_feature("mobile"))


func _setup_imported_full_length_mirror_visual() -> void:
	# Disable the obsolete placeholder first. Keep the mirror root, interaction
	# area and reflection probe; only the visual meshes are replaced.
	var mirror_root := get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	var legacy_frame := get_node_or_null("BedroomFurniture/FullLengthMirror/Frame") as MeshInstance3D
	var legacy_glass := get_node_or_null("BedroomFurniture/FullLengthMirror/Glass") as MeshInstance3D
	if mirror_root == null or legacy_frame == null or legacy_glass == null:
		push_error("Optimized mirror integration requires the original mirror root, frame and glass nodes.")
		return
	# Keep the live reflection available even when the optimized model is rejected by the mobile asset budget.
	mirror_reflection_surface = legacy_glass
	# Keep the original mirror visible until the replacement has passed every
	# load/budget/geometry check. A mobile-budget rejection must never leave a
	# blank wall where the mirror used to be.
	if _should_use_mobile_asset_budget() and OPTIMIZED_MIRROR_TRIANGLES > MOBILE_MIRROR_TRIANGLE_BUDGET:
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
	mirror_reflection_surface = mirror_surface
	legacy_frame.visible = false
	legacy_glass.visible = false

	print("Optimized full-length mirror loaded: source bounds=%s, uniform scale=%.4f, frame triangles=%d, mirror triangles=%d, generated_glass=%s" % [
		str(source_bounds.size),
		uniform_scale,
		_count_mesh_triangles(ornate_frame.mesh),
		_count_mesh_triangles(mirror_surface.mesh),
		str(mirror_surface.name == "GeneratedMirrorGlassSurface")
	])


func _set_geometry_layer_recursive(node: Node, layer_mask: int) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).layers = layer_mask
	for child in node.get_children():
		_set_geometry_layer_recursive(child, layer_mask)


func _mirror_reflect_vector(vector: Vector3, plane_normal: Vector3) -> Vector3:
	return vector - 2.0 * plane_normal * vector.dot(plane_normal)


func _cache_mirror_reflection_plane() -> bool:
	if mirror_reflection_surface == null or not is_instance_valid(mirror_reflection_surface) or mirror_reflection_surface.mesh == null:
		return false
	var faces := mirror_reflection_surface.mesh.get_faces()
	if faces.size() < 3:
		return false

	# Imported GLBs do not always store the glass in local +Z. Find the broad
	# planar face from the mesh triangles, then transform its normal correctly.
	# Assuming global_basis.z here makes some rotated GLB panes use a tangent
	# direction as their reflection plane normal.
	var best_local_normal := Vector3.ZERO
	var best_face_area_squared := 0.0
	for face_index in range(0, faces.size() - 2, 3):
		var face_normal := (faces[face_index + 1] - faces[face_index]).cross(
			faces[face_index + 2] - faces[face_index]
		)
		var face_area_squared := face_normal.length_squared()
		if face_area_squared > best_face_area_squared:
			best_face_area_squared = face_area_squared
			best_local_normal = face_normal.normalized()
	if best_local_normal.length_squared() < 0.99:
		return false

	var normal_transform := mirror_reflection_surface.global_transform.basis.inverse().transposed()
	var world_normal := (normal_transform * best_local_normal).normalized()
	var mirror_root := get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	if mirror_root == null or world_normal.length_squared() < 0.99:
		return false
	var intended_front := mirror_root.global_basis.z.normalized()
	if absf(world_normal.dot(intended_front)) < 0.85:
		push_error("Mirror glass mesh normal does not align with the mirror's intended front direction.")
		return false
	if world_normal.dot(intended_front) < 0.0:
		best_local_normal = -best_local_normal
		world_normal = -world_normal

	mirror_reflection_local_plane_normal = best_local_normal
	mirror_reflection_plane_normal = world_normal
	var bounds := mirror_reflection_surface.get_aabb()
	mirror_reflection_plane_point = mirror_reflection_surface.to_global(bounds.get_center())
	mirror_reflection_world_corners.clear()
	for index in range(8):
		mirror_reflection_world_corners.append(mirror_reflection_surface.to_global(bounds.get_endpoint(index)))
	print("Mirror plane cached from glass geometry: point=%s normal=%s" % [
		str(mirror_reflection_plane_point), str(mirror_reflection_plane_normal)
	])
	return true


func _get_mirror_reflection_plane_normal() -> Vector3:
	return mirror_reflection_plane_normal


func _get_mirror_reflection_plane_point() -> Vector3:
	return mirror_reflection_plane_point


func _setup_live_mirror_reflection() -> void:
	if mirror_reflection_surface == null or not is_instance_valid(mirror_reflection_surface) or mirror_reflection_surface.mesh == null:
		push_warning("Live mirror reflection was skipped because no valid mirror glass surface is available.")
		return
	if not _cache_mirror_reflection_plane():
		push_error("Live mirror reflection was skipped because its physical glass plane could not be derived from mesh geometry.")
		return
	var mirror_root := get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	if mirror_root == null:
		push_warning("Live mirror reflection was skipped because the full-length mirror root is missing.")
		return
	var main_viewport := get_viewport()
	if main_viewport == null or main_viewport.world_3d == null:
		push_warning("Live mirror reflection was skipped because the main World3D is not ready.")
		return

	# Keep every mirror mesh visible to the player camera, but exclude the entire mirror from its own reflection camera.
	_set_geometry_layer_recursive(mirror_root, 2)
	mirror_reflection_surface.layers = 2
	mirror_reflection_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mirror_reflection_surface.set_meta("uses_live_planar_reflection", true)

	# The mirror is mounted on the right wall. The reflected camera sits behind the mirror plane, so
	# the backing wall must be excluded from that camera or it would completely occlude the room.
	var right_wall_visual := get_node_or_null("Room/RightWall/Mesh") as MeshInstance3D
	if right_wall_visual != null:
		right_wall_visual.layers = 8

	# The projector viewport must use the player's viewport aspect ratio. The
	# mirror aperture is mapped into this image by projected world coordinates,
	# not by stretching the entire camera image over fixed 0..1 UVs.
	mirror_reflection_viewport = SubViewport.new()
	mirror_reflection_viewport.name = "MirrorReflectionViewport"
	_default_mirror_shadows = mirror_reflection_viewport.positional_shadow_atlas_size
	mirror_reflection_viewport.size = _get_mirror_reflection_target_size(main_viewport.get_visible_rect().size)
	if _should_use_mobile_asset_budget():
		mirror_reflection_viewport.positional_shadow_atlas_size = 256 if graphics_quality == 0 else 512
	mirror_reflection_viewport.own_world_3d = false
	mirror_reflection_viewport.world_3d = main_viewport.world_3d
	# RD (Android Mobile and Forward+) consumes linear light. Keep the
	# reflection target linear there, rather than treating an sRGB frame
	# as scene light and sending it through display conversion again.
	var reflection_uses_linear:=RenderingServer.get_current_rendering_method()!="gl_compatibility"
	mirror_reflection_viewport.use_hdr_2d=reflection_uses_linear
	mirror_reflection_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	mirror_reflection_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(mirror_reflection_viewport)
	main_viewport.size_changed.connect(_sync_mirror_reflection_viewport_size)
	call_deferred("_sync_mirror_reflection_viewport_size")

	mirror_reflection_camera = Camera3D.new()
	mirror_reflection_camera.name = "MirrorReflectionCamera"
	mirror_reflection_camera.current = true
	mirror_reflection_camera.projection = view_camera.projection
	mirror_reflection_camera.fov = view_camera.fov
	mirror_reflection_camera.size = view_camera.size
	mirror_reflection_camera.keep_aspect = view_camera.keep_aspect
	mirror_reflection_camera.frustum_offset = view_camera.frustum_offset
	mirror_reflection_camera.h_offset = view_camera.h_offset
	mirror_reflection_camera.v_offset = view_camera.v_offset
	mirror_reflection_camera.near = 0.05
	mirror_reflection_camera.far = maxf(view_camera.far, MIRROR_REFLECTION_MAX_DISTANCE + 4.0)
	# Exclude layer 2 (the mirror itself) and layer 4 (the wall directly behind it).
	mirror_reflection_camera.cull_mask = 0xFFFFF & ~((1 << 1) | (1 << 3))
	mirror_reflection_viewport.add_child(mirror_reflection_camera)
	# Register the camera after it enters its own viewport; each Viewport has a separate active-camera slot.
	mirror_reflection_camera.make_current()
	if mirror_reflection_viewport.get_camera_3d() != mirror_reflection_camera:
		push_error("Live mirror camera failed to become active for its SubViewport.")
		mirror_reflection_viewport.queue_free()
		mirror_reflection_viewport = null
		mirror_reflection_camera = null
		return

	# Project every mirror fragment through the reflected camera. This keeps a
	# fixed point on the physical mirror tied to the same reflected world point
	# when the player only turns their head or camera in place.
	var reflection_shader := Shader.new()
	reflection_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D reflection_texture : filter_linear, repeat_disable;
uniform mat4 reflection_projection;
uniform mat4 reflection_view;
uniform bool reflection_capture_is_linear = false;
uniform float mirror_reflectance : hint_range(0.0, 1.0) = 0.81;
uniform vec3 outside_frustum_color = vec3(0.008, 0.006, 0.005);

varying vec4 reflection_clip_position;

void vertex() {
	vec4 world_position = MODEL_MATRIX * vec4(VERTEX, 1.0);
	reflection_clip_position = reflection_projection * reflection_view * world_position;
}

vec3 mirror_srgb_decode(vec3 c) {
	return mix(c / 12.92, pow(max((c + 0.055) / 1.055, vec3(0.0)), vec3(2.4)), step(vec3(0.04045),c));
}
vec3 mirror_srgb_encode(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c,vec3(0.0)),vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308),c));
}
void fragment() {
	if (reflection_clip_position.w <= 0.00001) {
		ALBEDO = outside_frustum_color;
	} else {
		vec2 ndc = reflection_clip_position.xy / reflection_clip_position.w;
		// The reflected camera basis already reverses the horizontal axis.
		// Do not flip U again here: that would cancel the physical mirror reversal.
		vec2 reflection_uv = vec2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
		if (reflection_uv.x < 0.0 || reflection_uv.x > 1.0 || reflection_uv.y < 0.0 || reflection_uv.y > 1.0) {
			ALBEDO = outside_frustum_color;
		} else {
			vec3 raw_sample = max(texture(reflection_texture, reflection_uv).rgb, vec3(0.0));
			vec3 reflection_linear = reflection_capture_is_linear ? raw_sample : mirror_srgb_decode(raw_sample);
			// Attenuate the reflected light, without a white fill or a blur.
			vec3 reflected = reflection_linear * mirror_reflectance;
			ALBEDO = OUTPUT_IS_SRGB ? mirror_srgb_encode(reflected) : reflected;
		}
	}
}
"""
	mirror_reflection_material = ShaderMaterial.new()
	mirror_reflection_material.shader = reflection_shader
	mirror_reflection_material.set_shader_parameter("reflection_texture", mirror_reflection_viewport.get_texture())
	mirror_reflection_material.set_shader_parameter("reflection_capture_is_linear",reflection_uses_linear)
	mirror_reflection_material.set_shader_parameter("mirror_reflectance",.81)
	# Seed valid matrices immediately. The normal per-frame update replaces
	# these with the reflected camera pose whenever the mirror enters view.
	# This also keeps the material fully initialized before the first render.
	mirror_reflection_material.set_shader_parameter("reflection_projection", mirror_reflection_camera.get_camera_projection())
	mirror_reflection_material.set_shader_parameter("reflection_view", mirror_reflection_camera.global_transform.affine_inverse())
	mirror_reflection_surface.material_override = mirror_reflection_material
	mirror_reflection_surface.set_meta("uses_projective_reflection", true)
	mirror_reflection_surface.set_meta("mirror_horizontal_uv_flip", false)
	mirror_reflection_surface.set_meta("mirror_camera_reverses_horizontal_axis", true)
	mirror_reflection_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	print("Live projective mirror ready: viewport=%s, world=%s" % [str(mirror_reflection_viewport.size), str(mirror_reflection_viewport.world_3d != null)])


func _get_mirror_reflection_target_size(main_size: Vector2) -> Vector2i:
	if graphics_quality == 2:
		# Never undersample the window or make a small desktop window's
		# supersampled mirror worse than the medium preset.
		var pixels:=Vector2(get_window().size)
		var ratio:=maxf(1.0,MIRROR_REFLECTION_DESKTOP_HEIGHT/maxf(2.0,pixels.y))
		return Vector2i((pixels*ratio).round())
	# A full-frame projector needs more pixels than the visible pane: only
	# part of this target falls on the glass. Match or exceed Web's 72% main
	# 3D buffer at common phone resolutions while keeping a hardware-safe cap.
	var target_height := float(MIRROR_REFLECTION_DESKTOP_HEIGHT)
	if _should_use_mobile_asset_budget():
		target_height = clampf(
			main_size.y * MIRROR_REFLECTION_MOBILE_VIEW_SCALE,
			MIRROR_REFLECTION_MOBILE_MIN_HEIGHT,
			MIRROR_REFLECTION_MOBILE_MAX_HEIGHT
		)
	var aspect := maxf(1.0, main_size.x) / maxf(1.0, main_size.y)
	# Reduce both dimensions together on very wide screens; clamping just
	# width would warp the reflected lens and geometry.
	target_height = minf(target_height, MIRROR_REFLECTION_MAX_WIDTH / aspect)
	if graphics_quality == 0:
		target_height *= .72
	return Vector2i(maxi(2, roundi(target_height * aspect)), maxi(2, roundi(target_height)))


func _sync_mirror_reflection_viewport_size() -> void:
	if mirror_reflection_viewport == null or not is_instance_valid(mirror_reflection_viewport):
		return
	var main_viewport := get_viewport()
	if main_viewport == null:
		return
	var main_size := main_viewport.get_visible_rect().size
	if main_size.x < 2.0 or main_size.y < 2.0:
		return
	var target_size := _get_mirror_reflection_target_size(main_size)
	if mirror_reflection_viewport.size != target_size:
		mirror_reflection_viewport.size = target_size
		# The render and projector uniform must change together, not while
		# the material is still sampling the previous frame.
		mirror_reflection_needs_refresh = true


func _is_mirror_reflection_surface_in_view() -> bool:
	if view_camera == null or mirror_reflection_surface == null or not is_instance_valid(mirror_reflection_surface):
		return false
	# A close, oblique view can show a patch strictly inside the glass with
	# both the centre and every corner offscreen. Reject only if the entire
	# pane lies outside one frustum plane, never on point samples alone.
	if view_camera.is_position_in_frustum(mirror_reflection_plane_point):
		return true
	for plane: Plane in view_camera.get_frustum():
		var outside := true
		for corner in mirror_reflection_world_corners:
			if plane.distance_to(corner) <= 0.0:
				outside = false
				break
		if outside:
			return false
	return true


func _pause_mirror_reflection() -> void:
	mirror_reflection_update_accumulator = 0.0
	mirror_reflection_render_pending_frames = 0
	mirror_reflection_needs_refresh = true
	mirror_reflection_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _update_mirror_reflection_camera(delta: float, force_render: bool = false) -> bool:
	if mirror_has_fallen:
		return false
	if mirror_reflection_viewport == null or mirror_reflection_camera == null or mirror_reflection_surface == null:
		return false
	if not is_instance_valid(mirror_reflection_viewport) or not is_instance_valid(mirror_reflection_camera) or not is_instance_valid(mirror_reflection_surface):
		return false

	var plane_point := mirror_reflection_plane_point
	var plane_normal := mirror_reflection_plane_normal
	if plane_normal.length_squared() < 0.99:
		_pause_mirror_reflection()
		return false

	var source_position := view_camera.global_position
	var signed_distance := (source_position - plane_point).dot(plane_normal)
	if (
		signed_distance <= 0.05
		or source_position.distance_squared_to(plane_point) > MIRROR_REFLECTION_MAX_DISTANCE * MIRROR_REFLECTION_MAX_DISTANCE
		or (not force_render and not _is_mirror_reflection_surface_in_view())
	):
		_pause_mirror_reflection()
		return false

	var target_update_fps := MIRROR_REFLECTION_MOBILE_UPDATE_FPS if _should_use_mobile_asset_budget() else MIRROR_REFLECTION_DESKTOP_UPDATE_FPS
	var update_interval := 1.0 / maxf(target_update_fps, 1.0)
	mirror_reflection_update_accumulator += maxf(delta, 0.0)
	if not force_render and not mirror_reflection_needs_refresh and mirror_reflection_update_accumulator < update_interval:
		return true
	mirror_reflection_update_accumulator = fposmod(mirror_reflection_update_accumulator, update_interval)

	# A physical mirror uses the exact reflected eye position and viewing
	# direction. Do not aim the virtual camera at a synthetic player model:
	# the reflection must remain a projection of the live room scene.
	var reflected_position := source_position - 2.0 * signed_distance * plane_normal
	var source_basis := view_camera.global_basis.orthonormalized()
	var source_forward := (-source_basis.z).normalized()
	var source_up := source_basis.y.normalized()
	var reflected_forward := _mirror_reflect_vector(source_forward, plane_normal).normalized()
	var reflected_up_from_plane := _mirror_reflect_vector(source_up, plane_normal).normalized()

	# Reflection reverses handedness. Reverse the camera's horizontal axis
	# exactly once so the physical left/right mirror reversal is preserved.
	var reflected_right := -_mirror_reflect_vector(source_basis.x, plane_normal).normalized()
	if reflected_right.length_squared() < 0.99 or reflected_up_from_plane.length_squared() < 0.99:
		_pause_mirror_reflection()
		return false

	var reflected_up := reflected_right.cross(reflected_forward).normalized()
	if reflected_up.length_squared() < 0.99 or reflected_up.dot(reflected_up_from_plane) < 0.999:
		_pause_mirror_reflection()
		return false

	var reflected_basis := Basis(reflected_right, reflected_up, -reflected_forward).orthonormalized()
	var reflected_transform := Transform3D(reflected_basis, reflected_position)
	mirror_reflection_camera.global_transform = reflected_transform

	# Keep the player's lens unchanged at every distance. The projective shader
	# maps the mirror through this same fixed-lens camera, avoiding artificial zoom.
	mirror_reflection_camera.projection = view_camera.projection
	mirror_reflection_camera.fov = view_camera.fov
	mirror_reflection_camera.size = view_camera.size
	mirror_reflection_camera.keep_aspect = view_camera.keep_aspect
	mirror_reflection_camera.frustum_offset = view_camera.frustum_offset
	mirror_reflection_camera.h_offset = view_camera.h_offset
	mirror_reflection_camera.v_offset = view_camera.v_offset
	var reflection_view := reflected_transform.affine_inverse()
	if mirror_reflection_material != null and is_instance_valid(mirror_reflection_material):
		mirror_reflection_material.set_shader_parameter("reflection_projection", mirror_reflection_camera.get_camera_projection())
		mirror_reflection_material.set_shader_parameter("reflection_view", reflection_view)

	# Refresh the whole room even with a stationary player: the curtain, lamps,
	# clock and doors can still move or change. Never render a hidden mirror.
	mirror_reflection_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	mirror_reflection_needs_refresh = false
	mirror_reflection_render_pending_frames = 1
	mirror_reflection_updates_requested += 1
	return true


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
	world_x_scale: float,
	world_y_scale: float,
	world_z_scale: float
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

	# Keep a real reveal at both outer edges and a small centre gap. The prior
	# -12 mm seam overlapped the leaves and pushed their side edges into the
	# carcass trim. Convert visible-world clearances back to model-root units.
	var target_outer_reveal_model := WARDROBE_DOOR_OUTER_REVEAL_WORLD / maxf(world_x_scale, 0.001)
	var target_seam_gap_model := WARDROBE_DOOR_SEAM_GAP_WORLD / maxf(world_x_scale, 0.001)
	var target_leaf_width := (
		carcass_bounds.size.x - 2.0 * target_outer_reveal_model - target_seam_gap_model
	) * 0.5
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
	var left_model_delta := Vector3(
		carcass_bounds.position.x + target_outer_reveal_model - scaled_left.position.x,
		0.0,
		0.0
	)
	var right_model_delta := Vector3(
		carcass_bounds.end.x - target_outer_reveal_model - scaled_right.end.x,
		0.0,
		0.0
	)
	left_leaf.position += left_pivot.transform.basis.inverse() * left_model_delta
	right_leaf.position += right_pivot.transform.basis.inverse() * right_model_delta

	# Positive Z is the cabinet front. Keep the outer door face only 18 mm
	# behind the carcass front plane; the previous 80 mm recess buried the doors.
	var fitted_left := _wardrobe_mesh_bounds_in_model(model_root, left_leaf)
	var fitted_right := _wardrobe_mesh_bounds_in_model(model_root, right_leaf)
	var target_front_recess_model := WARDROBE_DOOR_FRONT_RECESS_WORLD / maxf(world_z_scale, 0.001)
	var target_door_back_z_left := carcass_bounds.end.z - fitted_left.size.z - target_front_recess_model
	var target_door_back_z_right := carcass_bounds.end.z - fitted_right.size.z - target_front_recess_model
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
	# Require the complete door panel to retain the new shallow 18 mm recess.
	var fitted_front_alignment_left := fitted_left_bounds.end.z - carcass_bounds.end.z
	var fitted_front_alignment_right := fitted_right_bounds.end.z - carcass_bounds.end.z
	print("Wardrobe fit: seam=%.4f outer_gaps=%.4f/%.4f vertical_reveals bottom=%.4f/%.4f top=%.4f/%.4f front_alignment=%.4f/%.4f scale=%.4f/%.4f" % [
		fitted_gap, left_outer_gap, right_outer_gap,
		left_bottom_reveal, right_bottom_reveal, left_top_reveal, right_top_reveal,
		fitted_front_alignment_left, fitted_front_alignment_right,
		left_width_ratio, right_width_ratio
	])
	return (
		absf(fitted_gap - target_seam_gap_model) <= 0.0015
		and absf(left_outer_gap - target_outer_reveal_model) <= 0.0015
		and absf(right_outer_gap - target_outer_reveal_model) <= 0.0015
		and absf(left_bottom_reveal - target_bottom_reveal_model) <= 0.0015
		and absf(right_bottom_reveal - target_bottom_reveal_model) <= 0.0015
		and absf(left_top_reveal - right_top_reveal) <= 0.0015
		and absf(left_top_reveal - expected_top_reveal) <= 0.002
		and absf(right_top_reveal - expected_top_reveal) <= 0.002
		and left_top_reveal > 0.08
		and absf(fitted_front_alignment_left + target_front_recess_model) <= 0.0015
		and absf(fitted_front_alignment_right + target_front_recess_model) <= 0.0015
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
	var wardrobe_world_x_scale := WARDROBE_MODEL_SCALE.x * wardrobe.global_transform.basis.x.length()
	var wardrobe_world_y_scale := WARDROBE_MODEL_SCALE.y * wardrobe.global_transform.basis.y.length()
	var wardrobe_world_z_scale := WARDROBE_MODEL_SCALE.z * wardrobe.global_transform.basis.z.length()
	if not _fit_wardrobe_doors_to_carcass(
		imported_root,
		carcass_model_bounds,
		left_pivot,
		right_pivot,
		wardrobe_world_x_scale,
		wardrobe_world_y_scale,
		wardrobe_world_z_scale
	):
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
	# The outside view is a flat night backdrop, not a glowing sphere.
	# Remove moon/sphere props from both the original scenery and imported frame.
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
			# Lights are not moon props. Keep them out of the generated-prop cleanup.
			if not (candidate is Light3D) and str(candidate.name).to_lower().contains("moon") and not remove_nodes.has(candidate):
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


func _ensure_cinematic_window_fill_lights() -> void:
	# Keep the cool window fills separate from generated moon props. The cleanup
	# above may remove obsolete mesh placeholders, but must never remove lighting.
	var window_fill := get_node_or_null("WindowMoonFillLight") as SpotLight3D
	if window_fill == null:
		window_fill = find_child("WindowMoonFillLight", true, false) as SpotLight3D
		if window_fill != null:
			var previous_parent := window_fill.get_parent()
			if previous_parent != null:
				previous_parent.remove_child(window_fill)
			add_child(window_fill)
		else:
			window_fill = SpotLight3D.new()
			window_fill.name = "WindowMoonFillLight"
			add_child(window_fill)
		window_fill.position = Vector3(-5.05, 1.82, -0.8)
		window_fill.look_at(to_global(Vector3(0.26, 0.81, 0.02)), Vector3.UP)
		window_fill.light_color = Color(0.676, 0.769, 0.854, 1)
		window_fill.light_energy = 0.624
		window_fill.spot_range = 7.85
		window_fill.spot_angle = 61.0
		window_fill.spot_angle_attenuation = 1.33
		window_fill.spot_attenuation = 0.9
		window_fill.light_specular = 0.065
		window_fill.shadow_enabled = false
		print("Restored cool window spot fill after window-prop cleanup.")

	# These two nonphysical fill fixtures colour the room only. Excluding
	# the pane prevents the invisible sources from masquerading as lights in
	# the glass while leaving real lamps and ordinary reflections intact.
	window_fill.light_cull_mask &= ~(1 << (WINDOW_GLASS_LIGHT_LAYER-1))
	var window_root := get_node_or_null("BedroomFurniture/Window") as Node3D
	if window_root == null:
		return
	var moonlight := window_root.get_node_or_null("WindowMoonlightFill") as OmniLight3D
	if moonlight == null:
		moonlight = find_child("WindowMoonlightFill", true, false) as OmniLight3D
		if moonlight != null:
			var previous_parent := moonlight.get_parent()
			if previous_parent != null:
				previous_parent.remove_child(moonlight)
			window_root.add_child(moonlight)
		else:
			moonlight = OmniLight3D.new()
			moonlight.name = "WindowMoonlightFill"
			window_root.add_child(moonlight)
		moonlight.position = Vector3(0, 0.0, 0.75)
		moonlight.light_color = Color(0.655, 0.748, 0.795, 1)
		moonlight.light_energy = 0.485
		moonlight.omni_range = 5.54
		moonlight.omni_attenuation = 1.26
		moonlight.light_specular = 0.033
		moonlight.shadow_enabled = false
		print("Restored cool window omni fill without changing the window frame or curtains.")
	moonlight.light_cull_mask &= ~(1 << (WINDOW_GLASS_LIGHT_LAYER-1))


func _build_pleated_curtain_mesh(width: float, height: float, amplitude: float, fold_count: int = 16) -> ArrayMesh:
	var cloth_mesh := ArrayMesh.new()
	if width <= 0.01 or height <= 0.01 or amplitude <= 0.0:
		return cloth_mesh

	const HORIZONTAL_SEGMENTS := 120
	const VERTICAL_SEGMENTS := 36
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in range(VERTICAL_SEGMENTS + 1):
		var v := float(row) / float(VERTICAL_SEGMENTS)
		# The wave fades into the top and bottom hems, but a small residual fold
		# remains so the silhouette never becomes a perfectly rigid rectangle.
		var edge_envelope := 0.18 + 0.82 * sin(PI * v)
		var edge_derivative := 0.82 * PI * cos(PI * v)
		var y := (0.5 - v) * height
		for column in range(HORIZONTAL_SEGMENTS + 1):
			var u := float(column) / float(HORIZONTAL_SEGMENTS)
			var phase := u * TAU * float(fold_count)
			# A restrained secondary ridge breaks the perfectly sinusoidal,
			# corrugated-paper look while keeping the main vertical pleats readable.
			var secondary_phase := phase * 2.0 + 0.35
			var fold_profile := cos(phase) + 0.12 * cos(secondary_phase)
			var fold_derivative := -sin(phase) - 0.24 * sin(secondary_phase)
			var z := fold_profile * amplitude * edge_envelope
			var slope_u := fold_derivative * TAU * float(fold_count) * amplitude * edge_envelope / width
			var slope_v := fold_profile * amplitude * edge_derivative / height
			vertices.append(Vector3((u - 0.5) * width, y, z))
			# Include the vertical derivative of the edge envelope. Omitting it
			# made the top/bottom lighting inconsistent with the curved surface.
			normals.append(Vector3(-slope_u, slope_v, 1.0).normalized())
			# UV V runs from top to bottom while local Y runs upward. The -1
			# handedness preserves that orientation for the OpenGL normal map.
			var tangent := Vector3(1.0, 0.0, slope_u).normalized()
			tangents.append(tangent.x)
			tangents.append(tangent.y)
			tangents.append(tangent.z)
			tangents.append(-1.0)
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
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	cloth_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return cloth_mesh


func _make_window_pbr_material(
	albedo_path: String,
	normal_path: String,
	roughness_path: String,
	tint: Color,
	uv_scale: Vector3,
	base_roughness: float,
	normal_strength: float,
	double_sided: bool = false
) -> StandardMaterial3D:
	var pbr := StandardMaterial3D.new()
	pbr.resource_name = "NULL_ROOM_WindowPBR_" + albedo_path.get_file().get_basename()
	pbr.albedo_color = tint
	pbr.albedo_texture = load(albedo_path) as Texture2D
	pbr.normal_texture = load(normal_path) as Texture2D
	pbr.roughness_texture = load(roughness_path) as Texture2D
	pbr.normal_enabled = pbr.normal_texture != null
	pbr.normal_scale = normal_strength
	pbr.roughness = base_roughness
	pbr.metallic = 0.0
	pbr.metallic_specular = 0.22
	pbr.uv1_scale = uv_scale
	pbr.cull_mode = BaseMaterial3D.CULL_DISABLED if double_sided else BaseMaterial3D.CULL_BACK
	if pbr.albedo_texture == null:
		push_error("Window PBR albedo texture could not be loaded: " + albedo_path)
	if pbr.normal_texture == null:
		push_warning("Window PBR normal texture could not be loaded: " + normal_path)
	if pbr.roughness_texture == null:
		push_warning("Window PBR roughness texture could not be loaded: " + roughness_path)
	return pbr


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
	glass_material.cull_mode = BaseMaterial3D.CULL_BACK
	glass_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	glass.set_layer_mask_value(1,false)
	glass.set_layer_mask_value(WINDOW_GLASS_LIGHT_LAYER,true)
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
	computer_screen_light.light_specular = 0.0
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
					if absf(face_normal.z) < 0.87:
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
					positive_vertices.append(vertex_a + Vector3(0.0, 0.0, 0.004))
					positive_vertices.append(vertex_b + Vector3(0.0, 0.0, 0.004))
					positive_vertices.append(vertex_c + Vector3(0.0, 0.0, 0.004))
					positive_normals.append(outward_normal)
					positive_normals.append(outward_normal)
					positive_normals.append(outward_normal)
					positive_uvs.append(source_uvs[index_a])
					positive_uvs.append(source_uvs[index_b])
					positive_uvs.append(source_uvs[index_c])
					positive_triangle_count += 1
				else:
					outward_normal = -face_normal
					negative_vertices.append(vertex_a + Vector3(0.0, 0.0, 0.004))
					negative_vertices.append(vertex_b + Vector3(0.0, 0.0, 0.004))
					negative_vertices.append(vertex_c + Vector3(0.0, 0.0, 0.004))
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
			if use_new_model_profile:
				# GLTF imported winding can vary across this curved scan. The measured
				# front surface is chosen by depth, not by winding alone.
				screen_vertices = positive_vertices + negative_vertices
				screen_normals = positive_normals + negative_normals
				screen_uvs = positive_uvs + negative_uvs
				selected_triangle_count = positive_triangle_count + negative_triangle_count
			elif positive_triangle_count >= negative_triangle_count:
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

			# The original UVs belong to an atlas shared with the casing.
			# Build normalized glass coordinates without moving a screen vertex.
			var glass_bounds := AABB(screen_vertices[0], Vector3.ZERO)
			for vertex in screen_vertices:
				glass_bounds = glass_bounds.expand(vertex)
			if glass_bounds.size.x < 0.001 or glass_bounds.size.y < 0.001:
				continue
			for q in screen_vertices.size():
				var screen_point := screen_vertices[q] - glass_bounds.position
				screen_uvs[q] = Vector2(screen_point.x / glass_bounds.size.x, 1.0 - screen_point.y / glass_bounds.size.y)

			# Keep only triangles from the actual glass. A flat fill in front
			# of the curved screen hid its bezel and appeared even when off.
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
uniform float crt_desktop_mix : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D crt_desktop_texture : source_color, filter_linear, repeat_disable;

void fragment() {
	vec2 matte = abs(UV - vec2(0.5)) - vec2(0.444, 0.429);
	if (length(max(matte, vec2(0.0))) > 0.030) {
		discard;
	}
	vec2 screen_uv = clamp((UV - vec2(0.026, 0.041)) / vec2(0.948, 0.918), vec2(0.0), vec2(1.0));
	float scanline = 0.985 + 0.015 * sin(screen_uv.y * 480.0);
	vec3 off_color = vec3(0.003, 0.007, 0.010);
	vec3 live_color = vec3(0.08, 0.28, 0.52) * scanline;
	vec3 desktop = texture(crt_desktop_texture, screen_uv).rgb * (0.79 * scanline);
	ALBEDO = mix(off_color, mix(live_color, desktop, crt_desktop_mix), crt_power);
	EMISSION = mix(vec3(0.05, 0.20, 0.42), desktop * 0.11, crt_desktop_mix) * crt_power;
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
			screen_overlay.hide()
			computer_screen_overlay=screen_overlay
			imported_set.add_child(screen_overlay)
			return true

	push_warning("Imported computer CRT glass could not be isolated; the uploaded computer remains visible, but its screen surface has no interactive CRT overlay.")
	return false


func _set_crt_shader_power(value: float) -> void:
	if computer_screen_shader_material != null:
		computer_screen_shader_material.set_shader_parameter("crt_power",value)
	if is_instance_valid(computer_screen_overlay):
		computer_screen_overlay.visible=value>.012


func _set_crt_desktop_mix(value: float) -> void:
	if is_instance_valid(computer_screen_shader_material):
		computer_screen_shader_material.set_shader_parameter("crt_desktop_mix", value)


const DARK_RUINS_COVER := preload("res://minigames/dark_ruins/art/library_capsule.jpg")


func _computer_cover_picture(node_name: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = node_name
	picture.texture = DARK_RUINS_COVER
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func _crt_rect(host: Control, bounds: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = bounds.position
	rect.size = bounds.size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(rect)
	return rect


func _crt_caption(host: Control, text: String, at: Vector2, px: int, color: Color) -> void:
	var label := _computer_label(text, px, color)
	label.position = at
	label.size = Vector2(maxf(34.0, 470.0 - at.x), px + 7.0)
	label.add_theme_font_override("font", _get_computer_font())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(label)


func _ensure_crt_desktop_preview() -> void:
	if is_instance_valid(computer_desktop_preview):
		return
	# A single 2D render for the physical glass, not a separate running desktop.
	# The interactive full-screen desktop remains the real input destination.
	var preview := SubViewport.new()
	preview.name = "CrtDesktopPreview"
	preview.size = Vector2i(480, 320)
	preview.disable_3d = true
	preview.gui_disable_input = true
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(preview)
	computer_desktop_preview = preview

	var desktop := Control.new()
	desktop.size = Vector2(preview.size)
	desktop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(desktop)
	_crt_rect(desktop, Rect2(0, 0, 480, 320), COMPUTER_UI_BASE)
	var shortcuts := [
		["folder", NullRoomAuthorText.lookup("room.godot.f4c9c90270656da0", "游戏库")],
		["game", "DARK RUINS"],
		["settings", NullRoomAuthorText.lookup("room.godot.68ea5dd4d7af20e6", "系统设置")],
		["power", NullRoomAuthorText.lookup("room.godot.5acf2082d7fd4f9e", "关机")],
	]
	for i in shortcuts.size():
		var y := 14.0 + float(i) * 63.0
		if shortcuts[i][0] == "game":
			var art := _computer_cover_picture("PhysicalDesktopShortcutCover")
			art.position = Vector2(10, y - 5)
			art.size = Vector2(88, 49.5)
			desktop.add_child(art)
			_crt_caption(desktop, shortcuts[i][1], Vector2(11, y + 44), 11, Color.WHITE)
		else:
			var icon := W98Icon.new(shortcuts[i][0], 26.0)
			icon.position = Vector2(32, y)
			desktop.add_child(icon)
			_crt_caption(desktop, shortcuts[i][1], Vector2(11, y + 28), 13, Color.WHITE)

	_crt_rect(desktop, Rect2(116, 31, 347, 203), Color("#252a26"))
	_crt_rect(desktop, Rect2(114, 29, 346, 202), COMPUTER_UI_BAR)
	_crt_rect(desktop, Rect2(118, 33, 338, 25), COMPUTER_UI_ACCENT)
	_crt_caption(desktop, NullRoomAuthorText.lookup("room.godot.3013ca0f0a199df2", "欢迎使用"), Vector2(125, 35), 16, Color.WHITE)
	_crt_rect(desktop, Rect2(127, 67, 319, 106), Color("#e1e1dc"))
	var pc := W98Icon.new("computer", 28.0)
	pc.position = Vector2(138, 78)
	desktop.add_child(pc)
	_crt_caption(desktop, "NULL ROOM", Vector2(176, 78), 22, COMPUTER_UI_TEXT)
	_crt_caption(desktop, "DARK RUINS", Vector2(176, 116), 17, COMPUTER_UI_TEXT)
	_crt_rect(desktop, Rect2(127, 188, 118, 28), Color("#dfdfda"))
	_crt_caption(desktop, NullRoomAuthorText.lookup("room.godot.017bb424dd6525dc", "打开游戏库"), Vector2(137, 191), 15, COMPUTER_UI_TEXT)
	_crt_rect(desktop, Rect2(0, 290, 480, 30), COMPUTER_UI_BAR)
	_crt_rect(desktop, Rect2(0, 290, 480, 2), Color.WHITE)
	_crt_rect(desktop, Rect2(5, 295, 77, 22), Color("#ddddda"))
	var flag := W98Icon.new("flag", 16.0)
	flag.position = Vector2(10, 299)
	desktop.add_child(flag)
	_crt_caption(desktop, NullRoomAuthorText.lookup("room.godot.d2bb025a2e51c410", "开始"), Vector2(31, 297), 14, COMPUTER_UI_TEXT)
	_crt_caption(desktop, "DARK RUINS", Vector2(94, 297), 14, COMPUTER_UI_TEXT)

	computer_screen_shader_material.set_shader_parameter("crt_desktop_texture", preview.get_texture())
	_render_crt_desktop_once.call_deferred(preview)


func _render_crt_desktop_once(preview: SubViewport) -> void:
	# Allow canvas controls and font buffers to settle before taking this
	# cached view. Leaving UPDATE_ONCE armed before adding controls can freeze
	# a cleared image when a backend first allocates the render target.
	if not is_instance_valid(preview):
		return
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 4:
		await get_tree().process_frame
		if not is_instance_valid(preview):
			return
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _set_computer_screen_power(is_on: bool, animate: bool = true) -> void:
	# Repeated animated requests must not restart an in-progress transition.
	# Non-animated calls always synchronize the material and light exactly.
	if computer_screen_is_on == is_on and animate:
		return
	computer_screen_is_on = is_on
	if not is_on:
		# Lose the image immediately; the residual blue then fades as the player stands.
		_set_crt_desktop_mix(0.0)
	if computer_screen_tween != null and computer_screen_tween.is_running():
		computer_screen_tween.kill()
	if computer_screen_light_tween != null and computer_screen_light_tween.is_running():
		computer_screen_light_tween.kill()

	var target_power:=1.0 if is_on else 0.0
	var fade_time:=0.50 if is_on else 0.42
	if computer_screen_shader_material != null:
		if is_on:
			_ensure_crt_desktop_preview()
		var current_power := clampf(float(computer_screen_shader_material.get_shader_parameter("crt_power")), 0.0, 1.0)
		if not animate:
			_set_crt_shader_power(target_power)
			_set_crt_desktop_mix(target_power)
		else:
			computer_screen_tween = create_tween()
			computer_screen_tween.tween_method(_set_crt_shader_power, current_power, target_power, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			if is_on:
				computer_screen_tween.tween_method(_set_crt_desktop_mix, 0.0, 1.0, 0.14).set_trans(Tween.TRANS_SINE)
	elif computer_screen_material != null:
		computer_screen_material.emission_enabled = true
		if not animate:
			computer_screen_material.emission_energy_multiplier = target_power * 1.15
		else:
			computer_screen_tween = create_tween()
			computer_screen_tween.tween_property(computer_screen_material, "emission_energy_multiplier", target_power * 1.15, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if computer_screen_light != null:
		var target_light_energy := 0.22 * target_power
		if not animate:
			computer_screen_light.light_energy = target_light_energy
		else:
			computer_screen_light_tween = create_tween()
			computer_screen_light_tween.tween_property(computer_screen_light, "light_energy", target_light_energy, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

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
		if mesh_instance != null:
			computer_triangle_count += _count_mesh_triangles(mesh_instance.mesh)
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
	computer_screen_light.light_specular = 0.0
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
	# The glow mesh is intentionally invisible while powered off. Use its
	# geometry bounds directly, not the visible-only furniture helper.
	var glass_bounds := (desk.global_transform.affine_inverse()*overlay.global_transform)*overlay.mesh.get_aabb()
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

	var triangle_count := _count_mesh_triangles(source_mesh)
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
	bulb_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			lamp_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID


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


func _is_furniture_in_reach(target: Node3D, feet: Vector3) -> bool:
	# This is a separate reach rule, not a wider/narrower aiming cone. Measure
	# horizontally to the nearest unpadded edge, so a clock above eye level
	# and a mirror on the floor do not require the player to jump or crouch.
	var footprint:=target
	var reach:=FURNITURE_REACH
	if target.is_in_group("computer_interaction"):
		# The monitor sits behind the reachable front edge of its desk.
		var desktop:=get_node_or_null("BedroomFurniture/DeskInteraction") as Node3D
		if desktop!=null:
			footprint=desktop
		reach=COMPUTER_DESK_REACH
	var collision:=footprint.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var closest:=footprint.global_position
	if collision!=null and collision.shape is BoxShape3D:
		var half:Vector3=(collision.shape as BoxShape3D).size*.5
		if footprint.has_meta("interaction_padding"):
			half=(half-Vector3(footprint.get_meta("interaction_padding"))).max(Vector3.ZERO)
		var local:=collision.to_local(Vector3(feet.x,collision.global_position.y,feet.z))
		closest=collision.to_global(Vector3(clampf(local.x,-half.x,half.x),0.,clampf(local.z,-half.z,half.z)))
	return Vector2(feet.x-closest.x,feet.z-closest.z).length_squared()<=reach*reach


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
	var use_mobile_batches := _should_use_mobile_asset_budget()
	exterior_root.call(
		"configure",
		opening_width,
		opening_height,
		opening_center_world,
		outside_wall_face_x,
		BEDROOM_FLOOR_TOP_Y,
		use_mobile_batches
	)
	mobile_window_exterior = exterior_root if use_mobile_batches else null
	# Include the full wall thickness and a conservative guard on all edges.
	var aperture := Vector3(wall_thickness_world, opening_height, opening_width)
	_west_window_bounds = AABB(opening_center_world - aperture * .5, aperture).grow(.16)
	print("3D suburban window exterior: aperture=%s x %s, outside wall face x=%s" % [
		opening_width,
		opening_height,
		outside_wall_face_x
	])

func _enable_west_window_culling() -> void:
	var outside := get_node_or_null("WindowExterior3D") as Node3D
	var floor_mesh := get_node_or_null("Room/Floor/Mesh") as MeshInstance3D
	var ceiling := get_node_or_null("Room/Ceiling") as MeshInstance3D
	var door := get_node_or_null("Room/BackWallLeft/Mesh") as MeshInstance3D
	if outside == null or floor_mesh == null or ceiling == null or door == null or not _west_window_bounds.has_volume():
		return
	if not view_camera.get_cull_mask_value(WEST_SCENERY_LAYER) or get_tree().physics_interpolation:
		return
	var items: Array[GeometryInstance3D] = []
	for item: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		# A future layer conflict must not hide unrelated scenery.
		if item.layers & WEST_SCENERY_BIT:
			return
		if outside.is_ancestor_of(item) and item.layers == 1 and item.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			items.append(item)
	if items.is_empty():
		return
	# Restrict the test to the interior of this bedroom and to eyes west of
	# the rear doorway. A ray travelling west cannot leave via that door.
	var floor_bounds := floor_mesh.global_transform * floor_mesh.get_aabb()
	var top := (ceiling.global_transform * ceiling.get_aabb()).position.y
	var east := (door.global_transform * door.get_aabb()).end.x
	var lower := Vector3(_west_window_bounds.end.x, floor_bounds.end.y, floor_bounds.position.z + .32)
	var upper := Vector3(east, top, floor_bounds.end.z - .32)
	_west_room_bounds = AABB(lower, upper - lower)
	for item in items:
		item.layers = WEST_SCENERY_BIT
	# Preserve all original layer-1 receivers. No lights, shadow casters,
	# mirror camera masks, or individual visibility flags are switched.
	for light: Light3D in find_children("*", "Light3D", true, false):
		if light.light_cull_mask & 1:
			light.light_cull_mask |= WEST_SCENERY_BIT
		else:
			light.light_cull_mask &= ~WEST_SCENERY_BIT
	for probe: ReflectionProbe in find_children("*", "ReflectionProbe", true, false):
		if probe.cull_mask & 1:
			probe.cull_mask |= WEST_SCENERY_BIT
		else:
			probe.cull_mask &= ~WEST_SCENERY_BIT
	# Test after all input, animation, tween and resize updates for this draw.
	RenderingServer.frame_pre_draw.connect(_sync_west_window_culling)


func _sync_west_window_culling() -> void:
	if not is_inside_tree() or get_viewport().disable_3d or not is_instance_valid(view_camera) or not view_camera.is_inside_tree():
		return
	var keep := true
	var eye := view_camera.get_camera_transform().origin
	if view_camera.projection == Camera3D.PROJECTION_PERSPECTIVE and _west_room_bounds.grow(-maxf(view_camera.near * 2.0, .12)).has_point(eye):
		# Discard only if every point lies outside one common frustum plane.
		var half := _west_window_bounds.size * .5
		var center := _west_window_bounds.get_center()
		for plane: Plane in view_camera.get_frustum():
			if plane.distance_to(center) > plane.normal.abs().dot(half) + .001:
				keep = false
				break
	if view_camera.get_cull_mask_value(WEST_SCENERY_LAYER) != keep:
		view_camera.set_cull_mask_value(WEST_SCENERY_LAYER, keep)


func _lift_cap_material(avatar: MeshInstance3D) -> void:
	# The hat, face and sweater share the original glTF atlas. A narrow
	# UV mask isolates the cap; no separate light, emission or mesh edit.
	if avatar.mesh.get_surface_count() != 8 or avatar.mesh.surface_get_array_len(0) != 63035:
		return
	var fabric := avatar.get_active_material(0) as StandardMaterial3D
	if fabric == null or fabric.albedo_texture == null or fabric.albedo_texture.resource_path != "res://assets/characters/Meshy_AI_Cloudgazer_Walk_0.jpg":
		return
	var local := fabric.duplicate() as StandardMaterial3D
	local.detail_enabled = true
	local.detail_blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	local.detail_mask = CLOUDGAZER_CAP_MASK
	# A constant dye under the UV mask keeps the original albedo and
	# normals, so the seams and the shadow under the brim still read.
	var dye := Image.create_empty(2,2,false,Image.FORMAT_RGB8)
	dye.fill(Color(.57,.66,.32))
	local.detail_albedo = ImageTexture.create_from_image(dye)
	local.detail_normal = fabric.normal_texture
	avatar.set_surface_override_material(0,local)


func _setup_player_character_model() -> void:
	if player_character_root != null and is_instance_valid(player_character_root):
		return
	if not ResourceLoader.exists(PLAYER_CHARACTER_MODEL_PATH):
		push_warning("Player character GLB is not in the project yet: " + PLAYER_CHARACTER_MODEL_PATH)
		return
	var packed_character := load(PLAYER_CHARACTER_MODEL_PATH) as PackedScene
	if packed_character == null:
		push_error("Player character GLB could not be imported as a PackedScene: " + PLAYER_CHARACTER_MODEL_PATH)
		return
	var character := packed_character.instantiate() as Node3D
	if character == null:
		push_error("Player character GLB has no Node3D scene root.")
		return
	character.name = "CloudgazerCharacter"
	character.position = Vector3.ZERO
	# GLB front faces +Z; the game controller and camera move toward -Z.
	character.rotation.y = PI
	character.scale = Vector3.ONE * PLAYER_CHARACTER_MODEL_SCALE
	character.set_meta("is_player_character_visual", true)
	player.add_child(character)
	player_character_root = character

	var mesh_count := 0
	for mesh_node in character.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Keep the avatar on layer 3 (mask 4): layer 2 stays reserved for reflective surfaces.
		# The first-person camera remains on room layer 1, while planar mirror cameras can
		# include the avatar layer without sampling their own mirror pane.
		mesh_instance.layers = 4
		_lift_cap_material(mesh_instance)
		mesh_count += 1
	var skeletons := character.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		player_character_skeleton = skeletons.front() as Skeleton3D
	else:
		push_warning("Cloudgazer character loaded without a Skeleton3D; the model will remain visible but cannot animate.")
	var animation_players := character.find_children("*", "AnimationPlayer", true, false)
	for candidate in animation_players:
		var candidate_player := candidate as AnimationPlayer
		if candidate_player == null:
			continue
		var animation_names := candidate_player.get_animation_list()
		if animation_names.has("Walk"):
			player_character_animation_player = candidate_player
			break
		if player_character_animation_player == null and not animation_names.is_empty():
			player_character_animation_player = candidate_player
	if player_character_animation_player != null:
		var available_animations := player_character_animation_player.get_animation_list()
		if available_animations.has("Walk"):
			player_character_walk_animation_name = "Walk"
		else:
			for animation_name in available_animations:
				if animation_name != "RESET":
					player_character_walk_animation_name = str(animation_name)
					break
		var walk_animation := player_character_animation_player.get_animation(player_character_walk_animation_name)
		if walk_animation != null:
			walk_animation.loop_mode = Animation.LOOP_LINEAR
			CloudgazerGait.install(player_character_animation_player, player_character_skeleton, walk_animation)
		player_character_animation_player.speed_scale = 1.0
		player_character_animation_player.stop()
	else:
		push_warning("Cloudgazer character loaded, but no AnimationPlayer/Walk clip was found.")
	if mesh_count == 0:
		push_error("Cloudgazer character scene contains no MeshInstance3D visuals.")
		return
	print("Player character loaded: meshes=%d skeletons=%d walk_clip=%s scale=%.3f." % [
		mesh_count,
		skeletons.size(),
		player_character_walk_animation_name if player_character_animation_player != null else "missing",
		PLAYER_CHARACTER_MODEL_SCALE
	])

func _set_player_locomotion_animation(should_walk: bool, local_velocity := Vector3.FORWARD) -> void:
	if player_character_animation_player == null or not is_instance_valid(player_character_animation_player):
		return
	var wants_walk := (
		should_walk
		and not player_is_seated_at_computer
		and not computer_transition_active
		and not _is_modal_open()
	)
	if wants_walk:
		var animator := player_character_animation_player
		var clip := CloudgazerGait.clip_for(local_velocity)
		if not animator.has_animation(clip):
			clip = player_character_walk_animation_name
		if not animator.is_playing() or animator.current_animation != clip:
			# Keep the same support foot through direction changes; from idle,
			# first lift the foot on the requested side.
			var phase := 0.5 if local_velocity.x > 0.0 else 0.0
			if animator.is_playing() and animator.current_animation != CloudgazerGait.SETTLE:
				phase = animator.current_animation_position / animator.current_animation_length
			var pace := 1.0 if clip == &"Walk" else (1.08 if clip == &"step/Back" else 1.22)
			animator.play(clip, 0.12, pace)
			animator.seek(phase * animator.current_animation_length)
		player_character_is_walking = true
	elif player_character_is_walking:
		var animator := player_character_animation_player
		if animator.is_playing() and animator.has_animation(CloudgazerGait.SETTLE):
			animator.play(CloudgazerGait.SETTLE, CloudgazerGait.SETTLE_BLEND, 1.0)
		else:
			animator.stop()
			if is_instance_valid(player_character_skeleton):
				player_character_skeleton.reset_bone_poses()
		player_character_is_walking = false

func _update_player_locomotion_animation() -> void:
	if player_character_animation_player == null:
		return
	var real_velocity := player.get_real_velocity()
	var horizontal_speed := Vector2(real_velocity.x, real_velocity.z).length()
	_set_player_locomotion_animation(horizontal_speed > 0.12, player.global_basis.inverse() * real_velocity)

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

func _set_computer_seat_phase(next_phase: String) -> void:
	computer_seat_phase = next_phase
	if computer_seat_phase_history.is_empty() or computer_seat_phase_history.back() != next_phase:
		computer_seat_phase_history.append(next_phase)
	while computer_seat_phase_history.size() > 12:
		computer_seat_phase_history.pop_front()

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
	sit_tween.tween_property(view_camera, "position", PLAYER_CAMERA_SEATED_POSITION, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	sit_tween.finished.connect(func():
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = true
		computer_seated_position = player.global_position
		computer_seated_rotation = player.global_rotation
		computer_seated_head_position = head.position
		computer_seated_camera_position = view_camera.position
		computer_seated_pitch = pitch
		computer_seat_pose_valid = true
		_set_computer_seat_phase("seated")
		computer_transition_active = false
		computer_transition_tween = null
		computer_requested.emit()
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
	_stop_room_sound("chair_pull")
	_play_room_sound("chair_push")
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

func _append_floor_plank_vertex(surface: SurfaceTool, position: Vector3, uv: Vector2, tint: Color) -> void:
	surface.set_normal(Vector3.UP)
	surface.set_color(tint)
	surface.set_uv(uv)
	surface.add_vertex(position)


func _setup_floor_planks() -> void:
	# Keep the original collision slab, but give its visible surface real board
	# joints, staggered end seams and PBR grain. One combined mesh keeps this
	# inexpensive on Android instead of spawning a node for every plank.
	var floor_body := get_node_or_null("Room/Floor") as StaticBody3D
	if floor_body == null:
		push_error("Floor plank setup failed: Room/Floor is missing.")
		return
	if floor_body.get_node_or_null("DetailedWoodPlanks") != null:
		return
	var color_texture := load("res://Wood036_2K-JPG_Color.jpg") as Texture2D
	var normal_texture := load("res://Wood036_2K-JPG_NormalGL.jpg") as Texture2D
	var roughness_texture := load("res://Wood036_2K-JPG_Roughness.jpg") as Texture2D
	if color_texture == null or normal_texture == null or roughness_texture == null:
		push_error("Floor plank setup failed: one or more Wood036 PBR maps are missing.")
		return

	var plank_material := StandardMaterial3D.new()
	plank_material.albedo_texture = color_texture
	plank_material.albedo_color = Color(0.94, 0.87, 0.77, 1.0)
	plank_material.vertex_color_use_as_albedo = true
	plank_material.normal_enabled = true
	plank_material.normal_texture = normal_texture
	plank_material.normal_scale = 0.62
	plank_material.roughness_texture = roughness_texture
	plank_material.roughness = 0.88
	plank_material.metallic = 0.0

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(plank_material)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261211
	var floor_min_x := -6.0
	var floor_max_x := 6.0
	var floor_min_z := -5.0
	var floor_max_z := 5.0
	var row_width := 0.625
	var seam_gap := 0.018
	var row_z := floor_min_z
	var row_index := 0
	while row_z < floor_max_z - 0.001:
		var row_end_z := minf(row_z + row_width, floor_max_z)
		var z0 := row_z + seam_gap * 0.5
		var z1 := row_end_z - seam_gap * 0.5
		var x := floor_min_x - rng.randf_range(0.25, 2.4)
		while x < floor_max_x:
			var plank_length := rng.randf_range(1.75, 2.85)
			var plank_start := maxf(x, floor_min_x)
			var plank_end := minf(x + plank_length, floor_max_x)
			if plank_end - plank_start > 0.12 and z1 > z0:
				var x0 := plank_start + seam_gap * 0.5
				var x1 := plank_end - seam_gap * 0.5
				var shade := rng.randf_range(0.86, 1.0)
				var tint := Color(
					shade,
					shade * rng.randf_range(0.91, 0.98),
					shade * rng.randf_range(0.82, 0.91),
					1.0
				)
				var uv_start := rng.randf_range(0.0, 4.0)
				var uv_end := uv_start + (plank_end - plank_start) * 0.82
				# Winding is counter-clockwise when viewed from above so normals
				# face upward. Small dark gaps reveal the finished subfloor below.
				_append_floor_plank_vertex(surface, Vector3(x0, 0.154, z0), Vector2(uv_start, 0.0), tint)
				_append_floor_plank_vertex(surface, Vector3(x1, 0.154, z1), Vector2(uv_end, 1.0), tint)
				_append_floor_plank_vertex(surface, Vector3(x1, 0.154, z0), Vector2(uv_end, 0.0), tint)
				_append_floor_plank_vertex(surface, Vector3(x0, 0.154, z0), Vector2(uv_start, 0.0), tint)
				_append_floor_plank_vertex(surface, Vector3(x0, 0.154, z1), Vector2(uv_start, 1.0), tint)
				_append_floor_plank_vertex(surface, Vector3(x1, 0.154, z1), Vector2(uv_end, 1.0), tint)
			x += plank_length
		row_z += row_width
		row_index += 1

	var plank_mesh := surface.commit()
	if plank_mesh == null or plank_mesh.get_surface_count() == 0:
		push_error("Floor plank setup failed: generated board mesh is empty.")
		return
	var plank_visual := MeshInstance3D.new()
	plank_visual.name = "DetailedWoodPlanks"
	plank_visual.mesh = plank_mesh
	plank_visual.material_override = plank_material
	plank_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_body.add_child(plank_visual)


func _load_look_settings() -> void:
	mouse_sensitivity = _default_mouse_look * LookSettings.percent(false)/100.0
	touch_sensitivity = _default_touch_look * LookSettings.percent(true)/100.0


func _apply_pause_preferences() -> void:
	_load_look_settings()
	if graphics_quality == LookSettings.graphics_quality():
		return
	_apply_room_render_quality(get_viewport())
	if is_instance_valid(mirror_reflection_viewport):
		var shadows := _default_mirror_shadows
		if _should_use_mobile_asset_budget():
			shadows = 256 if graphics_quality == 0 else 512
		mirror_reflection_viewport.positional_shadow_atlas_size = shadows
		_sync_mirror_reflection_viewport_size()
		mirror_reflection_needs_refresh = true


func _apply_room_render_quality(viewport: Viewport) -> void:
	graphics_quality = LookSettings.graphics_quality()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	match graphics_quality:
		0:
			viewport.scaling_3d_scale = 0.55
			viewport.positional_shadow_atlas_size = 512
		1:
			if _should_use_mobile_asset_budget():
				viewport.scaling_3d_scale = 0.72
				viewport.positional_shadow_atlas_size = 1024
			else:
				viewport.scaling_3d_scale = 1.0
				viewport.positional_shadow_atlas_size = _default_shadow_size
		2:
			# canvas_items keeps the HUD at native resolution in all modes.
			viewport.scaling_3d_scale = 1.0
			viewport.positional_shadow_atlas_size = maxi(2048, _default_shadow_size)


# The loading screen covers the whole viewport. Don't submit placeholders
# or partially assembled furniture behind it. The last audio stage gives
# the complete room two covered frames to draw before the fade starts.
func _defer_unfinished_room(transition: CanvasLayer) -> void:
	if get_viewport().disable_3d or transition.get_script() != Loading:
		return
	_loading_room_shade = transition.get("shade") as ColorRect
	if not _room_is_covered():
		_loading_room_shade = null
		return
	_loading_room_viewport = get_viewport()
	_loading_room_viewport.disable_3d = true
	transition.tree_exiting.connect(_draw_finished_room, CONNECT_ONE_SHOT)
	RenderingServer.frame_pre_draw.connect(_check_room_cover)


func _room_is_covered() -> bool:
	var shade := _loading_room_shade
	if not is_instance_valid(shade) or not shade.is_visible_in_tree() or shade.get_viewport() != get_viewport():
		return false
	if not shade.get_parent() is CanvasLayer or shade.material != null:
		return false
	if shade.color.a * shade.modulate.a * shade.self_modulate.a < 1.0:
		return false
	return shade.get_global_rect().encloses(get_viewport().get_visible_rect())


func _check_room_cover() -> void:
	if not _room_is_covered():
		_draw_finished_room()


func _draw_finished_room() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_check_room_cover):
		RenderingServer.frame_pre_draw.disconnect(_check_room_cover)
	if is_instance_valid(_loading_room_viewport):
		_loading_room_viewport.disable_3d = false
	_loading_room_viewport = null
	_loading_room_shade = null


func _room_loading_stage(transition: CanvasLayer, message: String, assets: Array = []) -> void:
	_report_startup_stage(message)
	if is_instance_valid(transition):
		await transition.call("stage", message, assets)


func _ready() -> void:
	var transition := get_tree().root.get_node_or_null(Loading.NODE_NAME) as CanvasLayer
	var previous_process_mode := process_mode
	if transition != null:
		process_mode = Node.PROCESS_MODE_DISABLED
		_defer_unfinished_room(transition)
	_default_mouse_look = mouse_sensitivity
	_default_touch_look = touch_sensitivity
	_default_shadow_size = get_viewport().positional_shadow_atlas_size
	_load_look_settings()
	_apply_room_render_quality(get_viewport())
	await _room_loading_stage(transition, "开始构建卧室场景", [])
	_setup_floor_planks()
	await _room_loading_stage(transition, "加载床和床头柜", [BED_MODEL_PATH, NIGHTSTAND_MODEL_PATH, BEDSIDE_LAMP_MODEL_PATH, BOOKSHELF_MODEL_PATH, BOOK_STACK_MODEL_PATH])
	_setup_imported_bed_visual()
	_setup_imported_nightstand_visual()
	_setup_bedside_tissues()
	_setup_imported_bedside_lamp_visual()
	_setup_imported_bookshelf_visual()
	_setup_imported_bookshelf_book_stack()
	await _room_loading_stage(transition, "加载书桌和椅子", [_get_desk_chair_model_path()])
	_setup_imported_desk_chair_set_visual()
	await _room_loading_stage(transition, "加载房门和家具", [REAR_DOOR_MODEL_PATH, WALL_CLOCK_MODEL_PATH, WARDROBE_MODEL_PATH])
	_setup_imported_rear_door_visual()
	_setup_wall_clock_visual()
	_setup_imported_wardrobe_visual()
	await _room_loading_stage(transition, "加载窗户", [])
	_setup_imported_window_visual()
	if window_blind_mesh == null:
		_setup_fallback_window_blind()
	await _room_loading_stage(transition, "生成窗外夜景", [])
	_setup_window_exterior_3d()
	_remove_window_moon_geometry()
	_ensure_cinematic_window_fill_lights()
	# The current ornate frame fits both budgets. Load it on the same
	# background path as the other props instead of blocking a mobile frame.
	var use_frame := not _should_use_mobile_asset_budget() or OPTIMIZED_MIRROR_TRIANGLES <= MOBILE_MIRROR_TRIANGLE_BUDGET
	await _room_loading_stage(transition, "构建镜面", [FULL_LENGTH_MIRROR_MODEL_PATH] if use_frame else [])
	_setup_imported_full_length_mirror_visual()
	await _room_loading_stage(transition, "加载玩家角色和行走动画", [PLAYER_CHARACTER_MODEL_PATH])
	_setup_player_character_model()
	await _room_loading_stage(transition, "初始化实时镜面反射", [])
	_setup_live_mirror_reflection()
	await _room_loading_stage(transition, "初始化电脑屏幕", [COMPUTER_SET_MODEL_PATH])
	_setup_legacy_computer_screen()
	_setup_imported_computer_set_visual()
	_fit_furniture_interaction_bounds()
	var depth_lighting := BedroomDepth.new()
	depth_lighting.name = "BedroomDepthLighting"
	add_child(depth_lighting)
	depth_lighting.install(self)
	_enable_west_window_culling()
	_register_interaction_groups()
	_set_computer_screen_power(false, false)
	head.rotation.x = pitch
	view_camera.position = PLAYER_CAMERA_FIRST_PERSON_POSITION
	# Keep the avatar out of first-person view while preserving the mirror pane (layer 2).
	view_camera.cull_mask = view_camera.cull_mask & ~4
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
	_draw_finished_room()
	await _room_loading_stage(transition, "加载房间音频", [])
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
	_set_wardrobe_visual_state(wardrobe_is_open, false)
	_load_mirror_event()
	if transition != null:
		var opens_on_bed := bool(transition.get("prologue_requested"))
		if opens_on_bed:
			_prepare_wake_on_bed()
		await transition.call("finish")
		process_mode = previous_process_mode
		if opens_on_bed:
			_open_wake_eyes.call_deferred()
	var pause_layer := CanvasLayer.new()
	pause_layer.name = "RoomPauseUI"
	pause_layer.layer = 160
	add_child(pause_layer)
	room_pause = RoomPause.new()
	room_pause.name = "RoomPause"
	room_pause.room = self
	pause_layer.add_child(room_pause)
	# Continue and direct entry are playable now; New Game waits for the
	# walking-controller handoff instead of starting loops under the projector.
	_start_room_ambience()
	if OS.has_feature("web"):
		_report_startup_stage("卧室初始化完成")
		_notify_web_host("world-ready")

func _exit_tree() -> void:
	_draw_finished_room()
	# Stop looping ambience and any one-shot audio before the scene releases its
	# AudioStreamPlayers. This also prevents deferred startup from reviving audio
	# after the world has already left the SceneTree.
	for audio_value in room_audio_players.values():
		var audio_player := audio_value as AudioStreamPlayer
		if is_instance_valid(audio_player):
			audio_player.stop()
	room_audio_players.clear()
	if minigame_audio_active and OS.has_feature("web"):
		_restore_world_master_mute()

	# Explicitly end tweens that can hold references to scene nodes or materials.
	for tween_value in [
		lamp_tween,
		interaction_hint_tween,
		computer_screen_tween,
		computer_screen_light_tween,
		wardrobe_tween
	]:
		var active_tween := tween_value as Tween
		if active_tween != null and is_instance_valid(active_tween):
			active_tween.kill()
	lamp_tween = null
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
	if _wake_owns_room():
		player.velocity = Vector3.ZERO
		_clear_physics_interaction_target()
		return
	# Recover if the player ever leaves the room floor or a collider fails.
	if player.global_position.y < FALL_RECOVERY_Y:
		player.global_position = safe_spawn_position
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	if computer_transition_active:
		_set_player_locomotion_animation(false)
		_stop_footstep_clip()
		footstep_timer = 0.0
		player.velocity = Vector3.ZERO
		_clear_physics_interaction_target()
		return
	if player_is_seated_at_computer:
		_set_player_locomotion_animation(false)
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
		_set_player_locomotion_animation(false)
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
	_update_player_locomotion_animation()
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
		or (cached_look_target != null and (not is_instance_valid(cached_look_target) or not cached_look_target.is_inside_tree()))
		or interaction_request_pending
	):
		# A button/key press always requests a fresh physics-space reticle query.
		# Never execute a stale cached target just because the refresh interval
		# has not elapsed yet.
		view_camera.force_update_transform()
		cached_look_target = _get_look_target()
		look_target_refresh_timer = LOOK_TARGET_REFRESH_INTERVAL
	if interaction_request_pending:
		# Use the fresh, physics-validated reticle target for both mouse and touch.
		var target := cached_look_target
		interaction_request_pending = false
		pending_interaction_target = null
		_interact_with_target(target)

func _process(delta: float) -> void:
	var mirror_in_view := _update_mirror_reflection_camera(delta)
	if mobile_window_exterior != null:
		mobile_window_exterior.call(
			"update_mobile_grass_visibility", view_camera,
			mirror_reflection_camera if mirror_in_view else null
		)
	# Browser resumes its actual AudioContext asynchronously after a trusted touch.
	if OS.has_feature("web") and not room_audio_unlocked:
		audio_resume_poll += delta
		if audio_resume_poll >= 0.20:
			audio_resume_poll = 0.0
			if bool(JavaScriptBridge.eval("window.__NULLROOM_GODOT_AUDIO_CONTEXT?.state === 'running'", true)):
				room_audio_unlocked = true
				_start_room_ambience()
	if computer_return_pending and OS.has_feature("web"):
		_process_host_return_signal()
	_poll_web_minigame_audio(delta)
	if e2e_telemetry_enabled:
		_process_e2e_commands()
	var modal_open := _is_modal_open()
	var target: Node = cached_look_target
	if modal_open:
		target = null
	elif target == null or not is_instance_valid(target) or not target.is_inside_tree():
		cached_look_target = null
		target = null
	if e2e_telemetry_enabled:
		e2e_telemetry_elapsed += delta
		if e2e_telemetry_elapsed >= 0.15:
			e2e_telemetry_elapsed = 0.0
			_emit_e2e_telemetry(target, modal_open)
	# The desktop also lives on InteractionUI; don't hide that whole layer.
	var can_explore := not (modal_open or player_is_seated_at_computer or computer_transition_active)
	if crosshair_label != null:
		crosshair_label.visible = can_explore
	if mobile_look_hint != null:
		mobile_look_hint.visible = can_explore and target == null and mobile_look_hint.modulate.a > 0.0 and not _is_room_caption_visible()
		movement_ink.visible = can_explore
		thumb_ink.visible = can_explore
	if not can_explore:
		_set_interaction_hint("", "")
		return
	if target == null:
		_set_interaction_hint("", "对准物品后按 E 交互")
		return
	var hint_text := NullRoomAuthorText.lookup("room.godot.cf96a8c05f0acefb", "E / 交互")
	if target.is_in_group("computer_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.73ef1b586e47918b", "E / 使用电脑")
	elif target.is_in_group("door_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.f1db3526461b4b47", "E / 查看房门")
	elif target.is_in_group("lamp_interaction"):
		hint_text = "E / " + (NullRoomAuthorText.lookup("room.godot.75dbace0b6abc2ed", "关闭床头灯") if bedside_lamp_is_on else NullRoomAuthorText.lookup("room.godot.66fd949c65bd06dc", "打开床头灯"))
	elif target.is_in_group("wardrobe_interaction"):
		hint_text = "E / " + (NullRoomAuthorText.lookup("room.godot.8d8dafa7b06c19ae", "关上衣柜") if wardrobe_is_open else NullRoomAuthorText.lookup("room.godot.b39b2412e4549311", "打开衣柜"))
	elif target.is_in_group("mirror_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.fc51142708b84b99", "E / 查看镜子")
	elif target.is_in_group("clock_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.4e7c41b58e80fc77", "E / 查看时钟")
	elif target.is_in_group("bookshelf_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.9decdc6b5c0a37cb", "E / 检查书柜")
	elif target.is_in_group("curtain_interaction"):
		hint_text = "E / " + (NullRoomAuthorText.lookup("room.godot.4c63f0434bced08b", "放下窗帘") if window_blind_is_raised else NullRoomAuthorText.lookup("room.godot.20e1e64b03587db1", "拉起窗帘"))
	elif target.is_in_group("window_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.31ca3bcdd43ce7b0", "E / 查看窗户")
	elif target is BedsideDrawer:
		hint_text = "E / 推回抽屉" if target.opened else "E / 拉开抽屉"
	elif target.is_in_group("nightstand_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.368dda7ad653617c", "E / 检查床头柜")
	elif target.is_in_group("desk_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.6efbfb3a0d52750d", "E / 查看书桌")
	elif target.is_in_group("bed_interaction"):
		hint_text = NullRoomAuthorText.lookup("room.godot.baa93d386018f586", "E / 查看床")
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
		_restore_computer_chair_pulled_pose()
		player.global_position = computer_seated_position
		player.global_rotation = computer_seated_rotation
		head.position = computer_seated_head_position
		view_camera.position = computer_seated_camera_position
		pitch = computer_seated_pitch
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = true
	if computer_panel == null or not is_instance_valid(computer_panel):
		_open_computer_terminal()
	else:
		computer_panel.visible = true
		_set_computer_screen_power(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_minigame_audio_active(false)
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
		"aim-door":
			if not _e2e_aim_at_target("BedroomFurniture/RearDoor/DoorInteraction", Vector3.BACK):
				JavaScriptBridge.eval("window.__NULLROOM_E2E_COMMAND_ERROR = 'DoorInteraction target is missing';", true)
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


func _e2e_aim_at_target(target_path: String, approach_direction: Vector3, approach_distance: float = 1.0) -> bool:
	# E2E-only positioning lets automated checks exercise the real centre-reticle
	# interaction path without depending on a human finger/controller trajectory.
	var target_node := get_node_or_null(target_path) as Node3D
	if target_node == null:
		return false
	var saved_player_height := player.global_position.y
	player.velocity = Vector3.ZERO
	player.global_position = target_node.global_position + approach_direction.normalized() * approach_distance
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
	player.global_position = target.global_position + front_normal * 1.0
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
	if native_prologue_active or not _mirror_line.is_empty():return true
	if dialogue_ui != null and is_instance_valid(dialogue_ui) and dialogue_ui.is_dialogue_open():
		_hide_interaction_text()
		return true
	if not _is_modal_open():
		return is_instance_valid(room_pause) and room_pause.open_menu()
	if computer_page_name == "settings" and computer_ui.has("applets") and computer_ui["applets"].is_visible_in_tree():
		computer_ui["applets"].dismiss()
		return true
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
	var imported_desk_chair_set := get_node_or_null("BedroomFurniture/Desk/ImportedDeskChairSet") as Node3D
	var chair_seat_anchor: Node = computer_chair.get_node_or_null("Seat") if computer_chair != null and is_instance_valid(computer_chair) else null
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
		"interaction_text_visible": _is_room_dialogue_open() or _is_room_caption_visible(),
		"interaction_text": room_dialogue_body.text if _is_room_dialogue_open() and is_instance_valid(room_dialogue_body) else (room_caption_text.text if _is_room_caption_visible() else ""),
		"interaction_event_context": room_dialogue_context.text if _is_room_dialogue_open() and is_instance_valid(room_dialogue_context) else (room_caption_context if _is_room_caption_visible() else ""),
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
	var should_show := has_target and not _is_modal_open()
	var show_prompt_text := should_show and interaction_button == null
	var display_text := hint_text if has_target else NullRoomAuthorText.lookup("room.godot.3251d53d17287508", "对准物品后按 E 交互")
	var button_text := hint_text.replace("E / ", "") if has_target else NullRoomAuthorText.lookup("room.godot.99f1b08f6464952c", "交互")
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
	focus_ink.hold(should_show)
	if not should_show:
		return
	# Animate the ink only, never the actual hit rectangle. Press + release
	# on the edge must still count during the first frames of a new prompt.
	var host: Control = prompt_label if show_prompt_text else interaction_button
	if show_prompt_text:
		key_ink.present(button_text, "")
	else:
		action_ink.present(button_text, _interaction_motif(cached_look_target))
	host.modulate.a = 0.20
	interaction_hint_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	interaction_hint_tween.tween_property(host, "modulate:a", 1.0, 0.16)


func _interaction_motif(target: Node) -> String:
	if is_instance_valid(target):
		if target is BedsideDrawer:
			return "drawer"
		for motif in ["lamp","computer","wardrobe","curtain"]:
			if target.is_in_group(motif+"_interaction"):
				return motif
	return "inspect"


func _sync_action_press() -> void:
	if action_ink != null:
		action_ink.hold(mobile_touch_roles.values().has("interaction"))


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_clear_mobile_touch_state()


func _input(event: InputEvent) -> void:
	if not OS.has_feature("web") and get_tree().root.has_node(Loading.NODE_NAME):
		return
	if wake_phase in ["opening", "standing"]:
		get_viewport().set_input_as_handled()
		return
	if native_prologue_active and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E and _is_room_dialogue_open():
		dialogue_ui.advance_or_skip()
		get_viewport().set_input_as_handled()
		return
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
	# DialogueUI is a full-screen modal layer. Keep touch events away from the
	# first-person look/joystick router so taps cannot leak into camera control.
	if dialogue_ui != null and is_instance_valid(dialogue_ui) and dialogue_ui.is_dialogue_open():
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			return
	if not mobile_controls_active:
		return
	if computer_transition_active and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		_clear_mobile_touch_state()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.canceled:
			_release_mobile_screen_touch(touch.index)
			return
		var touch_role := str(mobile_touch_roles.get(touch.index, ""))
		# Do not rely on Button.pressed for Android/WebGL. Some embedded browsers
		# deliver the finger stream to the viewport before Godot's GUI mouse
		# emulation, so a visible prompt can appear clickable but never activate.
		# Capture the whole touch gesture here and invoke the same interaction
		# path exactly once when the finger is released inside the action button.
		if touch.pressed and _is_over_interaction_button(touch.position):
			mobile_touch_roles[touch.index] = "interaction"
			_sync_action_press()
			get_viewport().set_input_as_handled()
			return
		if not touch.pressed and touch_role == "interaction":
			mobile_touch_roles.erase(touch.index)
			_sync_action_press()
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
	if _wake_owns_room():
		return
	if not OS.has_feature("web") and get_tree().root.has_node(Loading.NODE_NAME):
		return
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
		else:
			# Do not reassign a left-side or extra finger mid-gesture.
			mobile_touch_roles[event.index] = "idle"
		return
	# World-space finger taps are intentionally not interactions anymore.
	# Fingers outside the joystick only steer the camera; scene actions require
	# the contextual interaction button / keyboard action after reticle selection.
	_release_mobile_screen_touch(event.index)


func _release_mobile_screen_touch(touch_index: int) -> void:
	var role := str(mobile_touch_roles.get(touch_index, ""))
	mobile_touch_roles.erase(touch_index)
	if role == "interaction":
		_sync_action_press()
	if role == "move" and touch_index == joystick_touch_index:
		joystick_touch_index = -1
		touch_move = Vector2.ZERO
		_reset_virtual_joystick()
	elif role == "look" and touch_index == look_touch_index:
		look_touch_index = -1
		look_last_position = Vector2.ZERO


func _clear_mobile_touch_state() -> void:
	mobile_touch_roles.clear()
	_sync_action_press()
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
	# Positions are already in the logical HUD space, independent of 3D quality.
	# Apply each displacement exactly once, including fine aim and reversals.
	# Do not gate on distance from the press: taps no longer activate objects.
	if not event.position.is_finite():
		return
	var look_delta := event.position - look_last_position
	look_last_position = event.position
	if not look_delta.is_finite() or look_delta == Vector2.ZERO:
		return
	# A fast flick can arrive as a single coalesced event. For unusually large
	# jumps, require its independent relative field to agree (allow rounding).
	# Re-anchoring above also prevents a rejected jump leaking into the next drag.
	if look_delta.length_squared() > MOBILE_LOOK_JUMP_CHECK_PIXELS * MOBILE_LOOK_JUMP_CHECK_PIXELS:
		if not event.relative.is_finite() or event.relative.distance_squared_to(look_delta) > 1.0:
			return
	_rotate_view(look_delta * touch_sensitivity)
	# Only a genuine camera drag dismisses this per-room onboarding cue.
	if mobile_look_hint != null and look_hint_distance < 8.0:
		look_hint_distance += look_delta.length()
		if look_hint_distance >= 8.0:
			create_tween().tween_property(mobile_look_hint, "modulate:a", 0.0, 0.34)


func _get_mobile_look_zone_start_x(viewport_width: float = -1.0) -> float:
	var width := viewport_width
	if width <= 0.0:
		width = get_viewport().get_visible_rect().size.x
	# Reserve the full joystick width plus a gutter before camera-look begins.
	# The previous 42% split overlapped the joystick on narrow portrait screens.
	var safe_start := width * 0.50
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
	if _is_modal_open():
		return
	interaction_request_pending = true
	pending_interaction_target = null
	look_target_refresh_timer = 0.0


func _interact_with_target(target: Node) -> void:
	interaction_attempt_count += 1
	interaction_last_target_name = str(target.name) if target != null and is_instance_valid(target) else ""
	if target == null or _is_modal_open():
		return
	# Play only material-matched Foley for the actual interaction.
	if target.is_in_group("door_interaction"):
		_interact_with_locked_door()
	elif target.is_in_group("lamp_interaction"):
		_toggle_bedside_lamp()
	elif target.is_in_group("computer_interaction"):
		if computer_transition_active:
			return
		if mirror_event_stage in [MIRROR_CLOSE_GAME,MIRROR_INSPECT]:
			_start_mirror_line("reminder", "你", "不会吧，是谁的恶作剧吗？")
			return
		_sit_at_computer_chair()
	elif target.is_in_group("wardrobe_interaction"):
		_toggle_wardrobe_interaction()
	elif target.is_in_group("mirror_interaction"):
		_inspect_story_mirror()
	elif target.is_in_group("clock_interaction"):
		_play_room_sound("clock")
		clock_checked_count += 1
		_show_interaction_text("我的时钟","滴答滴答地响，尽管它的时针并没有在动。")
	elif target.is_in_group("bookshelf_interaction"):
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.6a2c1601963ada46", "我的书柜"), NullRoomAuthorText.lookup("room.godot.fc77daa397526ff8", "最上面的是哲学书，低人一头的是经济学书，压在最底下的则是《基督山伯爵》，只有一本书被看完了，那显而易见。"))
	elif target.is_in_group("curtain_interaction"):
		_toggle_window_blind()
	elif target.is_in_group("window_interaction"):
		window_interaction_count += 1
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.da098a22509a9187", "我的窗户"), NullRoomAuthorText.lookup("room.godot.e05cae3d6440f2d0", "郊区的房子宁静又宽大，不过坏处嘛，最近的便利店有8公里。"))
	elif target is BedsideDrawer:
		if target.toggle():
			_play_room_sound("drawer")
	elif target.is_in_group("nightstand_interaction"):
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.c0b9e963ee6967a8", "我的床头柜"), "台灯旁放着一盒纸巾。")
	elif target.is_in_group("desk_interaction"):
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.3a377d4d385e0eb7", "我的书桌"), NullRoomAuthorText.lookup("room.godot.04fd57cc6decd0cf", "键盘下压着一张便签，上面练了六遍自己的签名。你也太漂亮了，当然指的是字。"))
	elif target.is_in_group("bed_interaction"):
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.5cfd73078e3aaf3f", "世界上最舒适的最暖和的最让人舍不得的床"), NullRoomAuthorText.lookup("room.godot.9e7905770a8660e6", "世界上最舒适的最暖和的最让人舍不得的床"))

func _on_bedside_drawer_slide_finished(is_open: bool) -> void:
	# Do not displace a different interaction if the player looked away and used it while sliding.
	if _is_modal_open():
		return
	_show_interaction_text(NullRoomAuthorText.lookup("room.godot.c0b9e963ee6967a8", "我的床头柜"), "拉开。" if is_open else "关上。", 2.2)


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

	# Drawer faces sit inside the padded nightstand/lamp interaction areas.
	# Test their exposed part first, respecting reach and solid occlusion.
	var nearest_drawer: BedsideDrawer = null
	var nearest_depth := INF
	for drawer in bedside_drawers:
		var depth := drawer.hit_depth(origin, direction)
		if depth >= nearest_depth or depth > _get_interaction_target_range(drawer):
			continue
		if _is_furniture_in_reach(drawer, player.global_position) and _has_clear_interaction_line(origin, origin + direction * depth, drawer):
			nearest_depth = depth
			nearest_drawer = drawer
	if nearest_drawer != null:
		return nearest_drawer

	var aim_distance := interaction_distance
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
		if ray_target != null and _is_furniture_in_reach(ray_target, player.global_position) and origin.distance_to(ray_position) <= _get_interaction_target_range(ray_target):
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
		if candidate == null or not _is_furniture_in_reach(candidate, player.global_position):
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
	var maximum_distance := _get_interaction_target_range(computer_target)
	if distance < 0.1 or distance > maximum_distance or not _is_furniture_in_reach(computer_target, player.global_position):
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
		# The animated chair is reparented into ComputerChairMotionRoot during
		# setup. Resolve that live assembly first; fall back to the scene's original
		# path only while the setup has not completed.
		var chair_assembly := get_node_or_null("BedroomFurniture/ComputerChairMotionRoot")
		if chair_assembly == null:
			chair_assembly = get_node_or_null("BedroomFurniture/DeskChair")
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
	_play_room_sound("door_lock")
	_keep_door_locked()
	_show_interaction_text(NullRoomAuthorText.lookup("room.godot.e3c5a9d7327ad589", "我的房门"), NullRoomAuthorText.lookup("room.godot.ccc89ce4f639bc0f", "怎么打不开？原来是我自己锁上了！"))


func _toggle_door() -> void:
	# Compatibility shim for old callers: the rear door is permanently locked.
	_keep_door_locked()

func _computer_audio_open() -> bool:
	return is_instance_valid(computer_panel) and computer_panel.is_visible_in_tree()


func _restore_world_master_mute() -> void:
	var master := AudioServer.get_bus_index("Master")
	if master >= 0:
		AudioServer.set_bus_mute(master, master_muted_before_minigame)


func _set_minigame_audio_active(active: bool) -> void:
	if active == minigame_audio_active:
		return
	minigame_audio_active = active
	# The embedded game shares the master. Stop room voices and mute only
	# the bedroom bus on native; the legacy Web iframe uses a separate mixer.
	if not OS.has_feature("web"):
		_sync_world_audio_context()
		return
	if active:
		var master := AudioServer.get_bus_index("Master")
		if master >= 0:
			# Godot and DARK RUINS are different audio contexts on Web.
			# Mute even untracked sounds in this world, not the game iframe.
			master_muted_before_minigame = AudioServer.is_bus_mute(master)
			AudioServer.set_bus_mute(master, true)
	else:
		_restore_world_master_mute()
	_sync_world_audio_context()


func _poll_web_minigame_audio(delta: float) -> void:
	if not OS.has_feature("web") or not (_computer_audio_open() or minigame_audio_active):
		return
	web_game_audio_poll += delta
	if web_game_audio_poll < 0.10:
		return
	web_game_audio_poll = 0.0
	var host_is_in_minigame := bool(JavaScriptBridge.eval("window.__NULLROOM_MINIGAME_AUDIO_ACTIVE === true", true))
	if host_is_in_minigame:
		computer_return_pending = true
		_set_minigame_audio_active(true)
	elif not computer_return_pending:
		_set_minigame_audio_active(false)


func _sync_world_audio_context() -> void:
	var next_mode := WorldAudioMode.BEDROOM
	if minigame_audio_active:
		next_mode = WorldAudioMode.MINIGAME
	elif _computer_audio_open():
		next_mode = WorldAudioMode.COMPUTER
	if next_mode != world_audio_mode:
		world_audio_mode = next_mode
		for sound: AudioStreamPlayer in room_audio_players.values():
			sound.stop()
		active_room_sfx_name = ""
		_stop_footstep_clip()
		var index := AudioServer.get_bus_index(BEDROOM_AUDIO_BUS)
		if index >= 0:
			AudioServer.set_bus_mute(index, world_audio_mode != WorldAudioMode.BEDROOM)
	_start_room_ambience()


func _init_room_audio() -> void:
	# Keep the game's own master bus audible. Browser output still obeys the
	# device's media volume, but a muted/attenuated Godot Master bus must not
	# silently suppress every room sound.
	var master_bus_index := AudioServer.get_bus_index("Master")
	if master_bus_index >= 0 and OS.has_feature("web"):
		AudioServer.set_bus_mute(master_bus_index, false)
		AudioServer.set_bus_volume_db(master_bus_index, 0.0)

	var bedroom_bus := AudioServer.get_bus_index(BEDROOM_AUDIO_BUS)
	if bedroom_bus < 0:
		AudioServer.add_bus()
		bedroom_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bedroom_bus, BEDROOM_AUDIO_BUS)
		AudioServer.set_bus_send(bedroom_bus, "Master")
	AudioServer.set_bus_mute(bedroom_bus, false)
	if is_instance_valid(dialogue_ui):
		for node in dialogue_ui.find_children("*", "AudioStreamPlayer", true, false):
			(node as AudioStreamPlayer).bus = BEDROOM_AUDIO_BUS

	var original_volume_by_name := {
		"ambient": -10.0,
		"computer_idle": -12.0,
		"footsteps": -8.0,
		"wardrobe": -6.0,
		"door_lock": -8.0,
		"lamp_switch": -8.0,
		"clock": -18.0,
		"drawer": -9.0,
		"keyboard": -14.0,
		"keyboard_b": -14.0,
		"keyboard_c": -14.0,
		"mirror": -14.0,
		"wardrobe_close": -6.0,
		"chair_pull": -8.0,
		"chair_push": -8.0,
		"curtain_raise": -11.0,
		"curtain_lower": -11.0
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
		if stream is AudioStreamOggVorbis and audio_name in ["ambient", "clock", "computer_idle"]:
			(stream as AudioStreamOggVorbis).loop = true
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = audio_name in ["ambient", "footsteps", "clock"]
		var player_audio := AudioStreamPlayer.new()
		player_audio.name = "RoomAudio_" + audio_name
		player_audio.stream = stream
		# The browser default sample path can lose dynamically-looped MP3 playback.
		# Use the engine stream mixer for the movement loop on Web.
		if OS.has_feature("web") and audio_name == "footsteps":
			player_audio.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player_audio.volume_db = float(original_volume_by_name.get(audio_name, -10.0)) + ROOM_AUDIO_GAIN_DOUBLING_DB
		player_audio.bus = "Master" if audio_name == "computer_idle" else BEDROOM_AUDIO_BUS
		player_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		player_audio.stream_paused = false
		add_child(player_audio)
		room_audio_players[audio_name] = player_audio
	for clip_index in range(1, 5):
		var clip_path := "res://Audio/NULL_ROOM_Audio/wood_step_real_%02d.wav" % clip_index
		if ResourceLoader.exists(clip_path):
			var clip := load(clip_path) as AudioStream
			if clip != null:
				real_footstep_clips.append(clip)
	if OS.has_feature("web"):
		# Do not consume the browser's autoplay attempt during scene startup.
		room_audio_unlocked = false
	else:
		room_audio_unlocked = true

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
	if OS.has_feature("web") and not bool(JavaScriptBridge.eval("window.__NULLROOM_GODOT_AUDIO_CONTEXT?.state === 'running'", true)):
		return
	room_audio_unlocked = true
	_start_room_ambience()

func _start_room_ambience() -> void:
	# Guard the players, not the bus: paper, dialogue and the landing step
	# stay audible, even when an audio unlock or context change happens early.
	if _wake_owns_room() or not is_inside_tree() or not room_audio_unlocked or world_audio_mode == WorldAudioMode.MINIGAME:
		return
	# Only the current context's loops may start, including after WebAudio unlock.
	var loops := ["computer_idle"] if world_audio_mode == WorldAudioMode.COMPUTER else ["ambient", "clock"]
	for loop_name in loops:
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
	if player_is_seated_at_computer:
		var keys := ["keyboard", "keyboard_b", "keyboard_c"]
		_play_room_sound(keys[randi_range(0, keys.size() - 1)])

func _play_room_sound(audio_name: String) -> void:
	if world_audio_mode != WorldAudioMode.BEDROOM or audio_name == "computer_idle":
		return
	if audio_name in ["ambient", "clock"]:
		_start_room_ambience()
		return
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
	# Independent Foley channels: never cut off footsteps or the room/clock beds
	# when a switch, drawer or wardrobe plays. Avoid restarting a running loop.
	if audio_name == "footsteps" and audio_player.playing:
		return
	if audio_name != "footsteps":
		active_room_sfx_name = audio_name
	audio_player.play()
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
	if audio_player.playing:
		audio_player.stop()

func _play_footstep() -> void:
	if world_audio_mode != WorldAudioMode.BEDROOM:
		return
	if not room_audio_unlocked and OS.has_feature("web"):
		return
	var footsteps_player := room_audio_players.get("footsteps") as AudioStreamPlayer
	if footsteps_player == null or not is_instance_valid(footsteps_player):
		return
	footsteps_player.stream_paused = false
	if not real_footstep_clips.is_empty():
		footstep_variant = (footstep_variant + 1) % real_footstep_clips.size()
		footsteps_player.stream = real_footstep_clips[footstep_variant]
		footsteps_player.pitch_scale = 1.0
		footsteps_player.play()
	elif footsteps_player.stream != null and not footsteps_player.playing:
		footsteps_player.play()

func _stop_footstep_clip() -> void:
	# Let a real one-shot finish; stop only the legacy continuous loop.
	if real_footstep_clips.is_empty():
		_stop_room_sound("footsteps")
	footstep_motion_grace = 0.0
	footstep_timer = 0.0
	footstep_was_moving = false

func _update_footstep_audio(delta: float) -> void:
	var real_velocity := player.get_real_velocity()
	var horizontal_speed := Vector2(real_velocity.x, real_velocity.z).length()
	var moving_on_floor := horizontal_speed >= 0.12 and (player.is_on_floor() or absf(real_velocity.y) < 0.35)
	if moving_on_floor:
		footstep_motion_grace = 0.15
	else:
		footstep_motion_grace = maxf(0.0, footstep_motion_grace - delta)
	if footstep_motion_grace <= 0.0 or _is_modal_open() or player_is_seated_at_computer:
		if footstep_was_moving:
			_stop_footstep_clip()
		return
	if not room_audio_unlocked and OS.has_feature("web"):
		return
	if not footstep_was_moving:
		footstep_timer = 0.0
		footstep_was_moving = true
	footstep_timer -= delta
	if footstep_timer <= 0.0 and moving_on_floor:
		_play_footstep()
		footstep_timer = clampf(0.85 / maxf(horizontal_speed, 0.2), 0.40, 0.62)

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
	_show_interaction_text(NullRoomAuthorText.lookup("room.godot.a5c1c0e620ee2a78", "我的床头灯"), NullRoomAuthorText.lookup("room.godot.8b1c0cc5f5fdaab7", "打开它，这是正确的。") if bedside_lamp_is_on else NullRoomAuthorText.lookup("room.godot.c8e705f6181d227c", "关掉它，无疑是错误的。"))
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
	prompt_label.anchor_top = 0.5
	prompt_label.anchor_bottom = 0.5
	prompt_label.offset_left = -180
	prompt_label.offset_right = 180
	prompt_label.offset_top = 26.0
	prompt_label.offset_bottom = 72.0
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.text = NullRoomAuthorText.lookup("room.godot.3251d53d17287508", "对准物品后按 E 交互")
	prompt_label.visible = false
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label.self_modulate.a = 0.0
	prompt_label.clip_text = true
	_apply_ui_theme(prompt_label)
	layer.add_child(prompt_label)
	key_ink = RoomInk.new()
	key_ink.mount(prompt_label, RoomInk.Part.KEY)

	# A small, persistent center reticle makes the raycast target direction explicit.
	crosshair_label = Label.new()
	crosshair_label.name = "CenterCrosshair"
	crosshair_label.text = ""
	crosshair_label.anchor_left = 0.5
	crosshair_label.anchor_right = 0.5
	crosshair_label.anchor_top = 0.5
	crosshair_label.anchor_bottom = 0.5
	crosshair_label.offset_left = -16.0
	crosshair_label.offset_top = -16.0
	crosshair_label.offset_right = 16.0
	crosshair_label.offset_bottom = 16.0
	crosshair_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_ui_theme(crosshair_label)
	layer.add_child(crosshair_label)
	focus_ink = RoomInk.new()
	focus_ink.mount(crosshair_label, RoomInk.Part.FOCUS)


	# Use the supplied translucent, feathered NULL ROOM dialogue system.
	dialogue_ui = DialogueUIScene.instantiate() as DialogueUI
	if dialogue_ui != null:
		add_child(dialogue_ui)
		dialogue_ui.set_mobile_mode(mobile_controls_active)
		var text_nodes := _configure_room_event_presentation(dialogue_ui)
		room_dialogue_body = text_nodes.get("body")
		room_dialogue_context = text_nodes.get("context")
		dialogue_ui.dialogue_opened.connect(_on_room_dialogue_opened)
		dialogue_ui.dialogue_closed.connect(_on_room_dialogue_closed)
		dialogue_ui.line_completed.connect(_on_room_line_completed)
	else:
		push_error("Dialogue UI scene could not be instantiated.")


func _wake_owns_room() -> bool:
	return wake_phase in ["opening", "dialogue", "standing"]


func _prepare_wake_on_bed() -> void:
	var bed := get_node("BedroomFurniture/Bed") as Node3D
	wake_phase = "opening"
	native_prologue_active = true
	wake_lids = BedWake.make_lids(self)
	view_camera.global_transform = BedWake.pose(bed.to_global(Vector3(-0.06, 1.19, -1.13)), Vector3(0.21, 0.89, 0.42), -7.0)
	# Retain the gameplay capsule at its safe spawn until the cutscene ends.
	var avatar := player_character_root
	if avatar != null:
		wake_saved_character_visible = avatar.visible
		avatar.hide()
	if joystick_base != null:
		wake_saved_joystick = joystick_base.visible
		joystick_base.hide()
	if interaction_button != null:
		interaction_button.hide()
		interaction_button.disabled = true
	if crosshair_label != null:
		crosshair_label.hide()
	_clear_mobile_touch_state()


func _wake_move_camera(target: Transform3D, duration: float, ease_kind := Tween.EASE_IN_OUT) -> PropertyTweener:
	return wake_tween.tween_property(view_camera, "global_transform", target, duration).set_trans(Tween.TRANS_SINE).set_ease(ease_kind)


func _set_wake_lid_open(value: float) -> void:
	if wake_lids != null:
		wake_lids.set_shader_parameter("open_amount", value)


func _open_wake_eyes() -> void:
	if wake_phase != "opening":
		return
	var bed := get_node("BedroomFurniture/Bed") as Node3D
	wake_tween = create_tween()
	wake_tween.tween_interval(0.14)
	_wake_move_camera(BedWake.pose(bed.to_global(Vector3(-0.025, 1.17, -1.08)), Vector3(0.47, 0.28, 0.84), -4.0), 0.85)
	wake_tween.parallel().tween_method(_set_wake_lid_open, 0.0, 0.76, 0.71).set_trans(Tween.TRANS_SINE)
	wake_tween.tween_method(_set_wake_lid_open, 0.76, 0.24, 0.13).set_trans(Tween.TRANS_SINE)
	wake_tween.tween_method(_set_wake_lid_open, 0.24, 1.0, 0.38).set_trans(Tween.TRANS_SINE)
	_wake_move_camera(BedWake.pose(bed.to_global(Vector3(0.05, 1.18, -1.04)), Vector3(0.77, -0.07, 0.64), -2.6), 0.58)
	await wake_tween.finished
	var lid := get_node_or_null("WakeLids")
	if lid != null:
		lid.queue_free()
	wake_lids = null
	wake_phase = "dialogue"
	if is_instance_valid(dialogue_ui):
		_set_room_event_context("序章", Color("#AAC0C9"))
		if dialogue_ui.start_dialogue(Prologue.dialogue(), "0"):
			return
	_get_out_of_bed()


func _on_room_line_completed(node_id: String) -> void:
	if wake_phase != "dialogue" or node_id != Prologue.TISSUE_CUE_NODE or wake_tissue_taken or wake_tissue_busy:
		return
	if dialogue_ui.manager.current_dialogue_id != Prologue.ID or not is_instance_valid(bedside_tissues) or not bedside_tissues.call("can_reach"):
		return
	wake_tissue_busy = true
	dialogue_ui.set_advance_held(true)
	_take_bedside_tissue.call_deferred()


func _take_bedside_tissue() -> void:
	var bed := get_node("BedroomFurniture/Bed") as Node3D
	var rest := view_camera.global_transform
	var lean := bed.to_global(Vector3(0.86, 1.22, -1.02))
	await bedside_tissues.call("take_sheet", view_camera, lean, rest)
	wake_tissue_taken = bool(bedside_tissues.get("taken"))
	wake_tissue_busy = false
	dialogue_ui.set_advance_held(false)


func _bedside_standing_position(bed: Node3D) -> Vector3:
	var player_collider := player.get_node("CollisionShape3D") as CollisionShape3D
	var capsule := player_collider.shape as CapsuleShape3D
	var bed_shape := bed.get_node("CollisionShape3D") as CollisionShape3D
	var box := bed_shape.shape as BoxShape3D
	var side := bed.to_global(Vector3(box.size.x * 0.5, 0.0, 0.6))
	var forward := bed.global_basis.z.normalized()
	var into_room := bed.global_basis.x.normalized()
	var height := BEDROOM_FLOOR_TOP_Y + capsule.height * 0.5 + 0.014
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	query.collide_with_areas = false
	for gap in [0.14, 0.28, 0.43]:
		for offset in [0.0, 0.24, -0.24, 0.48]:
			var candidate := side + into_room * (capsule.radius + float(gap)) + forward * float(offset)
			candidate.y = height
			query.transform = Transform3D(Basis.IDENTITY, candidate)
			if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				return candidate
	return safe_spawn_position


func _get_out_of_bed() -> void:
	if wake_phase != "dialogue":
		return
	wake_phase = "standing"
	var bed := get_node("BedroomFurniture/Bed") as Node3D
	var standing := _bedside_standing_position(bed)
	var direction := Vector3(0.98, -0.038, -0.18).normalized()
	var eyes := standing + PLAYER_CAMERA_FIRST_PERSON_POSITION
	wake_tween = create_tween()
	wake_tween.tween_interval(0.18)
	# Lift shoulders; pivot hips to the aisle; lean onto both feet; then rise.
	_wake_move_camera(BedWake.pose(bed.to_global(Vector3(0.35, 1.58, 0.07)), Vector3(0.81, -0.27, 0.57), -3.5), 0.80)
	_wake_move_camera(BedWake.pose(bed.to_global(Vector3(0.99, 1.50, 0.48)), Vector3(0.96, -0.45, 0.16), 2.4), 0.54)
	_wake_move_camera(BedWake.pose(Vector3(eyes.x - 0.11, eyes.y - 0.28, eyes.z), Vector3(0.98, -0.30, -0.08), 1.0), 0.30)
	wake_tween.tween_callback(_play_footstep)
	_wake_move_camera(BedWake.pose(eyes, direction), 0.64, Tween.EASE_OUT)
	await wake_tween.finished

	# Transfer the exact end pose to the walking controller without a camera cut.
	player.global_position = standing
	player.global_rotation = Vector3(0.0, atan2(-direction.x, -direction.z), 0.0)
	player.velocity = Vector3.ZERO
	pitch = asin(direction.y)
	head.rotation = Vector3(pitch, 0.0, 0.0)
	view_camera.transform = Transform3D(Basis.IDENTITY, PLAYER_CAMERA_FIRST_PERSON_POSITION)
	player.reset_physics_interpolation()
	safe_spawn_position = standing
	var avatar := player_character_root
	if avatar != null:
		avatar.visible = wake_saved_character_visible
	_clear_mobile_touch_state()
	_clear_physics_interaction_target()
	if joystick_base != null:
		joystick_base.visible = wake_saved_joystick
	native_prologue_active = false
	wake_phase = "done"
	_sync_world_audio_context()
	if not mobile_controls_active and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_room_dialogue_open() -> bool:
	return is_instance_valid(dialogue_ui) and dialogue_ui.is_dialogue_open()


func _configure_room_event_presentation(ui: DialogueUI) -> Dictionary:
	# Grain is decoration, not a minimum panel height. Its native texture
	# dimensions would force the footer below the edge on a compact screen.
	var grain := ui.get_node_or_null("DialogueRoot/DialogueBox/GrainOverlay") as TextureRect
	if grain != null:
		grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var speaker := ui.get_node_or_null("DialogueRoot/SpeakerBadge/BadgeRow/SpeakerLabel") as Label
	if speaker != null:
		# The source badge resets its width for every speaker. Allow the
		# short authored room names to establish their own minimum width.
		speaker.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var margin := ui.get_node_or_null("DialogueRoot/DialogueBox/ContentMargin") as MarginContainer
	if margin != null:
		margin.add_theme_constant_override("margin_top", 9)
		margin.add_theme_constant_override("margin_bottom", 8)
	var body_row := ui.get_node_or_null("DialogueRoot/DialogueBox/ContentMargin/BodyRow")
	if body_row == null:
		return {}
	var body := body_row.get_node_or_null("DialogueBody") as RichTextLabel
	if body != null:
		# Editable event copy is always literal text, not executable Godot markup.
		# Keep the standalone package demo's optional BBCode behavior unchanged.
		body.bbcode_enabled = false
	var footer := body_row.get_node_or_null("FooterRow") as HBoxContainer
	if footer == null:
		return {"body": body}
	var context := Label.new()
	context.name = "RoomEventContext"
	context.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	context.add_theme_font_size_override("font_size", 11)
	context.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.025, 0.90))
	context.add_theme_constant_override("outline_size", 2)
	_apply_ui_theme(context)
	footer.add_child(context)
	footer.move_child(context, 0)
	return {"body": body, "context": context}


func _set_room_event_context(heading_text: String, accent: Color, passive: bool = false) -> void:
	var ui := room_caption_layer if passive else dialogue_ui
	var context := room_caption_footer if passive else room_dialogue_context
	# The feather edges keep their texture margins; reserve less inner padding
	# so a two- or three-line caption fits above the footer on a phone.
	var panel := ui.get_node_or_null("DialogueRoot/DialogueBox") as PanelContainer
	if panel != null:
		var style := panel.get_theme_stylebox("panel") as StyleBoxTexture
		if style != null:
			style.content_margin_top = 12.0
			style.content_margin_bottom = 8.0
			style.content_margin_left = 25.0
			style.content_margin_right = 25.0
	if not is_instance_valid(context):
		return
	context.text = _dialogue_status_for(heading_text)
	context.add_theme_color_override("font_color", accent.lerp(Color(0.86, 0.82, 0.73), 0.30))


func _dialogue_accent_for(heading_text: String) -> Color:
	if heading_text.contains("镜"):
		return Color(0.55, 0.70, 0.78, 0.96)
	if heading_text.contains("时钟"):
		return Color(0.78, 0.66, 0.46, 0.96)
	if heading_text.contains("窗"):
		return Color(0.48, 0.66, 0.70, 0.96)
	if heading_text.contains("衣柜") or heading_text.contains("房门"):
		return Color(0.69, 0.59, 0.48, 0.96)
	return Color(0.68, 0.75, 0.69, 0.96)


func _dialogue_status_for(heading_text: String) -> String:
	if heading_text=="序章":
		return "PROLOGUE / AWAKENING"
	if heading_text.contains("镜"):
		return "SELF / REFLECTION"
	if heading_text.contains("时钟"):
		return "TIME / TRACE"
	if heading_text.contains("窗"):
		return "WINDOW / SIGNAL"
	if heading_text.contains("衣柜") or heading_text.contains("房门"):
		return "ROOM / MEMORY"
	return "ROOM / OBSERVATION"


func _is_room_caption_visible() -> bool:
	return is_instance_valid(room_caption_card) and room_caption_card.is_visible_in_tree()


func _build_room_caption() -> void:
	# The furniture uses the same authored scene/artwork as a regular conversation.
	# An independent instance keeps its timed lines from owning the modal input.
	room_caption_layer = DialogueUIScene.instantiate() as DialogueUI
	room_caption_layer.name = "RoomCaptionLayer"
	room_caption_layer.passive_mode = true
	add_child(room_caption_layer)
	room_caption_layer.set_mobile_mode(mobile_controls_active)
	var text_nodes := _configure_room_event_presentation(room_caption_layer)
	room_caption_text = text_nodes.get("body")
	room_caption_footer = text_nodes.get("context")
	room_caption_card = room_caption_layer.get_node("DialogueRoot/DialogueBox") as PanelContainer


func _show_interaction_text(heading_text: String, body_text: String, duration: float = -1.0, over_game: bool = false) -> void:
	if _is_room_dialogue_open() or body_text.strip_edges().is_empty() or not is_instance_valid(dialogue_ui):
		return
	if not is_instance_valid(room_caption_layer):
		_build_room_caption()
	if room_caption_fade != null and room_caption_fade.is_valid():
		room_caption_fade.kill()
	room_caption_layer.layer = 140 if over_game else 19
	room_caption_layer.process_mode = Node.PROCESS_MODE_ALWAYS if over_game else Node.PROCESS_MODE_INHERIT
	room_caption_layer.passive_typewriter = not over_game
	if is_instance_valid(room_caption_footer):
		# Keep event metadata for telemetry, not a diagnostic-looking label
		# over an ordinary piece of furniture.
		room_caption_footer.visible = over_game
	room_caption_layer.set_mobile_mode(mobile_controls_active)
	room_caption_layer.show()
	room_caption_context = _dialogue_status_for(heading_text)
	var tint := _dialogue_accent_for(heading_text)
	_set_room_event_context(heading_text, tint, true)
	var data := {
		"id": "room_interaction",
		"characters": {"room": {"display_name": heading_text, "accent_color": "#" + tint.to_html(false)}},
		"nodes": {"line": {"speaker": "room", "text": body_text}}
	}
	if not room_caption_layer.start_dialogue(data, "line"):
		return
	var lifetime := duration if duration > 0.0 else clampf(2.45 + 0.068 * body_text.length(), 2.8, 7.0)
	if room_caption_layer.passive_typewriter and duration <= 0.0:
		lifetime = maxf(lifetime, room_caption_layer.estimate_typewriter_time() + 1.45 + room_caption_layer.config.close_duration_sec)
	room_caption_fade = room_caption_layer.create_tween()
	room_caption_fade.tween_interval(maxf(.10, lifetime - room_caption_layer.config.close_duration_sec))
	room_caption_fade.tween_callback(room_caption_layer.close_dialogue)


func _clear_room_caption() -> void:
	if room_caption_fade != null and room_caption_fade.is_valid():
		room_caption_fade.kill()
	if is_instance_valid(room_caption_layer):
		room_caption_layer.hide()
		room_caption_layer.close_dialogue()


func _on_room_dialogue_opened(_dialogue_id: String) -> void:
	_clear_room_caption()
	if mobile_look_hint != null:
		mobile_look_hint.hide()
	if crosshair_label != null:
		crosshair_label.hide()
	if prompt_label != null:
		prompt_label.hide()
	# Clock pages can atomically replace one another without a close signal.
	# Hold the original HUD state until the last visible line actually closes.
	if dialogue_owns_room_input:
		return
	dialogue_owns_room_input = true
	if mobile_controls_active:
		_clear_mobile_touch_state()
		if joystick_base != null and is_instance_valid(joystick_base):
			dialogue_previous_joystick_visible = joystick_base.visible
			joystick_base.visible = false
		if interaction_button != null and is_instance_valid(interaction_button):
			dialogue_previous_interaction_button_visible = interaction_button.visible
			dialogue_previous_interaction_button_disabled = interaction_button.disabled
			interaction_button.visible = false
			interaction_button.disabled = true
	elif not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_room_dialogue_closed(dialogue_id: String) -> void:
	if _is_room_dialogue_open():
		return
	if dialogue_id==Prologue.ID:
		if wake_phase == "dialogue":
			_get_out_of_bed()
		else:
			native_prologue_active = false
	dialogue_owns_room_input = false
	if mobile_controls_active:
		if joystick_base != null and is_instance_valid(joystick_base):
			joystick_base.visible = dialogue_previous_joystick_visible
		if interaction_button != null and is_instance_valid(interaction_button):
			interaction_button.visible = dialogue_previous_interaction_button_visible
			interaction_button.disabled = dialogue_previous_interaction_button_disabled
	elif _mirror_line != "crash" and (computer_panel == null or not computer_panel.visible):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if dialogue_id == DialogueUI.MIRROR_ID:
		var finished := _mirror_line
		_restore_mirror_line()
		if finished == "crash" and mirror_event_stage == MIRROR_CLOSE_GAME and is_instance_valid(native_dark_ruins):
			if dialogue_ui.line_confirmed:
				_release_mirror_close_prompt()
			else:
				# A forced close cannot unlock the game or leave it stuck on hold.
				_start_mirror_thought()
		elif finished == "inspect" and dialogue_ui.line_confirmed:
			_finish_mirror_inspection()


func _hide_interaction_text() -> void:
	_clear_room_caption()
	if dialogue_ui != null and is_instance_valid(dialogue_ui) and dialogue_ui.is_dialogue_open():
		dialogue_ui.close_dialogue()


func _show_wardrobe_panel() -> void:
	if wardrobe_is_open:
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.dc13d2485c498ae4", "我的衣柜"), NullRoomAuthorText.lookup("room.godot.44aa1d2bec07cefe", "柜门打开了，里面什么也没有，多少天没洗衣服了。"))
	else:
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.dc13d2485c498ae4", "我的衣柜"), NullRoomAuthorText.lookup("room.godot.a7777f93e050b419", "合上柜门之前反思一下，然后交给明天的自己！"))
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
		_show_interaction_text(NullRoomAuthorText.lookup("room.godot.12bf47489e73c37a", "我的窗帘"), NullRoomAuthorText.lookup("room.godot.b185c66a45f03506", "拉绳绷住了。"))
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
	_stop_room_sound("curtain_lower" if window_blind_is_raised else "curtain_raise")
	_play_room_sound("curtain_raise" if window_blind_is_raised else "curtain_lower")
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
	_show_interaction_text(NullRoomAuthorText.lookup("room.godot.12bf47489e73c37a", "我的窗帘"), NullRoomAuthorText.lookup("room.godot.7a14539fb3fb6b03", "把窗帘拉起来，你突然意识到房子的安全系数跟滚木没有什么区别。") if window_blind_is_raised else NullRoomAuthorText.lookup("room.godot.b295cc5063f40eb6", "你放下窗帘，这样会看上去似乎安全一些了。"))


func _toggle_wardrobe_interaction(show_note: bool = true) -> void:
	wardrobe_is_open = not wardrobe_is_open
	# Keep the shared save flag in sync, but let the 3D world own the actual
	# door state and animation rather than delegating them to the legacy game.
	_stop_room_sound("wardrobe_close" if wardrobe_is_open else "wardrobe")
	_play_room_sound("wardrobe" if wardrobe_is_open else "wardrobe_close")
	_set_wardrobe_visual_state(wardrobe_is_open, true)
	if show_note:
		_show_wardrobe_panel()

func _is_modal_open() -> bool:
	# DialogueUI lowers its open flag at fade-out start; retain story input until its close signal.
	if not _mirror_line.is_empty():
		return true
	var computer_open := computer_panel != null and computer_panel.visible
	var dialogue_open := dialogue_ui != null and is_instance_valid(dialogue_ui) and dialogue_ui.is_dialogue_open()
	return _wake_owns_room() or native_prologue_active or computer_open or dialogue_open or (is_instance_valid(room_pause) and room_pause.opened)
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

	# Start warming up the physical CRT while the chair is pulled, before
	# the fullscreen desktop takes over. Reopening the UI won't restart it.
	_set_computer_screen_power(true)
	computer_transition_active = true
	computer_seat_phase_history.clear()
	_clear_mobile_touch_state()
	pre_computer_seat_position = player.global_position
	pre_computer_seat_rotation = player.global_rotation
	pre_computer_seat_head_position = head.position
	pre_computer_seat_camera_position = view_camera.position
	pre_computer_seat_pitch = pitch

	# Pull one shared transform: the chair body, four collision legs and the
	# split imported mesh cannot drift apart because they have separate parents.
	if computer_chair_motion_root != null and is_instance_valid(computer_chair_motion_root) and not computer_chair_is_pulled:
		_set_computer_seat_phase("pulling_chair")
		computer_chair_motion_active = true
		computer_transition_tween = create_tween()
		_stop_room_sound("chair_push")
		_play_room_sound("chair_pull")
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

func _stand_from_computer_chair() -> void:
	if not player_is_seated_at_computer:
		return
	_set_computer_screen_power(false)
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
	stand_tween.tween_property(view_camera, "position", pre_computer_seat_camera_position, COMPUTER_SEAT_TRANSITION_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stand_tween.finished.connect(func():
		pitch = pre_computer_seat_pitch
		player.velocity = Vector3.ZERO
		player_is_seated_at_computer = false
		_set_computer_seat_phase("stowing_chair")
		computer_transition_tween = null
		_animate_computer_chair_back_under_desk()
	)

class W98Bevel extends StyleBox:
	const RAISED := 0
	const SUNKEN := 1
	const PRESSED := 2
	const FLAT := 3
	const GROOVE := 4
	const FOCUS := 5
	const TITLE := 6
	const TASKBAR := 7

	var kind: int = 0
	var face: Color = Color(0.753, 0.753, 0.753, 1.0)
	var title_from: Color = Color(0.0, 0.0, 0.502, 1.0)
	var title_to: Color = Color(0.063, 0.518, 0.816, 1.0)

	func _fill(ci: RID, r: Rect2, c: Color) -> void:
		if r.size.x > 0.0 and r.size.y > 0.0:
			RenderingServer.canvas_item_add_rect(ci, r, c)

	func _edges(ci: RID, r: Rect2, top_left: Color, bottom_right: Color) -> void:
		var x := r.position.x
		var y := r.position.y
		var w := r.size.x
		var h := r.size.y
		_fill(ci, Rect2(x, y, w, 1.0), top_left)
		_fill(ci, Rect2(x, y, 1.0, h), top_left)
		_fill(ci, Rect2(x, y + h - 1.0, w, 1.0), bottom_right)
		_fill(ci, Rect2(x + w - 1.0, y, 1.0, h), bottom_right)

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var white := Color(1.0, 1.0, 1.0, 1.0)
		var light := Color(0.875, 0.875, 0.875, 1.0)
		var shadow := Color(0.502, 0.502, 0.502, 1.0)
		var black := Color(0.0, 0.0, 0.0, 1.0)
		match kind:
			RAISED:
				_fill(to_canvas_item, rect, face)
				_edges(to_canvas_item, rect, white, black)
				_edges(to_canvas_item, rect.grow(-1.0), light, shadow)
			PRESSED:
				_fill(to_canvas_item, rect, face)
				_edges(to_canvas_item, rect, black, black)
				_edges(to_canvas_item, rect.grow(-1.0), shadow, shadow)
			SUNKEN:
				_fill(to_canvas_item, rect, face)
				_edges(to_canvas_item, rect, shadow, white)
				_edges(to_canvas_item, rect.grow(-1.0), black, light)
			GROOVE:
				_edges(to_canvas_item, rect, shadow, white)
				_edges(to_canvas_item, rect.grow(-1.0), white, shadow)
			FOCUS:
				var inner := rect.grow(-4.0)
				var step := 0.0
				while step < inner.size.x:
					_fill(to_canvas_item, Rect2(inner.position.x + step, inner.position.y, 1.0, 1.0), black)
					_fill(to_canvas_item, Rect2(inner.position.x + step, inner.position.y + inner.size.y - 1.0, 1.0, 1.0), black)
					step += 2.0
				step = 0.0
				while step < inner.size.y:
					_fill(to_canvas_item, Rect2(inner.position.x, inner.position.y + step, 1.0, 1.0), black)
					_fill(to_canvas_item, Rect2(inner.position.x + inner.size.x - 1.0, inner.position.y + step, 1.0, 1.0), black)
					step += 2.0
			TITLE:
				var strips := 24
				for i in range(strips):
					var t := float(i) / float(strips - 1)
					var x0 := rect.position.x + floorf(rect.size.x * float(i) / float(strips))
					var x1 := rect.position.x + floorf(rect.size.x * float(i + 1) / float(strips))
					_fill(to_canvas_item, Rect2(x0, rect.position.y, x1 - x0, rect.size.y), title_from.lerp(title_to, t))
			TASKBAR:
				_fill(to_canvas_item, rect, face)
				_fill(to_canvas_item, Rect2(rect.position.x, rect.position.y, rect.size.x, 1.0), light)
				_fill(to_canvas_item, Rect2(rect.position.x, rect.position.y + 1.0, rect.size.x, 1.0), white)
			_:
				_fill(to_canvas_item, rect, face)


class W98Icon extends Control:
	var kind: String = "folder"

	func _init(icon_kind: String = "folder", px: float = 32.0) -> void:
		kind = icon_kind
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
		var u := custom_minimum_size.x / 32.0
		draw_rect(Rect2(x * u, y * u, w * u, h * u), c)

	func _monitor(screen: Color) -> void:
		var silver := Color(0.753, 0.753, 0.753, 1.0)
		var dark := Color(0.35, 0.35, 0.35, 1.0)
		_r(3.0, 3.0, 26.0, 19.0, Color.BLACK)
		_r(4.0, 4.0, 24.0, 17.0, silver)
		_r(4.0, 4.0, 24.0, 1.0, Color.WHITE)
		_r(6.0, 6.0, 20.0, 12.0, Color.BLACK)
		_r(7.0, 7.0, 18.0, 10.0, screen)
		_r(12.0, 22.0, 8.0, 3.0, dark)
		_r(7.0, 25.0, 18.0, 4.0, Color.BLACK)
		_r(8.0, 26.0, 16.0, 2.0, silver)

	func _draw() -> void:
		var u := custom_minimum_size.x / 32.0
		match kind:
			"folder":
				_r(2.0, 5.0, 13.0, 5.0, Color.BLACK)
				_r(3.0, 6.0, 11.0, 4.0, Color(1.0, 0.86, 0.35, 1.0))
				_r(2.0, 9.0, 28.0, 20.0, Color.BLACK)
				_r(3.0, 10.0, 26.0, 18.0, Color(1.0, 0.86, 0.35, 1.0))
				_r(3.0, 10.0, 26.0, 1.0, Color(1.0, 1.0, 0.75, 1.0))
				_r(3.0, 27.0, 26.0, 1.0, Color(0.62, 0.5, 0.1, 1.0))
			"game":
				var amber := Color(0.88, 0.70, 0.42, 1.0)
				_r(3.0, 4.0, 26.0, 24.0, Color.BLACK)
				_r(4.0, 5.0, 24.0, 22.0, Color(0.10, 0.0, 0.18, 1.0))
				_r(7.0, 9.0, 18.0, 4.0, amber)
				_r(8.0, 12.0, 5.0, 14.0, amber)
				_r(19.0, 12.0, 5.0, 14.0, amber)
				_r(14.0, 18.0, 4.0, 8.0, Color(0.03, 0.0, 0.06, 1.0))
				_r(15.0, 20.0, 2.0, 2.0, Color(0.9, 0.2, 0.2, 1.0))
			"settings":
				_r(3.0, 5.0, 26.0, 22.0, Color.BLACK)
				_r(4.0, 6.0, 24.0, 20.0, Color(0.753, 0.753, 0.753, 1.0))
				_r(4.0, 6.0, 24.0, 5.0, Color(0.0, 0.0, 0.502, 1.0))
				for i in range(3):
					var x := 9.0 + float(i) * 7.0
					_r(x, 13.0, 2.0, 11.0, Color(0.502, 0.502, 0.502, 1.0))
					_r(x - 3.0, 15.0 + float(i) * 3.0, 8.0, 4.0, Color.BLACK)
					_r(x - 2.0, 16.0 + float(i) * 3.0, 6.0, 2.0, Color.WHITE)
			"computer":
				_monitor(Color(0.0, 0.502, 0.502, 1.0))
			"power":
				_monitor(Color.BLACK)
				draw_arc(Vector2(16.0, 12.0) * u, 4.0 * u, deg_to_rad(-55.0), deg_to_rad(235.0), 16, Color(1.0, 0.35, 0.3, 1.0), maxf(1.0, 1.5 * u))
				draw_line(Vector2(16.0, 6.5) * u, Vector2(16.0, 12.0) * u, Color(1.0, 0.35, 0.3, 1.0), maxf(1.0, 1.5 * u))
			"flag":
				_r(2.0, 3.0, 13.0, 12.0, Color(0.92, 0.10, 0.10, 1.0))
				_r(17.0, 3.0, 13.0, 12.0, Color(0.10, 0.65, 0.10, 1.0))
				_r(2.0, 17.0, 13.0, 12.0, Color(0.10, 0.20, 0.92, 1.0))
				_r(17.0, 17.0, 13.0, 12.0, Color(0.95, 0.85, 0.10, 1.0))
			_:
				_r(4.0, 4.0, 24.0, 24.0, Color(0.502, 0.502, 0.502, 1.0))

func _get_computer_font() -> Font:
	if computer_font != null:
		return computer_font
	# Old-style UI face: prefer classic Windows / CJK bitmap-like system fonts,
	# render without anti-aliasing, and fall back to the project CJK font on
	# platforms (Web, Android) that do not ship those system fonts.
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray([
		"MS Sans Serif", "Microsoft Sans Serif", "Tahoma", "MS UI Gothic",
		"SimSun", "NSimSun", "宋体", "新宋体"
	])
	system_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	system_font.hinting = TextServer.HINTING_NORMAL
	system_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	system_font.allow_system_fallback = true
	var fallback_fonts: Array[Font] = [_get_cjk_ui_font()]
	system_font.fallbacks = fallback_fonts
	computer_font = system_font
	return computer_font


func _w98_style(kind: int, face: Color, margin_left: float, margin_v: float, margin_right: float = -1.0) -> StyleBox:
	var style := W98Bevel.new()
	style.kind = kind
	style.face = face
	style.set_content_margin(SIDE_LEFT, margin_left)
	style.set_content_margin(SIDE_RIGHT, margin_left if margin_right < 0.0 else margin_right)
	style.set_content_margin(SIDE_TOP, margin_v)
	style.set_content_margin(SIDE_BOTTOM, margin_v)
	return style


func _build_computer_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = _get_computer_font()
	theme.default_font_size = 13
	theme.set_color("font_color", "Label", COMPUTER_UI_TEXT)
	theme.set_color("font_color", "Button", COMPUTER_UI_TEXT)
	for bar_type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", bar_type, _w98_style(W98Bevel.SUNKEN, Color(0.875, 0.875, 0.875, 1.0), 2.0, 2.0))
		theme.set_stylebox("scroll_focus", bar_type, _w98_style(W98Bevel.SUNKEN, Color(0.875, 0.875, 0.875, 1.0), 2.0, 2.0))
		theme.set_stylebox("grabber", bar_type, _w98_style(W98Bevel.RAISED, COMPUTER_UI_BAR, 6.0, 6.0))
		theme.set_stylebox("grabber_highlight", bar_type, _w98_style(W98Bevel.RAISED, COMPUTER_UI_BAR, 6.0, 6.0))
		theme.set_stylebox("grabber_pressed", bar_type, _w98_style(W98Bevel.PRESSED, COMPUTER_UI_BAR, 6.0, 6.0))
	return theme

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

func _open_computer_terminal() -> void:
	_clear_mobile_touch_state()
	_hide_interaction_text()
	if computer_panel != null and is_instance_valid(computer_panel):
		computer_panel.visible = true
		_set_computer_screen_power(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_computer_set_start_menu(false)
		_refresh_computer_desktop_state()
		_play_computer_open_animation()
		return

	var layer := get_node_or_null("InteractionUI") as CanvasLayer
	if layer == null:
		push_warning("Computer terminal could not open because InteractionUI is missing.")
		return

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 560.0 or viewport_size.y < 420.0

	computer_ui = {"flow_blocks": [], "windows": [], "nav": {}, "pages": {}, "tick": 0}
	computer_page_name = "home"
	computer_panel = PanelContainer.new()
	computer_panel.name = "ComputerTerminal"
	computer_panel.theme = _build_computer_theme()
	computer_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	computer_panel.visible = true
	computer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	computer_panel.clip_contents = true
	_set_computer_screen_power(true)
	# Black monitor bezel around the Windows desktop.
	computer_panel.add_theme_stylebox_override("panel", _computer_box(Color.BLACK, Color.BLACK, 3, 0, 3.0, 3.0))
	layer.add_child(computer_panel)
	computer_panel.visibility_changed.connect(_sync_world_audio_context)
	_sync_world_audio_context()

	var root := VBoxContainer.new()
	root.name = "DesktopRoot"
	root.add_theme_constant_override("separation", 0)
	computer_panel.add_child(root)

	# Desktop area: solid teal wallpaper, desktop icons and open windows.
	var desktop_area := PanelContainer.new()
	desktop_area.name = "ComputerDesktopArea"
	desktop_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desktop_area.clip_contents = true
	desktop_area.add_theme_stylebox_override("panel", _computer_box(COMPUTER_UI_BASE, COMPUTER_UI_BASE, 0, 0, 0.0, 0.0))
	root.add_child(desktop_area)

	var pages_host := MarginContainer.new()
	pages_host.name = "ComputerDesktopTabs"
	pages_host.add_theme_constant_override("margin_left", 6)
	pages_host.add_theme_constant_override("margin_right", 6)
	pages_host.add_theme_constant_override("margin_top", 6)
	pages_host.add_theme_constant_override("margin_bottom", 6)
	desktop_area.add_child(pages_host)

	var pages: Dictionary = computer_ui["pages"]
	var home_page := _build_computer_home_page(compact)
	var library_page := _build_computer_library_page(compact)
	var settings_page := _build_computer_settings_page(compact)
	var power_page := _build_computer_power_page(compact)
	pages["home"] = home_page
	pages["library"] = library_page
	pages["settings"] = settings_page
	pages["power"] = power_page
	for page_key in COMPUTER_PAGE_ORDER:
		var page := pages[page_key] as Control
		page.visible = false
		pages_host.add_child(page)

	# Taskbar: Start button, window buttons and the notification tray.
	var taskbar := PanelContainer.new()
	taskbar.name = "ComputerTaskbar"
	taskbar.custom_minimum_size = Vector2(0.0, COMPUTER_TASKBAR_HEIGHT)
	taskbar.add_theme_stylebox_override("panel", _w98_style(W98Bevel.TASKBAR, COMPUTER_UI_BAR, 3.0, 3.0))
	root.add_child(taskbar)
	var task_row := HBoxContainer.new()
	task_row.add_theme_constant_override("separation", 4)
	taskbar.add_child(task_row)

	var start_button := Button.new()
	start_button.name = "StartButton"
	start_button.text = NullRoomAuthorText.lookup("room.godot.d2bb025a2e51c410", "开始")
	start_button.toggle_mode = true
	start_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_computer_style_button(start_button, COMPUTER_UI_ACCENT, Vector2(66.0 if compact else 76.0, 30.0), 13, 6.0, 22.0)
	task_row.add_child(start_button)
	var start_flag := W98Icon.new("flag", 16.0)
	start_flag.position = Vector2(7.0, 7.0)
	start_button.add_child(start_flag)
	start_button.toggled.connect(_computer_set_start_menu)
	computer_ui["start_button"] = start_button

	var task_divider := PanelContainer.new()
	task_divider.custom_minimum_size = Vector2(4.0, 0.0)
	task_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_divider.add_theme_stylebox_override("panel", _w98_style(W98Bevel.SUNKEN, COMPUTER_UI_BAR, 1.0, 1.0))
	task_row.add_child(task_divider)

	var nav: Dictionary = computer_ui["nav"]
	var nav_entries := [["home", NullRoomAuthorText.lookup("room.godot.f48d334495f6e4f4", "桌面"), "NavHomeButton"], ["library", NullRoomAuthorText.lookup("room.godot.f4c9c90270656da0", "游戏库"), "NavLibraryButton"], ["settings", NullRoomAuthorText.lookup("room.godot.df3d58c7d84b85f2", "设置"), "NavSettingsButton"]]
	for entry in nav_entries:
		var nav_key: String = entry[0]
		var nav_button := Button.new()
		nav_button.name = entry[2]
		nav_button.text = entry[1]
		nav_button.toggle_mode = true
		_computer_style_button(nav_button, COMPUTER_UI_ACCENT, Vector2(56.0 if compact else 84.0, 30.0), 12 if compact else 13, 6.0 if compact else 10.0)
		task_row.add_child(nav_button)
		nav_button.pressed.connect(_show_computer_page.bind(nav_key))
		nav[nav_key] = nav_button

	var task_spacer := Control.new()
	task_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_row.add_child(task_spacer)

	var tray := PanelContainer.new()
	tray.name = "ComputerTray"
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_theme_stylebox_override("panel", _w98_style(W98Bevel.SUNKEN, COMPUTER_UI_BAR, 8.0, 3.0))
	task_row.add_child(tray)
	var tray_row := HBoxContainer.new()
	tray_row.add_theme_constant_override("separation", 8)
	tray.add_child(tray_row)
	if not compact:
		tray_row.add_child(_computer_label(NullRoomAuthorText.lookup("room.godot.814059ec8546292a", "ESC 关闭电脑") if not mobile_controls_active else NullRoomAuthorText.lookup("room.godot.e51a9f4f1d36a6fc", "关闭电脑以离开座位"), 12, COMPUTER_UI_MUTED))
	var clock_label := _computer_label("00:00", 12, COMPUTER_UI_TEXT)
	tray_row.add_child(clock_label)
	computer_ui["clock_top"] = clock_label

	# Start menu lives above everything except the CRT overlay.
	var menu_layer := Control.new()
	menu_layer.name = "StartMenuLayer"
	menu_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	computer_panel.add_child(menu_layer)
	_build_computer_start_menu(menu_layer)

	# Screen overlay: very faint scanlines and vignette. It never intercepts input.
	var scan_shader := Shader.new()
	scan_shader.code = COMPUTER_SCANLINE_SHADER
	var scan_material := ShaderMaterial.new()
	scan_material.shader = scan_shader
	var overlay := ColorRect.new()
	overlay.name = "ComputerScreenOverlay"
	overlay.color = Color(1.0, 1.0, 1.0, 1.0)
	overlay.material = scan_material
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	computer_panel.add_child(overlay)

	computer_clock_timer = Timer.new()
	computer_clock_timer.name = "ComputerClockTimer"
	computer_clock_timer.wait_time = 1.0
	computer_clock_timer.one_shot = false
	computer_clock_timer.autostart = true
	computer_panel.add_child(computer_clock_timer)
	computer_clock_timer.timeout.connect(_on_computer_clock_tick)

	if not get_viewport().size_changed.is_connected(_apply_computer_layout):
		get_viewport().size_changed.connect(_apply_computer_layout)
	_apply_computer_layout()
	_show_computer_page("home")
	_computer_update_clock()
	_play_computer_open_animation()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_computer_start_menu(layer: Control) -> void:
	var dismiss := Button.new()
	dismiss.name = "StartMenuDismiss"
	dismiss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dismiss.flat = true
	dismiss.focus_mode = Control.FOCUS_NONE
	dismiss.visible = false
	var empty := StyleBoxEmpty.new()
	for state_name in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		dismiss.add_theme_stylebox_override(state_name, empty)
	layer.add_child(dismiss)
	dismiss.pressed.connect(_computer_set_start_menu.bind(false))
	computer_ui["start_dismiss"] = dismiss

	var menu := PanelContainer.new()
	menu.name = "StartMenu"
	menu.visible = false
	menu.add_theme_stylebox_override("panel", _w98_style(W98Bevel.RAISED, COMPUTER_UI_BAR, 3.0, 3.0))
	menu.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	menu.offset_left = 2.0
	menu.offset_right = 200.0
	menu.offset_bottom = -(COMPUTER_TASKBAR_HEIGHT + 1.0)
	menu.offset_top = menu.offset_bottom - 40.0
	menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(menu)
	computer_ui["start_menu"] = menu

	var menu_row := HBoxContainer.new()
	menu_row.add_theme_constant_override("separation", 2)
	menu.add_child(menu_row)

	var banner := PanelContainer.new()
	banner.custom_minimum_size = Vector2(26.0, 0.0)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", _computer_box(Color(0.0, 0.0, 0.502, 1.0), Color(0.0, 0.0, 0.502, 1.0), 0, 0, 2.0, 6.0))
	menu_row.add_child(banner)
	var banner_label := _computer_label("N\nU\nL\nL\n\nR\nO\nO\nM", 13, Color.WHITE)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(banner_label)

	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 0)
	menu_row.add_child(items)
	_computer_menu_item(items, "StartLibraryButton", NullRoomAuthorText.lookup("room.godot.f4c9c90270656da0", "游戏库"), "folder", _show_computer_page.bind("library"))
	_computer_menu_item(items, "StartDarkRuinsButton", "DARK RUINS", "game", _start_legacy_game)
	_computer_menu_item(items, "StartSettingsButton", NullRoomAuthorText.lookup("room.godot.68ea5dd4d7af20e6", "系统设置"), "settings", _show_computer_page.bind("settings"))
	items.add_child(_computer_rule())
	# Same node name the taskbar shutdown shortcut always had.
	_computer_menu_item(items, "ShutdownDockButton", NullRoomAuthorText.lookup("room.godot.8f8d1e61f5727fd4", "关机(U)..."), "power", _show_computer_page.bind("power"))


func _computer_menu_item(parent: Control, button_name: String, caption: String, icon_kind: String, on_press: Callable) -> Button:
	var item := Button.new()
	item.name = button_name
	item.text = caption
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.custom_minimum_size = Vector2(168.0, 38.0)
	var normal := StyleBoxFlat.new()
	normal.bg_color = COMPUTER_UI_BAR
	normal.content_margin_left = 46.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.0, 0.0, 0.502, 1.0)
	item.add_theme_stylebox_override("normal", normal)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", hover)
	item.add_theme_stylebox_override("hover_pressed", hover)
	item.add_theme_stylebox_override("focus", hover)
	item.add_theme_color_override("font_color", COMPUTER_UI_TEXT)
	item.add_theme_color_override("font_hover_color", Color.WHITE)
	item.add_theme_color_override("font_pressed_color", Color.WHITE)
	item.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	item.add_theme_color_override("font_focus_color", Color.WHITE)
	item.add_theme_font_size_override("font_size", 14)
	parent.add_child(item)
	var icon := W98Icon.new(icon_kind, 32.0)
	icon.position = Vector2(8.0, 3.0)
	item.add_child(icon)
	item.pressed.connect(_computer_set_start_menu.bind(false))
	item.pressed.connect(_play_keyboard_tap)
	item.pressed.connect(on_press)
	return item


func _computer_set_start_menu(open: bool) -> void:
	var menu := computer_ui.get("start_menu") as Control
	if menu != null and is_instance_valid(menu):
		menu.visible = open
	var dismiss := computer_ui.get("start_dismiss") as Control
	if dismiss != null and is_instance_valid(dismiss):
		dismiss.visible = open
	var start_button := computer_ui.get("start_button") as Button
	if start_button != null and is_instance_valid(start_button):
		start_button.set_pressed_no_signal(open)


func _computer_box(bg: Color, border: Color, border_width: int = 1, radius: int = 4, margin_h: float = 8.0, margin_v: float = 6.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	return style


func _computer_label(text: String, font_size: int, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


func _computer_rule() -> Control:
	# Etched Windows separator: one shadow line over one highlight line.
	var rule := VBoxContainer.new()
	rule.add_theme_constant_override("separation", 0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow_line := ColorRect.new()
	shadow_line.color = Color(0.502, 0.502, 0.502, 1.0)
	shadow_line.custom_minimum_size = Vector2(0.0, 1.0)
	shadow_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.add_child(shadow_line)
	var light_line := ColorRect.new()
	light_line.color = Color.WHITE
	light_line.custom_minimum_size = Vector2(0.0, 1.0)
	light_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.add_child(light_line)
	return rule


func _computer_group(caption: String) -> Dictionary:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", _w98_style(W98Bevel.GROOVE, COMPUTER_UI_BAR, 10.0, 8.0))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(body)
	body.add_child(_computer_label(caption, 13, COMPUTER_UI_ACCENT))
	return {"frame": frame, "body": body}


func _computer_style_button(button: Button, _accent: Color, min_size: Vector2, font_size: int, margin_h: float = 12.0, icon_pad: float = 0.0) -> void:
	button.custom_minimum_size = min_size
	var left := margin_h + icon_pad
	var face_pressed := Color(0.878, 0.878, 0.878, 1.0) if button.toggle_mode else COMPUTER_UI_BAR
	var normal := _w98_style(W98Bevel.RAISED, COMPUTER_UI_BAR, left, 4.0, margin_h)
	var pressed: StyleBox = _w98_style(W98Bevel.SUNKEN if button.toggle_mode else W98Bevel.PRESSED, face_pressed, left + 1.0, 4.0, margin_h)
	pressed.set_content_margin(SIDE_TOP, 5.0)
	pressed.set_content_margin(SIDE_BOTTOM, 3.0)
	var focus := _w98_style(W98Bevel.FOCUS, Color(0.0, 0.0, 0.0, 0.0), left, 4.0, margin_h)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", COMPUTER_UI_TEXT)
	button.add_theme_color_override("font_hover_color", COMPUTER_UI_TEXT)
	button.add_theme_color_override("font_pressed_color", COMPUTER_UI_TEXT)
	button.add_theme_color_override("font_hover_pressed_color", COMPUTER_UI_TEXT)
	button.add_theme_color_override("font_focus_color", COMPUTER_UI_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(0.502, 0.502, 0.502, 1.0))
	button.add_theme_font_size_override("font_size", font_size)
	button.clip_text = true


func _computer_window(title: String, path_text: String, icon_kind: String, compact: bool, scrollable: bool, status_text: String, closable: bool, white_body: bool = false) -> Dictionary:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", _w98_style(W98Bevel.RAISED, COMPUTER_UI_BAR, 3.0, 3.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	frame.add_child(column)

	# Blue gradient title bar with the window icon and a real close button.
	var title_bar := PanelContainer.new()
	title_bar.add_theme_stylebox_override("panel", _w98_style(W98Bevel.TITLE, COMPUTER_UI_ACCENT, 3.0, 2.0))
	column.add_child(title_bar)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 5)
	title_bar.add_child(title_row)
	var title_icon := W98Icon.new(icon_kind, 16.0)
	title_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(title_icon)
	var title_label := _computer_label(title, 13, Color.WHITE)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title_label)
	if closable:
		var close_button := Button.new()
		close_button.name = "CloseWindowButton"
		close_button.text = "×"
		_computer_style_button(close_button, COMPUTER_UI_DANGER, Vector2(28.0 if compact else 24.0, 22.0), 14, 2.0)
		title_row.add_child(close_button)
		close_button.pressed.connect(_play_keyboard_tap)
		close_button.pressed.connect(_show_computer_page.bind("home"))

	if not path_text.is_empty():
		var address_bar := PanelContainer.new()
		address_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		address_bar.add_theme_stylebox_override("panel", _computer_box(COMPUTER_UI_BAR, COMPUTER_UI_BAR, 0, 0, 4.0, 3.0))
		column.add_child(address_bar)
		var address_row := HBoxContainer.new()
		address_row.add_theme_constant_override("separation", 6)
		address_bar.add_child(address_row)
		address_row.add_child(_computer_label("地址(D)", 12, COMPUTER_UI_TEXT))
		var address_field := PanelContainer.new()
		address_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		address_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
		address_field.add_theme_stylebox_override("panel", _w98_style(W98Bevel.SUNKEN, Color.WHITE, 5.0, 3.0))
		address_row.add_child(address_field)
		address_field.add_child(_computer_label(path_text, 12, COMPUTER_UI_TEXT))

	var body_holder := PanelContainer.new()
	body_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scrollable:
		body_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_holder.add_theme_stylebox_override("panel", _w98_style(W98Bevel.SUNKEN, Color.WHITE, 2.0, 2.0) if white_body else _w98_style(W98Bevel.FLAT, COMPUTER_UI_BAR, 0.0, 0.0))
	column.add_child(body_holder)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := 8 if compact else 12
	margin.add_theme_constant_override("margin_left", pad)
	margin.add_theme_constant_override("margin_right", pad)
	margin.add_theme_constant_override("margin_top", pad)
	margin.add_theme_constant_override("margin_bottom", pad)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8 if compact else 10)
	margin.add_child(body)
	if scrollable:
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body_holder.add_child(scroll)
		scroll.add_child(margin)
	else:
		body_holder.add_child(margin)

	var status_label: Label = null
	if not status_text.is_empty():
		var strip := PanelContainer.new()
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_theme_stylebox_override("panel", _computer_box(COMPUTER_UI_BAR, COMPUTER_UI_BAR, 0, 0, 0.0, 1.0))
		column.add_child(strip)
		var status_field := PanelContainer.new()
		status_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_field.add_theme_stylebox_override("panel", _w98_style(W98Bevel.SUNKEN, COMPUTER_UI_BAR, 5.0, 3.0))
		strip.add_child(status_field)
		status_label = _computer_label(status_text, 12, COMPUTER_UI_TEXT)
		status_field.add_child(status_label)
	return {"frame": frame, "body": body, "status": status_label}


func _computer_register_window(frame: Control, small: bool) -> void:
	var windows: Array = computer_ui["windows"]
	windows.append({"frame": frame, "small": small})


func _computer_app_icon(parent: Control, button_name: String, icon_kind: String, caption: String, compact: bool, on_press: Callable, with_cover := false) -> Button:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(78.0 if compact else 86.0, 70.0 if compact else 78.0)
	card.add_theme_stylebox_override("panel", _computer_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 2.0, 4.0))
	parent.add_child(card)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	if with_cover:
		var sleeve := PanelContainer.new()
		sleeve.name = "DarkRuinsShortcutFrame"
		sleeve.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sleeve.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sleeve.add_theme_stylebox_override("panel", _w98_style(W98Bevel.SUNKEN, COMPUTER_UI_BAR, 3.0, 3.0))
		column.add_child(sleeve)
		var art := _computer_cover_picture("DarkRuinsShortcutCover")
		var width := 128.0 if compact else 168.0
		art.custom_minimum_size = Vector2(width, width * 9.0 / 16.0)
		sleeve.add_child(art)
	else:
		var icon := W98Icon.new(icon_kind, 32.0)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(icon)
	var caption_label := _computer_label(caption, 12, Color.WHITE, true)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(caption_label)

	var selected := Color(0.0, 0.0, 0.502, 0.55)
	var selected_style := _computer_box(selected, Color(1.0, 1.0, 1.0, 0.9), 1, 0, 0.0, 0.0)
	var hit := Button.new()
	hit.name = button_name
	hit.add_theme_stylebox_override("normal", _computer_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 0.0, 0.0))
	hit.add_theme_stylebox_override("hover", _computer_box(Color(1.0, 1.0, 1.0, 0.10), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 0.0, 0.0))
	hit.add_theme_stylebox_override("pressed", selected_style)
	hit.add_theme_stylebox_override("hover_pressed", selected_style)
	hit.add_theme_stylebox_override("focus", selected_style)
	card.add_child(hit)
	hit.pressed.connect(_play_keyboard_tap)
	hit.pressed.connect(on_press)
	return hit


func _computer_status_row(grid: GridContainer, caption: String, key: String, initial: String, color: Color, compact: bool) -> void:
	grid.add_child(_computer_label(caption, 12 if compact else 13, COMPUTER_UI_MUTED))
	var value := _computer_label(initial, 12 if compact else 13, color)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(value)
	computer_ui["value_" + key] = value


func _computer_set_label(key: String, text: String, color: Variant = null) -> void:
	var raw: Variant = computer_ui.get(key)
	if raw == null or not is_instance_valid(raw):
		return
	var label := raw as Label
	if label == null:
		return
	label.text = text
	if color is Color:
		label.add_theme_color_override("font_color", color)


func _build_computer_home_page(compact: bool) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "HomeTab"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 2)
	margin.add_theme_constant_override("margin_right", 2)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 6)
	scroll.add_child(margin)

	var holder: BoxContainer = VBoxContainer.new() if compact else HBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_theme_constant_override("separation", 12)
	margin.add_child(holder)

	# Desktop icons: a column down the left edge (a row on small screens).
	var icons: Container
	if compact:
		var icon_grid := GridContainer.new()
		icon_grid.columns = 2
		icon_grid.add_theme_constant_override("h_separation", 2)
		icon_grid.add_theme_constant_override("v_separation", 2)
		icons = icon_grid
	else:
		var icon_column := VBoxContainer.new()
		icon_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		icon_column.add_theme_constant_override("separation", 6)
		icons = icon_column
	holder.add_child(icons)
	_computer_app_icon(icons, "LibraryIconButton", "folder", NullRoomAuthorText.lookup("room.godot.f4c9c90270656da0", "游戏库"), compact, _show_computer_page.bind("library"))
	_computer_app_icon(icons, "DarkRuinsIconButton", "game", "DARK RUINS", compact, _start_legacy_game, true)
	_computer_app_icon(icons, "SettingsIconButton", "settings", NullRoomAuthorText.lookup("room.godot.68ea5dd4d7af20e6", "系统设置"), compact, _show_computer_page.bind("settings"))
	_computer_app_icon(icons, "PowerIconButton", "power", NullRoomAuthorText.lookup("room.godot.5acf2082d7fd4f9e", "关机"), compact, _show_computer_page.bind("power"))

	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	holder.add_child(flow)
	var blocks: Array = computer_ui["flow_blocks"]

	# "Welcome" dialog: recently used application with quick launch buttons.
	var welcome := _computer_window(NullRoomAuthorText.lookup("room.godot.3013ca0f0a199df2", "欢迎使用"), "", "computer", compact, false, "", false)
	var welcome_frame := welcome["frame"] as PanelContainer
	welcome_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	flow.add_child(welcome_frame)
	blocks.append(welcome_frame)
	var welcome_body := welcome["body"] as VBoxContainer
	welcome_body.add_child(_computer_label(NullRoomAuthorText.lookup("room.godot.a0764d02bf35fbdb", "欢迎回来。"), 16 if compact else 18, COMPUTER_UI_TEXT))
	welcome_body.add_child(_computer_label(NullRoomAuthorText.lookup("room.godot.5d17aa0335d7dac6", "NULL ROOM 工作站  /  本地应用程序"), 12, COMPUTER_UI_MUTED, true))
	welcome_body.add_child(_computer_rule())
	welcome_body.add_child(_computer_label(NullRoomAuthorText.lookup("room.godot.39a9046f9c8c993d", "最近使用"), 12, COMPUTER_UI_ACCENT))
	welcome_body.add_child(_computer_label("DARK RUINS", 15 if compact else 17, COMPUTER_UI_TEXT))
	welcome_body.add_child(_computer_label("从本地磁盘打开。", 12, COMPUTER_UI_MUTED, true))
	var home_launch := Button.new()
	home_launch.name = "HomeLaunchButton"
	home_launch.text = NullRoomAuthorText.lookup("room.godot.ceab8cd9eb110959", "直接启动")
	home_launch.disabled = true
	_computer_style_button(home_launch, COMPUTER_UI_AMBER, Vector2(0.0, 34.0), 13)
	welcome_body.add_child(home_launch)
	home_launch.pressed.connect(_play_keyboard_tap)
	home_launch.pressed.connect(_start_legacy_game)
	computer_ui["home_launch_button"] = home_launch
	var open_library_button := Button.new()
	open_library_button.name = "OpenLibraryButton"
	open_library_button.text = NullRoomAuthorText.lookup("room.godot.017bb424dd6525dc", "打开游戏库")
	_computer_style_button(open_library_button, COMPUTER_UI_ACCENT, Vector2(0.0, 34.0), 13)
	welcome_body.add_child(open_library_button)
	open_library_button.pressed.connect(_play_keyboard_tap)
	open_library_button.pressed.connect(_show_computer_page.bind("library"))

	# In-world workstation properties.
	var monitor := _computer_window(NullRoomAuthorText.lookup("room.godot.672f56b46e921d48", "系统属性"), "", "computer", compact, false, "", false)
	var monitor_frame := monitor["frame"] as PanelContainer
	monitor_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	flow.add_child(monitor_frame)
	blocks.append(monitor_frame)
	var monitor_body := monitor["body"] as VBoxContainer
	var rows := GridContainer.new()
	rows.columns = 2
	rows.add_theme_constant_override("h_separation", 12)
	rows.add_theme_constant_override("v_separation", 7)
	monitor_body.add_child(rows)
	_computer_status_row(rows, NullRoomAuthorText.lookup("room.godot.99faf39f8dee3bc3", "电源"), "power", "已接通", COMPUTER_UI_GOOD, compact)
	_computer_status_row(rows, "操作系统", "os", "Windows 98", COMPUTER_UI_TEXT, compact)
	_computer_status_row(rows, "本地磁盘", "disk", "C:\\", COMPUTER_UI_TEXT, compact)
	_computer_status_row(rows, "显示器", "display", "即插即用", COMPUTER_UI_TEXT, compact)
	_computer_status_row(rows, NullRoomAuthorText.lookup("room.godot.caa324282a085470", "本机时间"), "clock", "00:00", COMPUTER_UI_TEXT, compact)
	_computer_status_row(rows, "网络", "network", "未连接", COMPUTER_UI_MUTED, compact)
	return scroll


func _build_computer_library_page(compact: bool) -> Control:
	# Installed games are browser entries, not shortcuts that launch on open.
	var window := _computer_window(NullRoomAuthorText.lookup("room.godot.f4c9c90270656da0", "游戏库"), "我的电脑  /  本地磁盘 (C:)  /  游戏库", "folder", compact, true, "1 个对象  |  本机", true, true)
	var frame := window["frame"] as PanelContainer
	frame.name = "LibraryTab"
	_computer_register_window(frame, false)
	computer_ui["status_library"] = window["status"]
	var body := window["body"] as VBoxContainer

	var game_row := HBoxContainer.new()
	game_row.add_theme_constant_override("separation", 9)
	body.add_child(game_row)
	var game_icon := W98Icon.new("game", 24.0)
	game_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	game_row.add_child(game_icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	game_row.add_child(info)
	info.add_child(_computer_label("DARK RUINS", 16 if compact else 19, COMPUTER_UI_TEXT))
	info.add_child(_computer_label("横版动作  ·  本地安装", 12, COMPUTER_UI_MUTED))

	var image_frame := PanelContainer.new()
	image_frame.add_theme_stylebox_override("panel", _w98_style(W98Bevel.SUNKEN, Color(0.085, 0.11, 0.1), 2.0, 2.0))
	body.add_child(image_frame)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 16.0 / 9.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_WIDTH_CONTROLS_HEIGHT
	image_frame.add_child(aspect)
	var cover := _computer_cover_picture("DarkRuinsStaticCover")
	aspect.add_child(cover)
	# The address, selection and art never launch the game. The explicit button
	# shares the same guarded game-entry route as the desktop shortcut.
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(footer)
	var start_button := Button.new()
	start_button.name = "LaunchDarkRuinsButton"
	start_button.text = "运行"
	start_button.disabled = true
	_computer_style_button(start_button, COMPUTER_UI_AMBER, Vector2(108.0, 34.0), 13)
	footer.add_child(start_button)
	computer_launch_button = start_button
	start_button.pressed.connect(_play_keyboard_tap)
	start_button.pressed.connect(_start_legacy_game)
	return frame


func _build_computer_settings_page(compact: bool) -> Control:
	var window := _computer_window("控制面板", "我的电脑\\控制面板", "settings", compact, true, "12 个对象", true, true)
	var frame := window["frame"] as PanelContainer
	frame.name = "SettingsTab"
	_computer_register_window(frame, false)
	var applets := preload("res://control_panel.gd").new()
	frame.add_child(applets)
	applets.setup(self, window, compact)
	computer_ui["applets"] = applets
	return frame


func _build_computer_power_page(compact: bool) -> Control:
	# Classic "Shut Down" dialog: question, two real choices.
	var window := _computer_window(NullRoomAuthorText.lookup("room.godot.8ea7aeb29fe41716", "关闭系统"), "", "power", compact, false, "", true)
	var frame := window["frame"] as PanelContainer
	frame.name = "PowerTab"
	_computer_register_window(frame, true)
	var body := window["body"] as VBoxContainer

	var question_row := HBoxContainer.new()
	question_row.add_theme_constant_override("separation", 12)
	body.add_child(question_row)
	var power_icon := W98Icon.new("power", 32.0)
	power_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	question_row.add_child(power_icon)
	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 6)
	question_row.add_child(text_column)
	text_column.add_child(_computer_label(NullRoomAuthorText.lookup("room.godot.f28260f35f948f12", "关闭电脑并起身？"), 15 if compact else 16, COMPUTER_UI_TEXT, true))
	text_column.add_child(_computer_label(NullRoomAuthorText.lookup("room.godot.25c8ef32ff472bdf", "屏幕将会熄灭，你会从电脑前站起来。"), 12, COMPUTER_UI_MUTED, true))
	text_column.add_child(_computer_label(NullRoomAuthorText.lookup("room.godot.814059ec8546292a", "ESC 关闭电脑") if not mobile_controls_active else NullRoomAuthorText.lookup("room.godot.e51a9f4f1d36a6fc", "关闭电脑以离开座位"), 12, COMPUTER_UI_MUTED, true))

	body.add_child(_computer_rule())
	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 8)
	body.add_child(button_row)

	var close_button := Button.new()
	close_button.name = "ShutdownComputerButton"
	close_button.text = NullRoomAuthorText.lookup("room.godot.99ca90128ab1f6ad", "关机并起身")
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_computer_style_button(close_button, COMPUTER_UI_DANGER, Vector2(0.0, 38.0), 14)
	button_row.add_child(close_button)
	close_button.pressed.connect(_play_keyboard_tap)
	close_button.pressed.connect(_close_computer_terminal)

	var cancel_button := Button.new()
	cancel_button.name = "CancelShutdownButton"
	cancel_button.text = NullRoomAuthorText.lookup("room.godot.f75a93326a3c7e73", "返回桌面")
	cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_computer_style_button(cancel_button, COMPUTER_UI_ACCENT, Vector2(0.0, 38.0), 14)
	button_row.add_child(cancel_button)
	cancel_button.pressed.connect(_show_computer_page.bind("home"))
	return frame


func _show_computer_page(page_name: String) -> void:
	var pages: Dictionary = computer_ui.get("pages", {})
	if not pages.has(page_name):
		return
	_computer_set_start_menu(false)
	var previous_page := computer_page_name
	computer_page_name = page_name
	for key in pages.keys():
		var page := pages[key] as Control
		if page != null and is_instance_valid(page):
			page.visible = (key == page_name)
	var nav: Dictionary = computer_ui.get("nav", {})
	for key in nav.keys():
		var nav_button := nav[key] as Button
		if nav_button != null and is_instance_valid(nav_button):
			nav_button.set_pressed_no_signal(key == page_name)
	if previous_page != page_name:
		_on_computer_tab_changed(COMPUTER_PAGE_ORDER.find(page_name))
		var shown := pages[page_name] as Control
		if shown != null and is_instance_valid(shown):
			shown.modulate = Color(1.0, 1.0, 1.0, 0.0)
			var page_tween := shown.create_tween()
			page_tween.tween_property(shown, "modulate:a", 1.0, 0.10)
	_refresh_computer_desktop_state()


func _play_computer_open_animation() -> void:
	if computer_panel == null or not is_instance_valid(computer_panel):
		return
	if computer_open_tween != null and computer_open_tween.is_running():
		computer_open_tween.kill()
	computer_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	computer_open_tween = create_tween()
	computer_open_tween.tween_property(computer_panel, "modulate:a", 1.0, 0.22)


func _apply_computer_layout() -> void:
	if computer_panel == null or not is_instance_valid(computer_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 560.0 or viewport_size.y < 420.0
	var edge := 4.0 if compact else 10.0
	computer_panel.offset_left = edge
	computer_panel.offset_top = edge
	computer_panel.offset_right = -edge
	computer_panel.offset_bottom = -edge
	var usable_width := viewport_size.x - edge * 2.0 - 6.0 * 2.0 - 6.0
	var usable_height := viewport_size.y - edge * 2.0 - COMPUTER_TASKBAR_HEIGHT - 6.0 * 2.0 - 6.0
	var block_width := clampf(usable_width - (0.0 if compact else 100.0), 150.0, 280.0)
	var blocks: Array = computer_ui.get("flow_blocks", [])
	for block in blocks:
		var control := block as Control
		if control != null and is_instance_valid(control):
			control.custom_minimum_size.x = block_width
	# Application windows float in the middle of the desktop on large screens and
	# fill it on phones.
	var windows: Array = computer_ui.get("windows", [])
	for entry in windows:
		var window_frame := (entry as Dictionary).get("frame") as Control
		if window_frame == null or not is_instance_valid(window_frame):
			continue
		var is_small: bool = bool((entry as Dictionary).get("small", false))
		if is_small:
			window_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			window_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			window_frame.custom_minimum_size = Vector2(clampf(usable_width, 240.0, 380.0), 0.0)
		elif compact:
			window_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			window_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
			window_frame.custom_minimum_size = Vector2.ZERO
		else:
			window_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			window_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			window_frame.custom_minimum_size = Vector2(clampf(usable_width * 0.6, 380.0, 520.0), clampf(usable_height, 240.0, 440.0))


func _computer_update_clock() -> void:
	var now := Time.get_datetime_dict_from_system()
	var clock_text := "%02d:%02d" % [int(now.get("hour", 0)), int(now.get("minute", 0))]
	_computer_set_label("clock_top", clock_text)
	_computer_set_label("value_clock", clock_text)
	if computer_ui.has("applets"):
		computer_ui["applets"].update_clock(now)


func _on_computer_clock_tick() -> void:
	if computer_panel == null or not is_instance_valid(computer_panel) or not computer_panel.visible:
		return
	_computer_update_clock()
	computer_ui["tick"] = int(computer_ui.get("tick", 0)) + 1
	if int(computer_ui["tick"]) % 2 == 0:
		_refresh_computer_desktop_state()


func _refresh_computer_desktop_state() -> void:
	if computer_ui.is_empty():
		return
	var is_web := OS.has_feature("web")
	var bridge_ready := (_is_web_game_bridge_enabled() if is_web else ResourceLoader.exists(NATIVE_DARK_RUINS_PATH)) and mirror_event_stage not in [MIRROR_CLOSE_GAME,MIRROR_INSPECT]
	var bridge_detail := NullRoomAuthorText.lookup("room.godot.733a812f788fab6e", "连接状态：游戏窗口桥接已连接。")
	var bridge_short := NullRoomAuthorText.lookup("room.godot.5be0323e8adcaeae", "已连接")
	var bridge_color := COMPUTER_UI_GOOD
	if not bridge_ready:
		if is_web:
			bridge_detail = NullRoomAuthorText.lookup("room.godot.4b959b052e55da44", "连接状态：3D 房间尚未完成加载，请稍后重试。")
			bridge_short = NullRoomAuthorText.lookup("room.godot.e1cfcbb06d7cdf75", "等待加载")
			bridge_color = COMPUTER_UI_WARN
		else:
			bridge_detail = NullRoomAuthorText.lookup("room.godot.253d04c30017e072", "连接状态：内置游戏资源缺失。")
			bridge_short = NullRoomAuthorText.lookup("room.godot.460b3574e4bdb8ca", "不可用")
			bridge_color = COMPUTER_UI_MUTED
	_computer_set_label("bridge_detail", bridge_detail, bridge_color)
	_computer_set_label("bridge_chip", NullRoomAuthorText.lookup("room.godot.21473ae539713b97", "● 桥接") if get_viewport().get_visible_rect().size.x < 560.0 else NullRoomAuthorText.lookup("room.godot.b79fda46227aec3c", "● 游戏桥接"), bridge_color)
	_computer_set_label("value_bridge", bridge_short, bridge_color)
	_computer_set_label("value_game", NullRoomAuthorText.lookup("room.godot.cdc1f2db4b925cfa", "已安装  ·  可启动") if bridge_ready else NullRoomAuthorText.lookup("room.godot.c5d4529d3285cc77", "已安装  ·  入口不可用"), COMPUTER_UI_GOOD if bridge_ready else COMPUTER_UI_WARN)
	_computer_set_label("status_library", "1 个对象  |  本机" if bridge_ready else "1 个对象  |  暂不可运行")

	var launch_text := "运行" if bridge_ready else "暂不可运行"
	if computer_launch_button != null and is_instance_valid(computer_launch_button):
		computer_launch_button.disabled = not bridge_ready
		computer_launch_button.text = launch_text
	var home_launch := computer_ui.get("home_launch_button") as Button
	if home_launch != null and is_instance_valid(home_launch):
		home_launch.disabled = not bridge_ready
		home_launch.text = NullRoomAuthorText.lookup("room.godot.ceab8cd9eb110959", "直接启动") if bridge_ready else NullRoomAuthorText.lookup("room.godot.dc45167770245504", "入口暂不可用")

	_computer_update_clock()


func _on_computer_tab_changed(_tab_index: int) -> void:
	_play_keyboard_tap()


func _is_web_game_bridge_enabled() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("!!(window.parent && window.parent.NULLROOM_GODOT_HOST && window.parent.NULLROOM_GODOT_HOST.enabled && window.parent.NULLROOM_GODOT_HOST.ready)"))

func _start_legacy_game() -> void:
	if not OS.has_feature("web"):
		_start_native_dark_ruins()
		return
	if computer_return_pending or not _is_web_game_bridge_enabled():
		return
	_set_minigame_audio_active(true)
	# Call the host API directly from the same-origin Godot iframe first. This
	# avoids relying exclusively on a postMessage event being delivered while the
	# parent page is also handling focus/input. Keep the versioned message as a
	# compatibility fallback for older host shells.
	var host_opened := bool(JavaScriptBridge.eval(
		"(function(){try{var host=window.parent&&window.parent.NULLROOM_GODOT_HOST;return !!(host&&host.openLegacyGame&&host.openLegacyGame());}catch(e){return false;}})()",
		true
	))
	if host_opened:
		computer_return_pending = true
	else:
		_set_minigame_audio_active(false)
		_notify_web_host("computer")

func _start_native_dark_ruins() -> void:
	if computer_return_pending or not _computer_audio_open() or mirror_event_stage in [MIRROR_CLOSE_GAME,MIRROR_INSPECT]:
		return
	# Set synchronously so rapid taps cannot start two SubViewports.
	var transition = Loading.begin(get_tree().root, "启动 DARK RUINS")
	if transition == null:
		return
	computer_return_pending = true
	_mount_native_dark_ruins(transition)


func _mount_native_dark_ruins(transition: CanvasLayer) -> void:
	await transition.call("present", "读取游戏资源")
	var scene: PackedScene = await transition.call("load_scene", NATIVE_DARK_RUINS_PATH)
	if not is_inside_tree():
		if is_instance_valid(transition):
			transition.queue_free()
		return
	if scene == null:
		_computer_set_label("status_library", "DARK RUINS 启动失败，请重试。")
		await transition.call("fail", "游戏启动失败，请重试。")
		computer_return_pending = false
		return
	await transition.call("present", "构建游戏画面")
	_computer_set_start_menu(false)
	if computer_launch_button != null:
		computer_launch_button.release_focus()
	touch_move = Vector2.ZERO
	_reset_virtual_joystick()
	_set_minigame_audio_active(true)
	native_room_processing = process_mode
	native_room_disable_3d = get_viewport().disable_3d
	process_mode = Node.PROCESS_MODE_DISABLED
	get_viewport().disable_3d = true

	native_dark_ruins_layer = CanvasLayer.new()
	native_dark_ruins_layer.name = "NativeDarkRuinsOverlay"
	native_dark_ruins_layer.layer = 120
	native_dark_ruins_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(native_dark_ruins_layer)
	var display := SubViewportContainer.new()
	display.name="NativeGamePixelSurface"
	display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	display.stretch = true
	native_dark_ruins_layer.add_child(display)
	var game_view:=SubViewport.new()
	game_view.name = "DarkRuinsViewport"
	game_view.size_2d_override_stretch=true
	game_view.scaling_3d_scale=1.0
	game_view.world_3d = World3D.new()
	game_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game_view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	display.add_child(game_view)
	native_dark_ruins_display=display
	native_dark_ruins_view=game_view
	# Both settings panels are outside the embedded game. Re-read the saved
	# value on each launch (including after a UI-only change in Pause).
	native_ui_enabled = NativeInterface.enabled()
	_layout_native_dark_ruins()
	if not get_viewport().size_changed.is_connected(_layout_native_dark_ruins):
		get_viewport().size_changed.connect(_layout_native_dark_ruins)
	native_dark_ruins = scene.instantiate()
	native_dark_ruins.set("embedded", true)
	native_dark_ruins.set("level2_room_ready",mirror_event_stage==MIRROR_DONE)
	native_dark_ruins.connect("dark_ruins_result", _on_native_dark_ruins_result)
	native_dark_ruins.connect("return_to_room", _close_native_dark_ruins, CONNECT_DEFERRED)
	game_view.add_child(native_dark_ruins)
	# Disabling the room and its 3D rendering does not stop its 2D desktop
	# drawing behind the opaque game. Cull only this branch, not InteractionUI.
	# Leave visible/is_visible_in_tree intact for modal, story and audio checks.
	if is_instance_valid(computer_panel):
		native_desktop_render_mask = computer_panel.visibility_layer
		computer_panel.visibility_layer = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await transition.call("finish")


func _layout_native_dark_ruins() -> void:
	if not is_instance_valid(native_dark_ruins_display) or not is_instance_valid(native_dark_ruins_view):
		return
	var logical:=get_viewport().get_visible_rect().size
	var pixels:=Vector2(get_window().size)
	if logical.x<2. or logical.y<2. or pixels.x<2. or pixels.y<2.:
		return
	var world_size := _get_native_game_render_size(logical, pixels)
	# Preserve the original world budget at each quality. In native mode the
	# renderer scales only the diorama, then composites CanvasLayers at the
	# physical window size. Logical layout and input remain exactly the same.
	var resolution := pixels.round() if native_ui_enabled else world_size
	var world_scale := minf(1.0, maxf(world_size.x / resolution.x, world_size.y / resolution.y))
	native_dark_ruins_view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if native_ui_enabled else Viewport.SCALING_3D_MODE_BILINEAR
	native_dark_ruins_view.scaling_3d_scale = world_scale if native_ui_enabled else 1.0
	native_dark_ruins_view.size_2d_override=Vector2i(logical.round())
	native_dark_ruins_display.position=Vector2.ZERO
	native_dark_ruins_display.size=resolution
	native_dark_ruins_display.scale=logical/resolution


func _get_native_game_render_size(logical: Vector2, pixels: Vector2) -> Vector2:
	if graphics_quality==2:
		return pixels.round()
	var pixel_ratio:=minf(pixels.x/logical.x,pixels.y/logical.y)
	var medium_cap:=minf(1728.0/logical.x,972.0/logical.y)
	var ratio:=minf(pixel_ratio,medium_cap)
	if graphics_quality==0:
		ratio*=.78
	return (logical*ratio).round()


func _on_native_dark_ruins_result(result: String, level: int) -> void:
	# The game's own save retains checkpoints and completion; the parent also
	# receives the typed result so the native session can use it later.
	native_dark_ruins_result.emit(result, level)
	if result=="won" and level==1:
		_begin_mirror_crash()


func _close_native_dark_ruins() -> void:
	if not is_instance_valid(native_dark_ruins_layer):
		return
	if mirror_event_stage == MIRROR_CLOSE_GAME and native_dark_ruins.story_handoff != 2:
		return
	native_dark_ruins.call("set_game_active",false)
	native_dark_ruins_layer.hide()
	remove_child(native_dark_ruins_layer)
	native_dark_ruins_layer.queue_free()
	native_dark_ruins_layer = null
	native_dark_ruins_display=null
	native_dark_ruins_view=null
	native_dark_ruins = null
	get_viewport().disable_3d = native_room_disable_3d
	process_mode = native_room_processing
	computer_return_pending = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if mirror_event_stage==MIRROR_CLOSE_GAME:
		if is_instance_valid(mirror_objective):
			mirror_objective.queue_free()
		_clear_room_caption()
		_save_mirror_stage(MIRROR_INSPECT)
		_apply_fallen_mirror()
		_close_computer_terminal()
	# The crash exit already closed the PC. Restoring just the render mask
	# cannot reopen it or flash a desktop behind the mirror event.
	if native_desktop_render_mask >= 0:
		if is_instance_valid(computer_panel):
			computer_panel.visibility_layer = native_desktop_render_mask
		native_desktop_render_mask = -1
	_set_minigame_audio_active(false)
	_refresh_computer_desktop_state()


func _load_mirror_event() -> void:
	var cfg:=ConfigFile.new()
	if cfg.load("user://nullroom_settings.cfg")==OK:
		mirror_event_stage=clampi(int(cfg.get_value("mirror_story_v2","stage",0)),0,3)
	# If the app closed during the thought, the crash already happened.
	if mirror_event_stage==MIRROR_CLOSE_GAME:
		_save_mirror_stage(MIRROR_INSPECT)
	if mirror_event_stage>=MIRROR_INSPECT:
		_apply_fallen_mirror()


func _save_mirror_stage(stage:int) -> void:
	mirror_event_stage=stage
	var cfg:=ConfigFile.new()
	cfg.load("user://nullroom_settings.cfg")
	cfg.set_value("mirror_story_v2","stage",stage)
	if cfg.save("user://nullroom_settings.cfg")!=OK:
		push_warning("Could not save mirror event progress.")


func _begin_mirror_crash() -> void:
	if mirror_event_stage!=MIRROR_UPRIGHT or not is_instance_valid(native_dark_ruins):
		return
	_save_mirror_stage(MIRROR_CLOSE_GAME)
	native_dark_ruins.call("set_story_handoff",1)
	mirror_crash_audio=AudioStreamPlayer.new()
	mirror_crash_audio.name="MirrorShatterStory"
	mirror_crash_audio.stream=preload("res://Audio/BedroomFoley/mirror_shatter_story.wav")
	mirror_crash_audio.volume_db=-1.2
	# This single room event is intentionally audible over the frozen game.
	native_dark_ruins_layer.add_child(mirror_crash_audio)
	mirror_crash_audio.play()
	await get_tree().create_timer(.48).timeout
	if not is_inside_tree() or not is_instance_valid(native_dark_ruins) or mirror_event_stage!=MIRROR_CLOSE_GAME:
		return
	_start_mirror_thought()


func _start_mirror_thought() -> void:
	_start_mirror_line("crash", "你", "等等，什么声音？")


func _start_mirror_line(key: String, speaker: String, words: String) -> void:
	if not _mirror_line.is_empty() or _is_room_dialogue_open() or not is_instance_valid(dialogue_ui):
		return
	_mirror_line = key
	if key == "crash":
		# The embedded game disables the room and mutes its bedroom bus.
		# Keep only the story overlay and its voice live until the reader advances.
		var voice := dialogue_ui.audio_controller.get_node("BlipPlayer") as AudioStreamPlayer
		_mirror_previous_layer = dialogue_ui.layer
		_mirror_previous_mode = dialogue_ui.process_mode
		_mirror_previous_bus = voice.bus
		dialogue_ui.layer = 140
		dialogue_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		voice.bus = &"Master"
	var tint := _dialogue_accent_for("镜子")
	_set_room_event_context("镜子", tint)
	var data := {
		"id": DialogueUI.MIRROR_ID,
		"characters": {"room": {"display_name": speaker, "accent_color": "#" + tint.to_html(false)}},
		"nodes": {key: {"speaker": "room", "text": words}}
	}
	if not dialogue_ui.start_dialogue(data, key):
		_restore_mirror_line()
		push_error("Mirror story dialogue could not start: " + key)


func _restore_mirror_line() -> void:
	if _mirror_line == "crash":
		dialogue_ui.layer = _mirror_previous_layer
		dialogue_ui.process_mode = _mirror_previous_mode
		var voice := dialogue_ui.audio_controller.get_node("BlipPlayer") as AudioStreamPlayer
		voice.bus = _mirror_previous_bus
	_mirror_line = ""


func _release_mirror_close_prompt() -> void:
	if not is_instance_valid(native_dark_ruins):
		return
	native_dark_ruins.call("set_story_handoff",2)
	_show_mirror_objective("关掉游戏查看情况")


func _apply_fallen_mirror() -> void:
	if mirror_has_fallen:
		return
	var frame:=get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	var area:=get_node_or_null("BedroomFurniture/MirrorInteraction") as Area3D
	if frame==null or area==null:
		return
	mirror_has_fallen=true
	if is_instance_valid(mirror_reflection_viewport):
		_pause_mirror_reflection()
	var fit:=frame.get_node_or_null("OptimizedMirrorFit") as Node3D
	# The imported-bounds helper returns its root in parent space, so use
	# the fit child to measure the envelope in the mirror's own coordinates.
	var bounds:=_get_imported_scene_bounds(fit) if fit!=null else frame.transform.affine_inverse()*_get_imported_scene_bounds(frame)
	MirrorFall.put_down(self,frame,mirror_reflection_surface,area,bounds,BEDROOM_FLOOR_TOP_Y)
	_clear_physics_interaction_target()


func _inspect_story_mirror() -> void:
	match mirror_event_stage:
		MIRROR_INSPECT:
			_start_mirror_line("inspect", "镜子", "镜框朝屋里倒着，碎玻璃散得比它更远。")
		MIRROR_DONE:
			_show_interaction_text("镜子","你下定决心把这些烂摊子推给明天的自己。")
		MIRROR_UPRIGHT:
			_play_room_sound("mirror")
			_show_interaction_text("镜子","真好看") # intact mirror


func _finish_mirror_inspection() -> void:
	if mirror_event_stage!=MIRROR_INSPECT:
		return
	_save_mirror_stage(MIRROR_DONE)
	_show_mirror_objective("继续游戏")


func _show_mirror_objective(words:String) -> void:
	if is_instance_valid(mirror_objective):
		mirror_objective.queue_free()
	var badge_layer:=CanvasLayer.new()
	badge_layer.layer=150
	badge_layer.process_mode=Node.PROCESS_MODE_ALWAYS
	add_child(badge_layer)
	mirror_objective=badge_layer
	mirror_objective_text=words
	var center:=CenterContainer.new()
	center.anchor_right=1.0
	center.offset_top=26.
	center.offset_bottom=77.
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	badge_layer.add_child(center)
	var notice:=dialogue_ui.make_ambient_notice(words)
	center.add_child(notice)
	center.modulate.a=0.
	var fade:=badge_layer.create_tween()
	fade.tween_property(center,"modulate:a",1.,.16)
	fade.tween_interval(2.63)
	fade.tween_property(center,"modulate:a",0.,.21)
	fade.tween_callback(badge_layer.queue_free)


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
	_computer_set_start_menu(false)
	_set_computer_screen_power(false)
	if computer_panel != null:
		if computer_page_name == "power":
			_show_computer_page("home")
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
	joystick_base.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	layer.add_child(joystick_base)
	movement_ink = RoomInk.new()
	movement_ink.mount(joystick_base, RoomInk.Part.RING)

	joystick_knob = Panel.new()
	joystick_knob.name = "VirtualJoystickKnob"
	joystick_knob.position = Vector2(57.0, 57.0)
	joystick_knob.size = Vector2(76.0, 76.0)
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_knob.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	joystick_base.add_child(joystick_knob)
	thumb_ink = RoomInk.new()
	thumb_ink.mount(joystick_knob, RoomInk.Part.THUMB)

	interaction_button = Button.new()
	interaction_button.name = "InteractionButton"
	_apply_ui_theme(interaction_button)
	interaction_button.text = NullRoomAuthorText.lookup("room.godot.99f1b08f6464952c", "交互")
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
	# Button remains the keyboard/mouse/accessibility owner; only its own
	# default theme paint is hidden. Its child has no collision or focus.
	interaction_button.self_modulate.a = 0.0
	interaction_button.clip_text = true
	interaction_button.flat = true
	layer.add_child(interaction_button)
	action_ink = RoomInk.new()
	action_ink.mount(interaction_button, RoomInk.Part.ACTION)
	interaction_button.pressed.connect(_interact)

	var hint := Label.new()
	hint.name = "MobileLookHint"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.visible = false
	mobile_look_hint = hint
	_apply_ui_theme(hint)
	hint.text = NullRoomAuthorText.lookup("room.godot.c2bdbcae96abac5e", "右半屏滑动：转动视角")
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -186.0
	hint.offset_top = -68.0
	hint.offset_right = -30.0
	hint.offset_bottom = -34.0
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color("c5cfda"))
	hint.add_theme_color_override("font_outline_color", Color("070b13b0"))
	hint.add_theme_constant_override("outline_size", 3)
	layer.add_child(hint)
	var stroke := RoomInk.new()
	stroke.mount(hint, RoomInk.Part.SWIPE)
	stroke.offset_left = -56.0
	stroke.offset_right = -hint.size.x - 4.0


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
	movement_ink.steer(touch_move)
	thumb_ink.hold(true)

func _reset_virtual_joystick() -> void:
	if joystick_base == null or joystick_knob == null:
		return
	joystick_knob.position = joystick_base.size * 0.5 - joystick_knob.size * 0.5
	movement_ink.steer(Vector2.ZERO)
	thumb_ink.hold(false)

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

