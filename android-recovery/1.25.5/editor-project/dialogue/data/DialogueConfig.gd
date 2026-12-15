class_name DialogueConfig
extends Resource


@export_group("Typewriter")
@export var chars_per_second: float = 38.0
@export var comma_pause_sec: float = 0.09
@export var sentence_pause_sec: float = 0.22
@export var ellipsis_pause_sec: float = 0.28
@export var whitespace_delay_sec: float = 0.0

@export_group("Audio Blips")
@export var blip_char_interval: int = 2
@export var min_blip_cooldown_sec: float = 0.055
@export var default_pitch_jitter: float = 0.06
@export_range(0.0, 1.0, 0.01) var default_blip_volume: float = 0.75
@export var default_blip_muted: bool = false
@export var default_blip_path: String = "res://assets/audio/dialogue/blip_default.wav"

@export_group("Animations")
@export var open_duration_sec: float = 0.2
@export var close_duration_sec: float = 0.16
@export var speaker_switch_duration_sec: float = 0.14
@export var choice_stagger_sec: float = 0.045
@export var choice_fade_duration_sec: float = 0.14
@export var instant_animations: bool = false

@export_group("Typography & Compact Layout")
@export var desktop_body_font_size: int = 16
@export var mobile_body_font_size: int = 15
@export var speaker_font_size: int = 15
@export var choice_font_size: int = 14
@export var line_separation: int = 5
@export var max_speaker_badge_ratio: float = 0.5
@export var max_choices_panel_height: float = 200.0
