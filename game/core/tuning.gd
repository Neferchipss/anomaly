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

@export_group("Controller look")
## Stick deflection ignored around the centre.
@export_range(0.0, 0.9, 0.01) var look_stick_deadzone_inner: float = 0.15
## Rim of the stick that already counts as full deflection.
@export_range(0.0, 0.5, 0.01) var look_stick_deadzone_outer: float = 0.05
@export_enum("Linear", "Exponential") var look_stick_curve: int = 1
## Power applied to the deflection by the exponential curve.
@export_range(1.0, 4.0, 0.1) var look_stick_exponent: float = 2.0
## Stick or trigger travel that makes the gamepad the active device.
@export_range(0.05, 1.0, 0.05) var look_device_axis_threshold: float = 0.3

@export_group("Aim assist")
## 0 turns it off, 1 is full slowdown and pull. Controllers only.
@export_range(0.0, 1.0, 0.05) var aim_assist_strength: float = 0.5
## Look speed multiplier over an enemy at full strength.
@export_range(0.1, 1.0, 0.05) var aim_assist_slowdown: float = 0.5
@export_range(0.0, 30.0, 0.5) var aim_assist_cone_deg: float = 6.0
## Pull toward a weakpoint, degrees per second at full strength.
@export_range(0.0, 180.0, 1.0) var aim_assist_pull_deg_s: float = 30.0
@export_range(1.0, 200.0, 1.0) var aim_assist_range_m: float = 40.0

@export_group("Vibration")
## Scales both presets; 0 turns vibration off.
@export_range(0.0, 1.0, 0.05) var vibration_strength: float = 1.0
## Presets: `low` is the heavy motor, `high` the light one.
@export_range(0.0, 1.0, 0.05) var vibration_short_high: float = 0.4
@export_range(0.0, 1.0, 0.05) var vibration_short_low: float = 0.0
@export_range(0.01, 1.0, 0.01) var vibration_short_s: float = 0.07
@export_range(0.0, 1.0, 0.05) var vibration_strong_high: float = 0.6
@export_range(0.0, 1.0, 0.05) var vibration_strong_low: float = 1.0
@export_range(0.01, 2.0, 0.01) var vibration_strong_s: float = 0.25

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
## Real seconds the game almost freezes on a weakpoint hit (0 turns it off).
@export_range(0.0, 0.5, 0.005) var weakpoint_hitstop_s: float = 0.04
## Game speed during that freeze.
@export_range(0.01, 1.0, 0.01) var weakpoint_hitstop_time_scale: float = 0.05
## Health of a Damageable that sets none of its own.
@export_range(1.0, 100000.0, 1.0) var damageable_default_health: float = 100.0
## How far a hitscan shot reaches.
@export_range(1.0, 1000.0, 1.0) var weapon_range_m: float = 200.0

@export_group("Enemies")
## Fallback max health when an enemy scene leaves `max_health` at 0.
@export_range(1.0, 10000.0, 1.0) var enemy_default_health: float = 60.0
## D-001 shared attack token cap: max simultaneous melee attackers.
@export_range(1, 16, 1) var enemy_attack_tokens_melee: int = 2
## D-001 shared attack token cap: max simultaneous ranged attackers.
@export_range(1, 16, 1) var enemy_attack_tokens_ranged: int = 1
## D-001 rule: block enemies from starting attacks while off-screen.
@export var enemy_attack_require_onscreen: bool = true
## Safety timeout (seconds) before a stale held attack token is reclaimed.
@export_range(0.5, 30.0, 0.1) var enemy_token_max_hold_s: float = 4.0
## Default stagger duration (seconds) when parried or stunned.
@export_range(0.1, 10.0, 0.05) var enemy_stagger_default_s: float = 1.5
## Default extra weakpoint multiplier while staggered (`2.5 * 2.0 = 5.0x` total).
@export_range(1.0, 5.0, 0.1) var enemy_stagger_weakpoint_mult: float = 2.0
## Duration (seconds) of the amber `#ffb21f` weakpoint hit flash.
@export_range(0.02, 1.0, 0.01) var enemy_weakpoint_flash_s: float = 0.14
## Duration (seconds) of the body hit flash.
@export_range(0.02, 1.0, 0.01) var enemy_body_flash_s: float = 0.08
## Default lead duration (seconds) for the cyan `#36f0ff` parry tell.
@export_range(0.1, 3.0, 0.05) var enemy_parry_tell_lead_s: float = 0.45
## Pulse rate (Hz) of the cyan parry tell glow and glint.
@export_range(1.0, 30.0, 0.5) var enemy_parry_tell_pulse_hz: float = 14.0
## Gravity applied to enemies launched by knockback.
@export_range(1.0, 100.0, 0.5) var enemy_knockback_gravity_mps2: float = 28.0
## Horizontal ground deceleration (m/s^2) bleeding off knockback velocity.
@export_range(1.0, 100.0, 0.5) var enemy_knockback_friction_mps2: float = 24.0
## Minimum upward direction component when an explosion knocks back a grounded enemy.
@export_range(0.0, 1.0, 0.05) var enemy_explosion_upward_bias: float = 0.35
## Minimum impulse multiplier at the outer edge of an explosion's radius.
@export_range(0.0, 1.0, 0.05) var enemy_knockback_min_falloff: float = 0.25
## Seconds between death and `queue_free()` so hit/kill feedback settles cleanly.
@export_range(0.0, 5.0, 0.05) var enemy_death_cleanup_delay_s: float = 0.25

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

@export_group("Parry and melee")
## The first part of a swing that parries.
@export var parry_window_s: float = 0.15
@export var parry_window_rage_s: float = 0.3
## A hit that arrives this long before the press is held and still parried.
@export var parry_late_grace_s: float = 0.05
## Parryable only from inside this front arc (full width).
@export var parry_arc_deg: float = 150.0
@export var parry_stagger_s: float = 1.5
## Further weakpoint multiplier on a parry-staggered attacker.
@export var parry_weakpoint_bonus: float = 1.5
## Real seconds of freeze on a parry (0 turns it off).
@export var parry_hitstop_s: float = 0.08
@export var parry_hitstop_time_scale: float = 0.05
@export var parry_reflect_speed_mult: float = 2.0
## Before the weakpoint multiplier; x2.5 kills a 150 HP Kite.
@export var parry_reflect_damage: float = 60.0
@export var parry_projectile_life_s: float = 6.0
@export var melee_damage: float = 20.0
## Press to blade contact.
@export var melee_connect_s: float = 0.12
## After a swing that parried nothing, before the next press.
@export var melee_recovery_s: float = 0.5
@export var melee_range_m: float = 2.4
## Full width of the melee cone.
@export var melee_cone_deg: float = 80.0
@export var melee_stagger_s: float = 0.4
## Enemies with at most this much max health are fodder: a swing staggers them.
@export var melee_stagger_max_health: float = 100.0
@export var dev_parry_dummy_interval_s: float = 1.6
@export var dev_parry_dummy_lead_s: float = 0.6
@export var dev_parry_dummy_damage: float = 15.0
@export var dev_parry_projectile_mps: float = 9.0
