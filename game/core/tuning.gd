class_name Tuning
extends Resource
## Central gameplay tuning resource (`res://core/tuning.tres`).
## Every gameplay number lives here per contract `tuning` (#5); other lanes read `Tune.data.<field>`.

@export_group("Player")
@export_range(1.0, 1000.0, 1.0) var player_max_health: float = 100.0
@export_range(0.5, 50.0, 0.1) var player_run_speed: float = 10.5
@export_range(0.1, 20.0, 0.05) var player_jump_height_m: float = 1.6
@export_range(0.0, 1.0, 0.05) var player_air_control: float = 0.7
@export_range(0.5, 4.0, 0.05) var player_eye_height_m: float = 1.7
@export_range(1.0, 100.0, 0.5) var player_gravity_mps2: float = 28.0
## Seconds from standing still to full speed on the ground, and back.
@export_range(0.01, 1.0, 0.01) var player_accel_s: float = 0.08
## Degrees turned per pixel of mouse movement.
@export_range(0.01, 1.0, 0.01) var player_mouse_sensitivity_deg: float = 0.12
## Degrees per second at full right-stick deflection.
@export_range(30.0, 720.0, 5.0) var player_stick_look_speed_deg: float = 180.0
@export_range(45.0, 90.0, 1.0) var player_pitch_limit_deg: float = 89.0
## Vertical field of view; 68 is about 100 across on a 16:9 screen.
@export_range(40.0, 100.0, 1.0) var player_fov_deg: float = 68.0

@export_group("Pistol")
@export_range(0.0, 1000.0, 0.5) var pistol_damage: float = 30.0
@export_range(0.1, 60.0, 0.1) var pistol_fire_rate: float = 3.0
@export_range(1, 500, 1) var pistol_mag_size: int = 12
## `-1` means infinite reserve ammo.
@export_range(-1, 5000, 1) var pistol_reserve_max: int = -1
@export_range(0.05, 10.0, 0.05) var pistol_reload_s: float = 1.0
@export_range(0.0, 45.0, 0.1) var pistol_spread_deg: float = 0.0

@export_group("Assault Rifle")
@export_range(0.0, 1000.0, 0.5) var rifle_damage: float = 12.0
@export_range(0.1, 60.0, 0.1) var rifle_fire_rate: float = 10.0
@export_range(1, 500, 1) var rifle_mag_size: int = 40
@export_range(-1, 5000, 1) var rifle_reserve_max: int = 200
@export_range(0.05, 10.0, 0.05) var rifle_reload_s: float = 1.6
@export_range(0.0, 45.0, 0.1) var rifle_spread_deg: float = 1.5

@export_group("Volley Gun")
@export_range(0.0, 1000.0, 0.5) var volley_damage: float = 14.0
@export_range(0.1, 60.0, 0.1) var volley_fire_rate: float = 1.2
@export_range(1, 500, 1) var volley_mag_size: int = 6
@export_range(-1, 5000, 1) var volley_reserve_max: int = 36
@export_range(0.05, 10.0, 0.05) var volley_reload_s: float = 2.0
@export_range(0.0, 45.0, 0.1) var volley_spread_deg: float = 6.0
@export_range(1, 64, 1) var volley_pellets: int = 8

@export_group("Combat")
@export_range(0.0, 5.0, 0.05) var mode_switch_s: float = 0.35
@export_range(1.0, 10.0, 0.1) var weakpoint_multiplier: float = 2.5
## How far a hitscan shot reaches.
@export_range(1.0, 1000.0, 1.0) var weapon_range_m: float = 200.0

@export_group("Crosshair")
## Comic ink outline thickness in 720p design pixels.
@export_range(0.5, 6.0, 0.25) var crosshair_ink_width_px: float = 1.75
## Time in seconds for weapon-fire bloom kick to settle back to rest.
@export_range(0.02, 1.0, 0.01) var crosshair_bloom_decay_s: float = 0.14
## Maximum stacked bloom offset in 720p design pixels.
@export_range(2.0, 80.0, 0.5) var crosshair_bloom_max_px: float = 20.0
## Subtle scale pop applied when switching weapon modes.
@export_range(1.0, 2.0, 0.02) var crosshair_mode_pop_scale: float = 1.18
## Seconds for the mode-switch scale pop to settle.
@export_range(0.02, 0.5, 0.01) var crosshair_mode_pop_s: float = 0.10

@export_range(1.0, 10.0, 0.1) var crosshair_pistol_dot_radius_px: float = 2.6
@export_range(2.0, 30.0, 0.5) var crosshair_pistol_gap_px: float = 6.5
@export_range(2.0, 24.0, 0.5) var crosshair_pistol_tick_length_px: float = 5.0
@export_range(1.0, 8.0, 0.1) var crosshair_pistol_tick_thickness_px: float = 1.8
@export_range(0.0, 30.0, 0.5) var crosshair_pistol_bloom_kick_px: float = 4.5

@export_range(2.0, 30.0, 0.5) var crosshair_rifle_gap_px: float = 5.5
@export_range(2.0, 30.0, 0.5) var crosshair_rifle_tick_length_px: float = 9.0
@export_range(1.0, 8.0, 0.1) var crosshair_rifle_tick_thickness_px: float = 2.6
@export_range(0.0, 30.0, 0.5) var crosshair_rifle_bloom_kick_px: float = 6.0

@export_range(1.0, 8.0, 0.1) var crosshair_volley_dot_radius_px: float = 1.8
@export_range(8.0, 60.0, 0.5) var crosshair_volley_gap_px: float = 20.0
@export_range(8.0, 60.0, 0.5) var crosshair_volley_bracket_height_px: float = 24.0
@export_range(2.0, 24.0, 0.5) var crosshair_volley_bracket_hook_px: float = 7.0
@export_range(1.0, 8.0, 0.1) var crosshair_volley_bracket_thickness_px: float = 2.8
@export_range(0.0, 40.0, 0.5) var crosshair_volley_bloom_kick_px: float = 13.0

@export_range(2.0, 30.0, 0.5) var crosshair_hit_gap_px: float = 7.5
@export_range(4.0, 32.0, 0.5) var crosshair_hit_length_px: float = 10.0
@export_range(1.0, 10.0, 0.1) var crosshair_hit_thickness_px: float = 2.6
@export_range(1.0, 2.0, 0.05) var crosshair_hit_punch_scale: float = 1.25
@export_range(0.04, 1.0, 0.01) var crosshair_hit_duration_s: float = 0.14
@export_range(1.0, 2.5, 0.05) var crosshair_weakpoint_scale: float = 1.35
@export_range(0.04, 1.0, 0.01) var crosshair_weakpoint_duration_s: float = 0.20
@export_range(1.0, 3.0, 0.05) var crosshair_kill_scale: float = 1.65
@export_range(1.0, 2.5, 0.05) var crosshair_kill_punch_scale: float = 1.42
@export_range(0.04, 1.0, 0.01) var crosshair_kill_duration_s: float = 0.26
