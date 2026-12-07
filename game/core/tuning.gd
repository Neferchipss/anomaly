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

@export_group("Rage Overlay")
## Fallback Rage value considered 100% full when `rage_max` is not present on Tuning.
@export_range(1.0, 1000.0, 1.0) var rage_overlay_full_value: float = 100.0
## Normalized Rage ratio (0..1) where the subtle ready edge pulse begins.
@export_range(0.0, 1.0, 0.01) var rage_overlay_ready_threshold: float = 0.75
## Peak intensity (0..1) of the subtle edge pulse when Rage reaches 100% ready (before activation).
@export_range(0.0, 1.0, 0.01) var rage_overlay_ready_intensity: float = 0.38
## Heartbeat pulse frequency (Hz) while Rage is approaching or at 100% ready.
@export_range(0.1, 10.0, 0.1) var rage_overlay_ready_pulse_hz: float = 1.9
## Heartbeat pulse depth (0..1) applied to the ready rim.
@export_range(0.0, 1.0, 0.01) var rage_overlay_ready_pulse_amp: float = 0.30
## Sustained intensity (0..1.5) of the comic ink vignette and red border while Rage is active.
@export_range(0.0, 1.5, 0.01) var rage_overlay_active_intensity: float = 1.0
## Active Rage edge pulse frequency (Hz).
@export_range(0.1, 15.0, 0.1) var rage_overlay_active_pulse_hz: float = 3.6
## Active Rage pulse depth (0..1).
@export_range(0.0, 1.0, 0.01) var rage_overlay_active_pulse_amp: float = 0.14
## Extra explosive surge boost (0..1) triggered on `rage_activated`.
@export_range(0.0, 1.0, 0.01) var rage_overlay_burst_intensity: float = 0.85
## Seconds for the active overlay to snap in on `rage_activated`.
@export_range(0.01, 2.0, 0.01) var rage_overlay_activate_fade_s: float = 0.06
## Seconds for the initial activation burst overshoot to settle into the sustained loop.
@export_range(0.02, 2.0, 0.01) var rage_overlay_burst_decay_s: float = 0.24
## Seconds for the overlay to drop cleanly on `rage_ended`.
@export_range(0.01, 2.0, 0.01) var rage_overlay_deactivate_fade_s: float = 0.22
## Seconds for the pre-ready edge pulse to smooth toward new `rage_changed` values.
@export_range(0.01, 2.0, 0.01) var rage_overlay_ready_smooth_s: float = 0.14
## Normalized inner radius (0..1 of half-screen) kept completely unobstructed around center aim.
@export_range(0.35, 0.90, 0.01) var rage_overlay_safe_radius: float = 0.62
## Radial speed-line intensity (0..1.5) while Rage is active.
@export_range(0.0, 1.5, 0.01) var rage_overlay_speedline_intensity: float = 0.95
## Comic stepped animation cadence (Hz) for radial speed lines.
@export_range(1.0, 60.0, 1.0) var rage_overlay_speedline_cadence_hz: float = 15.0
## Comic ink vignette strength (0..1) around the outer edges when Rage is active.
@export_range(0.0, 1.0, 0.01) var rage_overlay_ink_strength: float = 0.88
## Signal-red border strength (0..1) when Rage is active.
@export_range(0.0, 1.0, 0.01) var rage_overlay_red_strength: float = 0.95
