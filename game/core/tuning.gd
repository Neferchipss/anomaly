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

## Seconds from dying to restarting at the checkpoint; the screen fades out over it.
@export_range(0.1, 10.0, 0.1) var player_death_delay_s: float = 1.2
@export_range(0.0, 5.0, 0.05) var player_respawn_fade_s: float = 0.4

@export_group("Pickups")
@export_range(0.0, 1000.0, 1.0) var health_small_heal: float = 15.0
@export_range(0.0, 1000.0, 1.0) var health_large_heal: float = 50.0

@export_group("Dev")
@export_range(0.0, 1000.0, 1.0) var dev_hazard_dps: float = 10.0
@export_range(0.05, 5.0, 0.05) var dev_hazard_tick_s: float = 0.5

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
@export_range(-1, 5000, 1) var rifle_reserve_max: int = 160
@export_range(0.05, 10.0, 0.05) var rifle_reload_s: float = 1.6
@export_range(0.0, 45.0, 0.1) var rifle_spread_deg: float = 1.5
## Full damage up to this distance, then falling linearly to `rifle_falloff_min` at the end distance.
@export_range(0.0, 1000.0, 0.5) var rifle_falloff_start_m: float = 15.0
@export_range(0.0, 1000.0, 0.5) var rifle_falloff_end_m: float = 30.0
@export_range(0.0, 1.0, 0.05) var rifle_falloff_min: float = 0.5

@export_group("Volley Gun")
@export_range(0.0, 1000.0, 0.5) var volley_damage: float = 14.0
@export_range(0.1, 60.0, 0.1) var volley_fire_rate: float = 1.2
@export_range(1, 500, 1) var volley_mag_size: int = 6
@export_range(-1, 5000, 1) var volley_reserve_max: int = 24
@export_range(0.05, 10.0, 0.05) var volley_reload_s: float = 2.0
@export_range(0.0, 45.0, 0.1) var volley_spread_deg: float = 6.0
@export_range(0.0, 1000.0, 0.5) var volley_falloff_start_m: float = 8.0
@export_range(0.0, 1000.0, 0.5) var volley_falloff_end_m: float = 15.0
@export_range(0.0, 1.0, 0.05) var volley_falloff_min: float = 0.25
@export_range(1, 64, 1) var volley_pellets: int = 8

@export_group("Combat")
@export_range(0.0, 5.0, 0.05) var mode_switch_s: float = 0.35
## A put-away mode's magazine refills from its reserve after this long.
@export_range(0.0, 30.0, 0.1) var stowed_reload_s: float = 2.0
@export_range(1.0, 10.0, 0.1) var weakpoint_multiplier: float = 2.5
## How far a hitscan shot reaches.
@export_range(1.0, 1000.0, 1.0) var weapon_range_m: float = 200.0

@export_group("Arena")
## Fraction of the current wave left alive that triggers the next wave (~20%).
@export_range(0.0, 1.0, 0.05) var arena_wave_advance_ratio: float = 0.2
## Seconds for an arena lock-in door slab to slide closed on entry.
@export_range(0.05, 5.0, 0.05) var arena_door_close_s: float = 0.3
## Seconds for an arena lock-in door slab to slide open when the arena clears.
@export_range(0.05, 5.0, 0.05) var arena_door_open_s: float = 0.5
## Move speed (m/s) for placeholder stand-in capsule enemies in arena demos.
@export_range(0.5, 20.0, 0.1) var arena_standin_enemy_speed: float = 4.5
## Starting health for placeholder stand-in capsule enemies in arena demos.
@export_range(1.0, 500.0, 1.0) var arena_standin_enemy_health: float = 60.0
