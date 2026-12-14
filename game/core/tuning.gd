class_name Tuning
extends Resource
## Central gameplay tuning resource (`res://core/tuning.tres`).
## Every gameplay number lives here per contract `tuning` (#5); other lanes read `Tune.data.<field>`.

@export_group("Player")
@export_range(1.0, 1000.0, 1.0) var player_max_health: float = 100.0
## Paper Skin (Bad Idea, Spite): the one health segment you get, in HP.
@export_range(1.0, 100.0, 1.0) var bad_idea_paper_skin_hp: float = 25.0
@export_range(0.5, 50.0, 0.1) var player_run_speed: float = 10.5
@export_range(0.1, 20.0, 0.05) var player_jump_height_m: float = 1.6
@export_range(0.0, 0.5, 0.01) var coyote_time_s: float = 0.10
@export_range(0.0, 0.5, 0.01) var jump_buffer_s: float = 0.12
@export_range(0.0, 1.0, 0.05) var player_air_control: float = 0.7
@export_range(0.5, 4.0, 0.05) var player_eye_height_m: float = 1.7
@export_range(1.0, 100.0, 0.5) var player_gravity_mps2: float = 28.0
## Seconds from standing still to full speed on the ground, and back.
@export_range(0.01, 1.0, 0.01) var player_accel_s: float = 0.08
## Seconds for landing horizontal speed above `player_run_speed` to decay back to run speed.
@export_range(0.01, 5.0, 0.05) var player_momentum_ground_decay_s: float = 0.35
## Degrees turned per pixel of mouse movement.
@export_range(0.01, 1.0, 0.01) var player_mouse_sensitivity_deg: float = 0.12
## Degrees per second at full right-stick deflection.
@export_range(30.0, 720.0, 5.0) var player_stick_look_speed_deg: float = 180.0
@export_range(45.0, 90.0, 1.0) var player_pitch_limit_deg: float = 89.0
## Vertical field of view; 68 is about 100 across on a 16:9 screen.
@export_range(40.0, 100.0, 1.0) var player_fov_deg: float = 68.0

## Seconds from dying to restarting at the checkpoint; the screen fades out over it.
@export_range(0.1, 10.0, 0.1) var player_death_delay_s: float = 1.2
## Falling this far below the last floor stood on counts as a death.
@export_range(5.0, 200.0, 1.0) var player_fall_death_depth_m: float = 35.0
@export_range(0.0, 5.0, 0.05) var player_respawn_fade_s: float = 0.4
## After a death, the arena retry and the boss checkpoint restore at least this fraction of max health (DESIGN → Respawn health).
@export_range(0.0, 1.0, 0.05) var respawn_health_floor_frac: float = 0.5

@export_group("Controller look")
## Stick deflection ignored around the centre.
@export_range(0.0, 0.9, 0.01) var look_stick_deadzone_inner: float = 0.15
## Rim of the stick that already counts as full deflection.
@export_range(0.0, 0.5, 0.01) var look_stick_deadzone_outer: float = 0.05
@export_enum("Linear", "Exponential") var look_stick_curve: int = 1
## Pitch is flipped for the mouse and the right stick (Options > Invert Y).
@export var look_invert_y: bool = false
## Power applied to the deflection by the exponential curve.
@export_range(1.0, 4.0, 0.1) var look_stick_exponent: float = 2.0
## Stick or trigger travel that makes the gamepad the active device.
@export_range(0.05, 1.0, 0.05) var look_device_axis_threshold: float = 0.3

@export_group("Aim assist")
## 0 turns it off, 1 is full slowdown and pull. Controllers only.
@export_range(0.0, 1.0, 0.05) var aim_assist_strength: float = 0.5
## Look speed multiplier over an enemy at full strength.
@export_range(0.1, 1.0, 0.05) var aim_assist_slowdown_min: float = 0.7
## Old name of `aim_assist_slowdown_min`.
var aim_assist_slowdown: float:
	get:
		return aim_assist_slowdown_min
	set(value):
		aim_assist_slowdown_min = value
## Tracking: the reticle must be within this many degrees of a living hurtbox.
@export_range(0.0, 15.0, 0.5) var aim_assist_track_cone_deg: float = 4.0
## Tracking: share of the target's own angular velocity added to the look at full strength.
@export_range(0.0, 2.0, 0.05) var aim_assist_track_gain: float = 0.6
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
## Chance that a weakpoint kill leaves a small health pickup.
@export_range(0.0, 1.0, 0.05) var health_drop_weakpoint_chance: float = 0.35
## How far under a killed enemy the floor is looked for; none found, no drop.
@export_range(1.0, 200.0, 1.0) var health_drop_floor_search_m: float = 50.0
## A pistol weakpoint kill drops this many rifle rounds, or volley shells, whichever gun is emptier.
@export_range(1, 1000, 1) var ammo_drop_rifle_rounds: int = 20
@export_range(1, 500, 1) var ammo_drop_volley_shells: int = 4
@export_range(1, 1000, 1) var pickup_rifle_ammo: int = 40
@export_range(1, 500, 1) var pickup_volley_ammo: int = 6
@export_range(1, 20, 1) var pickup_satchel_amount: int = 1
## Seconds before a satchel pickup placed in the level returns after being taken (DESIGN: Satchel charge).
@export_range(1.0, 120.0, 1.0) var satchel_pickup_respawn_s: float = 20.0

## D-005 Quick Hands: for this long after a weakpoint kill, a mode switch takes the shorter time.
@export_range(0.0, 10.0, 0.1) var skill_quick_hands_window_s: float = 1.5
@export_range(0.0, 5.0, 0.01) var skill_quick_hands_switch_s: float = 0.2
## D-005 Scavenger: the pistol weakpoint-kill drop is this big instead, and flies to the player.
@export_range(1, 1000, 1) var skill_scavenger_rifle_rounds: int = 25
@export_range(1, 500, 1) var skill_scavenger_volley_shells: int = 5
@export_range(1.0, 60.0, 0.5) var skill_scavenger_fly_speed_mps: float = 14.0
## D-005 Cold Read: Rage from a weakpoint hit on a parry- or Burst-staggered enemy is multiplied by this.
@export_range(1.0, 5.0, 0.05) var skill_cold_read_rage_mult: float = 1.5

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
@export_range(0.0, 45.0, 0.1) var volley_spread_deg: float = 4.2
@export_range(0.0, 1000.0, 0.5) var volley_falloff_start_m: float = 8.0
@export_range(0.0, 1000.0, 0.5) var volley_falloff_end_m: float = 15.0
@export_range(0.0, 1.0, 0.05) var volley_falloff_min: float = 0.25
@export_range(1, 64, 1) var volley_pellets: int = 8

@export_group("Combat")
@export_range(0.0, 5.0, 0.05) var mode_switch_s: float = 0.35
## A put-away mode's magazine refills from its reserve after this long.
@export_range(0.0, 30.0, 0.1) var stowed_reload_s: float = 2.0
## Empty-gun feedback (#739): a dry gun with no reserve swaps to a mode with ammo after this long.
@export_range(0.0, 2.0, 0.05) var empty_swap_delay_s: float = 0.25
## The ammo count pulses at or below this share of the magazine, at `low_ammo_pulse_hz`.
@export_range(0.0, 1.0, 0.05) var low_ammo_fraction: float = 0.25
@export_range(0.5, 10.0, 0.5) var low_ammo_pulse_hz: float = 3.0
@export_range(1.0, 10.0, 0.1) var weakpoint_multiplier: float = 2.5
## Real seconds the game almost freezes on a weakpoint hit (0 turns it off).
@export_range(0.0, 0.5, 0.005) var weakpoint_hitstop_s: float = 0.04
## Game speed during that freeze.
@export_range(0.01, 1.0, 0.01) var weakpoint_hitstop_time_scale: float = 0.05
## Weakpoint glow peak while its enemy is staggered (the halo is bone-white, so this is the only amber).
@export_range(1.0, 8.0, 0.1) var weakpoint_stagger_emission: float = 3.0
## Health of a Damageable that sets none of its own.
@export_range(1.0, 100000.0, 1.0) var damageable_default_health: float = 100.0
## How far a hitscan shot reaches.
@export_range(1.0, 1000.0, 1.0) var weapon_range_m: float = 200.0

@export_group("Rage Overlay")
## Gamepad Rage is L3 + R3; the second stick click must land within this many seconds of the first.
@export_range(0.05, 0.5, 0.01) var rage_chord_window_s: float = 0.15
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
@export_group("Impact Feel")
## Global accessibility intensity multiplier for camera recoil, explosion shake, and hit-stop (0 = off, 1 = default).
@export_range(0.0, 2.0, 0.05) var impact_feel_intensity: float = 1.0

@export_subgroup("Viewmodel Recoil")
## The gun in your hands kicks per shot (#742): metres back, degrees of muzzle-up pitch, seconds to settle. Scaled by `impact_feel_intensity`.
@export_range(0.0, 0.2, 0.001) var viewmodel_recoil_pistol_back_m: float = 0.035
@export_range(0.0, 20.0, 0.1) var viewmodel_recoil_pistol_pitch_deg: float = 5.0
@export_range(0.02, 1.0, 0.01) var viewmodel_recoil_pistol_settle_s: float = 0.09
@export_range(0.0, 0.2, 0.001) var viewmodel_recoil_rifle_back_m: float = 0.012
@export_range(0.0, 20.0, 0.1) var viewmodel_recoil_rifle_pitch_deg: float = 1.2
@export_range(0.0, 5.0, 0.1) var viewmodel_recoil_rifle_yaw_deg: float = 0.6
@export_range(0.02, 1.0, 0.01) var viewmodel_recoil_rifle_settle_s: float = 0.05
@export_range(0.0, 0.2, 0.001) var viewmodel_recoil_volley_back_m: float = 0.06
@export_range(0.0, 30.0, 0.1) var viewmodel_recoil_volley_pitch_deg: float = 9.0
@export_range(0.02, 1.0, 0.01) var viewmodel_recoil_volley_settle_s: float = 0.18
## Volley pump tilt after the shot: degrees of muzzle-down tilt over this many seconds.
@export_range(0.0, 30.0, 0.1) var viewmodel_recoil_volley_pump_deg: float = 6.0
@export_range(0.02, 1.0, 0.01) var viewmodel_recoil_volley_pump_s: float = 0.25
## A Rage shot kicks this many times harder than a normal one.
@export_range(1.0, 5.0, 0.1) var rage_shot_recoil_mult: float = 2.0
## Reload: roll the gun down this far over the first `down_frac` of the reload, hold, return over the last `up_frac`.
@export_range(0.0, 45.0, 0.5) var viewmodel_reload_roll_deg: float = 20.0
@export_range(0.05, 0.5, 0.01) var viewmodel_reload_down_frac: float = 0.3
@export_range(0.05, 0.5, 0.01) var viewmodel_reload_up_frac: float = 0.2

@export_subgroup("Recoil Kick")
@export_range(0.0, 15.0, 0.05) var recoil_pistol_pitch_deg: float = 1.6
@export_range(0.0, 10.0, 0.05) var recoil_pistol_roll_deg: float = 0.45
@export_range(10.0, 2000.0, 5.0) var recoil_pistol_stiffness: float = 625.0
@export_range(1.0, 200.0, 1.0) var recoil_pistol_damping: float = 45.0

@export_range(0.0, 15.0, 0.05) var recoil_rifle_pitch_deg: float = 0.75
@export_range(0.0, 10.0, 0.05) var recoil_rifle_roll_deg: float = 0.35
@export_range(10.0, 2000.0, 5.0) var recoil_rifle_stiffness: float = 784.0
@export_range(1.0, 200.0, 1.0) var recoil_rifle_damping: float = 50.0

@export_range(0.0, 20.0, 0.05) var recoil_volley_pitch_deg: float = 4.2
@export_range(0.0, 15.0, 0.05) var recoil_volley_roll_deg: float = 1.8
@export_range(10.0, 2000.0, 5.0) var recoil_volley_stiffness: float = 256.0
@export_range(1.0, 200.0, 1.0) var recoil_volley_damping: float = 26.0
@export_range(0.0, 1.0, 0.02) var recoil_volley_trauma: float = 0.22

@export_range(1.0, 25.0, 0.5) var recoil_max_pitch_deg: float = 8.0
@export_range(0.5, 15.0, 0.25) var recoil_max_roll_deg: float = 4.5

@export_subgroup("Trauma Shake")
@export_range(0.1, 10.0, 0.1) var shake_trauma_decay_per_s: float = 2.4
@export_range(1.0, 4.0, 0.1) var shake_trauma_power: float = 2.0
@export_range(1.0, 60.0, 1.0) var shake_noise_freq_hz: float = 24.0
@export_range(0.0, 15.0, 0.1) var shake_max_pitch_deg: float = 2.8
@export_range(0.0, 15.0, 0.1) var shake_max_yaw_deg: float = 2.0
@export_range(0.0, 15.0, 0.1) var shake_max_roll_deg: float = 3.2
@export_range(0.0, 0.5, 0.01) var shake_max_offset_m: float = 0.08
@export_range(0.0, 1.0, 0.05) var shake_explosion_base_trauma: float = 0.95
@export_range(1.0, 10.0, 0.1) var shake_explosion_range_mult: float = 3.5
@export_range(1.0, 30.0, 0.5) var shake_explosion_min_range_m: float = 6.0
@export_range(0.5, 4.0, 0.1) var shake_explosion_falloff_exp: float = 1.5
@export_range(1.0, 100.0, 1.0) var shake_explosion_ref_force: float = 20.0
@export_range(0.0, 2.0, 0.05) var shake_explosion_force_min_scale: float = 0.4
@export_range(0.5, 4.0, 0.05) var shake_explosion_force_max_scale: float = 1.5
@export_range(0.0, 1.0, 0.02) var shake_hit_weakpoint_trauma: float = 0.14
@export_range(0.0, 1.0, 0.02) var shake_hit_rage_trauma: float = 0.20

@export_subgroup("Hit-Stop")
@export_range(0.0, 0.2, 0.005) var hitstop_weakpoint_kill_s: float = 0.035
@export_range(0.0, 0.2, 0.005) var hitstop_rage_shot_s: float = 0.028
@export_range(0.0, 0.2, 0.005) var hitstop_rage_weakpoint_s: float = 0.040
@export_range(0.01, 1.0, 0.01) var hitstop_time_scale: float = 0.05
@export_range(0.0, 1.0, 0.01) var hitstop_cooldown_s: float = 0.12
## Stagger duration applied to a melee attacker when parried (DESIGN.md).
@export_range(0.2, 5.0, 0.05) var parry_stagger_s: float = 1.5
## Further weakpoint multiplier while a melee attacker is parry-staggered (D-002: ×1.5 on top of ×2.5).
@export_range(1.0, 5.0, 0.1) var parry_weakpoint_mult: float = 1.5

@export_group("Jackal Claw")
@export_range(10.0, 500.0, 1.0) var jackal_claw_max_health: float = 60.0
## Slightly slower than `player_run_speed` (10.5 m/s) so packs pressure without becoming un-kiteable.
@export_range(1.0, 25.0, 0.1) var jackal_claw_run_speed: float = 8.2
@export_range(2.0, 80.0, 0.5) var jackal_claw_accel_mps2: float = 28.0
@export_range(1.0, 30.0, 0.5) var jackal_claw_turn_speed_rad: float = 10.0
## Preferred half-ring standoff radius when a pack fans around the player.
@export_range(1.0, 10.0, 0.1) var jackal_claw_ring_radius_m: float = 2.8
## Half-angle of the front half-ring fan (±80 deg = 160 deg arc).
@export_range(30.0, 120.0, 5.0) var jackal_claw_ring_half_arc_deg: float = 80.0
## Minimum personal-space radius between packmates so they fan out instead of stacking.
@export_range(0.5, 5.0, 0.1) var jackal_claw_separation_radius_m: float = 1.6
@export_range(0.5, 20.0, 0.5) var jackal_claw_separation_weight: float = 4.5
## Distance at which a token-holding Jackal Claw starts its 2-swipe combo.
@export_range(1.0, 8.0, 0.1) var jackal_claw_attack_range_m: float = 3.2
## Actual melee claw hit reach when a swipe strikes.
@export_range(1.0, 6.0, 0.1) var jackal_claw_hit_reach_m: float = 2.7
@export_range(1.0, 100.0, 1.0) var jackal_claw_swipe_damage: float = 12.0
## Cyan (#36f0ff) parryable telegraph duration on each swipe of the 2-swipe combo.
@export_range(0.15, 2.0, 0.05) var jackal_claw_swipe_tell_s: float = 0.55
## Active claw strike duration per swipe.
@export_range(0.03, 0.5, 0.01) var jackal_claw_swipe_active_s: float = 0.1
## Brief gap between swipe 1 active finish and swipe 2 tell start.
@export_range(0.05, 1.0, 0.01) var jackal_claw_combo_gap_s: float = 0.22
## Post-combo recovery before chasing again.
@export_range(0.1, 2.0, 0.05) var jackal_claw_recovery_s: float = 0.55
## Cooldown before the same Jackal Claw may claim another melee token.
@export_range(0.1, 5.0, 0.05) var jackal_claw_attack_cooldown_s: float = 0.85
## Short forward step-in lunge speed during each active swipe.
@export_range(0.0, 15.0, 0.5) var jackal_claw_lunge_speed_mps: float = 5.5

@export_group("Brute")
@export_range(100.0, 5000.0, 10.0) var brute_max_health: float = 900.0
@export_range(0.5, 8.0, 0.1) var brute_walk_speed: float = 4.2
@export_range(1.0, 30.0, 0.5) var brute_accel_mps2: float = 12.0
@export_range(0.2, 6.0, 0.1) var brute_turn_speed_rad: float = 2.6
## A player behind the Brute (more than this off his facing) and within this range for `brute_rear_delay_s` is
## answered with a stomp whose ring reaches `brute_rear_stomp_range_m` (#1956).
@export_range(90.0, 170.0, 1.0) var brute_rear_angle_deg: float = 120.0
@export_range(2.0, 10.0, 0.1) var brute_rear_range_m: float = 5.0
@export_range(2.0, 10.0, 0.1) var brute_rear_stomp_range_m: float = 5.5
@export_range(0.5, 6.0, 0.1) var brute_rear_delay_s: float = 1.5
## Going round him faster than this (bearing from the Brute, rad/s) is circling, not staying behind: no rear stomp.
## Keep it above `brute_turn_speed_rad`, or a player he is turning after counts as circling.
@export_range(0.5, 6.0, 0.1) var brute_rear_circle_rad_s: float = 3.0
## He walks in until at stomp range. Further off than this plus 4 m, a Brute making no progress counts as stuck.
@export_range(8.0, 40.0, 0.5) var brute_hold_max_m: float = 8.0
@export_range(0.3, 3.0, 0.05) var brute_gatling_spinup_s: float = 1.0
@export_range(0.5, 5.0, 0.05) var brute_gatling_sweep_s: float = 2.0
@export_range(20.0, 160.0, 1.0) var brute_gatling_arc_deg: float = 40.0
@export_range(5.0, 120.0, 1.0) var brute_gatling_track_deg_s: float = 55.0
## Reaction of the sweep centre: it closes this fraction of its error to the player per second
## (lower = a strafing player outruns the stream).
@export_range(0.2, 10.0, 0.1) var brute_gatling_track_gain: float = 2.5
@export_range(0.02, 0.3, 0.01) var brute_gatling_tick_s: float = 0.07
@export_range(1.0, 40.0, 0.5) var brute_gatling_damage: float = 4.0
## Half-width of one tracer's hit cone, in degrees.
@export_range(0.5, 10.0, 0.1) var brute_gatling_hit_cone_deg: float = 4.0
@export_range(10.0, 60.0, 1.0) var brute_gatling_range_m: float = 32.0
@export_range(0.5, 8.0, 0.1) var brute_gatling_cooldown_s: float = 2.2
## Weakpoint damage on the shoulder feed drum that breaks it for good.
@export_range(50.0, 2000.0, 10.0) var brute_drum_break_damage: float = 375.0
## Death: the Brute topples (18 degrees over 0.7 s), its rear tank bursts if still whole, then it fades
## and is freed this long after the kill.
@export_range(0.8, 4.0, 0.05) var brute_death_collapse_s: float = 1.4
## Brute part 2. Charge (only after the drum broke): lowered-head wind-up, then a straight run.
@export_range(0.2, 2.0, 0.05) var brute_charge_windup_s: float = 0.9
@export_range(4.0, 25.0, 0.5) var brute_charge_speed_mps: float = 12.0
## A charge that hits nothing ends after this distance (trigger distance + 4 m, so it always reaches you).
@export_range(5.0, 40.0, 0.5) var brute_charge_max_m: float = 26.0
## Dodged charge (no wall, no player hit): the Brute skids and the rear tank stays exposed this long.
@export_range(0.5, 4.0, 0.1) var brute_charge_skid_s: float = 1.5
## The ink-dust streak on the floor along the locked charge line shows for the last part of the wind-up.
@export_range(0.2, 1.5, 0.05) var brute_charge_streak_s: float = 0.6
## Stun after hitting a wall or pier: the rear tank is exposed.
@export_range(0.5, 6.0, 0.1) var brute_charge_stun_s: float = 2.0
@export_range(1.0, 200.0, 1.0) var brute_charge_damage: float = 35.0
@export_range(0.5, 4.0, 0.1) var brute_charge_hit_radius_m: float = 1.7
@export_range(0.5, 10.0, 0.1) var brute_charge_cooldown_s: float = 5.0
## Charges start between these distances (closer than the stomp range it stomps instead).
@export_range(4.0, 30.0, 0.5) var brute_charge_min_m: float = 5.0
@export_range(6.0, 40.0, 0.5) var brute_charge_trigger_m: float = 22.0
## Barrel backhand: cyan tell, parryable, front arc only.
@export_range(1.0, 6.0, 0.1) var brute_backhand_range_m: float = 3.0
@export_range(30.0, 180.0, 1.0) var brute_backhand_arc_deg: float = 110.0
@export_range(0.2, 2.0, 0.05) var brute_backhand_tell_s: float = 0.55
@export_range(1.0, 200.0, 1.0) var brute_backhand_damage: float = 30.0
@export_range(0.2, 4.0, 0.05) var brute_backhand_parry_stagger_s: float = 1.0
@export_range(0.5, 8.0, 0.1) var brute_melee_cooldown_s: float = 1.8
## Stomp: ground-ring tell, not parryable, knocks the player back.
@export_range(1.0, 8.0, 0.1) var brute_stomp_range_m: float = 4.0
@export_range(0.2, 2.0, 0.05) var brute_stomp_tell_s: float = 0.9
@export_range(1.0, 200.0, 1.0) var brute_stomp_damage: float = 25.0
@export_range(1.0, 30.0, 0.5) var brute_stomp_knockback_mps: float = 11.0
## Rear tank weakpoint: this much weakpoint damage detonates it.
@export_range(50.0, 2000.0, 10.0) var brute_tank_break_damage: float = 300.0
## Detonation damage as a share of the Brute's max health.
@export_range(0.0, 1.0, 0.01) var brute_tank_blast_fraction: float = 0.25
@export_range(0.5, 8.0, 0.1) var brute_tank_stagger_s: float = 3.0
## At this share of his health he enrages (#2253): a roar this long, then every pause is multiplied by the
## pause multiplier, he walks faster and each charge chains into a stomp.
@export_range(0.1, 0.9, 0.05) var brute_enrage_health_fraction: float = 0.5
@export_range(0.2, 3.0, 0.05) var brute_enrage_roar_s: float = 1.0
@export_range(0.2, 1.0, 0.05) var brute_enrage_pause_mult: float = 0.5
@export_range(1.0, 2.0, 0.05) var brute_enrage_speed_mult: float = 1.25
## A charge only starts with this much clear floor in front of him.
@export_range(2.0, 20.0, 0.5) var brute_charge_run_up_m: float = 7.0

@export_group("Herald")
@export_range(50.0, 1000.0, 5.0) var herald_max_health: float = 480.0
@export_range(0.5, 8.0, 0.1) var herald_walk_speed: float = 3.5
@export_range(1.0, 30.0, 0.5) var herald_accel_mps2: float = 8.0
## It stays this far from the player (behind its allies), backing off or walking in to hold the band.
@export_range(4.0, 30.0, 0.5) var herald_hold_min_m: float = 14.0
@export_range(4.0, 40.0, 0.5) var herald_hold_max_m: float = 19.0
## Cables reach ground allies within this distance of the Herald; at most `herald_max_cables` at once.
@export_range(5.0, 30.0, 0.5) var herald_cable_range_m: float = 20.0
@export_range(1, 6, 1) var herald_max_cables: int = 3
## A cable stretched past this distance snaps (the ally ran off).
@export_range(5.0, 40.0, 0.5) var herald_cable_break_m: float = 24.0
## Cabled allies take this share of body and blast damage; weakpoints stay at full damage.
@export_range(0.0, 1.0, 0.05) var herald_cabled_body_scale: float = 0.25
## Cabled allies move this much faster (charges and leaps excluded).
@export_range(1.0, 2.0, 0.05) var herald_cabled_speed_scale: float = 1.2
## Cabled allies' attack cooldowns run this much faster; tells stay the same length.
@export_range(1.0, 2.0, 0.05) var herald_cabled_attack_rate_scale: float = 1.3
## Wait before a new ally is cabled after a cabled one died.
@export_range(0.0, 10.0, 0.1) var herald_recable_delay_s: float = 2.0
## Delay between spawning and the first cables going out (so the player can watch them).
@export_range(0.0, 5.0, 0.1) var herald_first_cast_s: float = 1.0
## Weakpoint damage on the horn crown that breaks it for good.
@export_range(50.0, 1000.0, 10.0) var herald_crown_break_damage: float = 375.0
## Stagger given to every cabled ally when the crown breaks.
@export_range(0.1, 5.0, 0.1) var herald_crown_break_stagger_s: float = 2.0
## Cables stay snapped this long after a Rage Burst.
@export_range(0.5, 10.0, 0.1) var herald_burst_snap_s: float = 4.0
## Visual only: how far a Herald cable hangs below its straight line, as a share of its length.
@export_range(0.0, 0.3, 0.01) var herald_cable_sag: float = 0.08
## Visual only: speed of the pale pulse that runs along a cable to its ally.
@export_range(1.0, 40.0, 0.5) var herald_cable_pulse_speed: float = 10.0
## Close horn blast: starts when the player is within `herald_blast_trigger_m`.
@export_range(1.0, 10.0, 0.5) var herald_blast_trigger_m: float = 4.0
@export_range(0.2, 2.0, 0.05) var herald_blast_tell_s: float = 0.9
@export_range(0.0, 60.0, 1.0) var herald_blast_damage: float = 10.0
@export_range(0.0, 30.0, 0.5) var herald_blast_knockback_mps: float = 12.0
@export_range(0.0, 20.0, 0.5) var herald_blast_lift_mps: float = 5.0
@export_range(0.2, 4.0, 0.1) var herald_blast_recovery_s: float = 1.5
@export_range(0.5, 10.0, 0.1) var herald_blast_cooldown_s: float = 4.0

@export_group("Jackal Pouncer")
@export_range(1.0, 500.0, 1.0) var pouncer_health: float = 40.0
@export_range(1.0, 25.0, 0.1) var pouncer_run_speed: float = 9.0
## Sideways speed while circling the player.
@export_range(0.5, 20.0, 0.1) var pouncer_orbit_speed: float = 5.5
@export_range(2.0, 80.0, 0.5) var pouncer_accel_mps2: float = 30.0
@export_range(1.0, 30.0, 0.5) var pouncer_turn_speed_rad: float = 10.0
@export_range(2.0, 30.0, 0.5) var pouncer_orbit_min_m: float = 8.0
@export_range(2.0, 40.0, 0.5) var pouncer_orbit_max_m: float = 12.0
## Pouncers closer than this push apart so they circle from different sides.
@export_range(0.5, 12.0, 0.1) var pouncer_separation_radius_m: float = 4.0
## Circling time before a fresh Pouncer may crouch.
@export_range(0.0, 10.0, 0.05) var pouncer_first_attack_delay_s: float = 1.2
## Circling time between leaps.
@export_range(0.1, 10.0, 0.05) var pouncer_attack_cooldown_s: float = 2.4
## Crouch with rising whistle and cyan tell before the leap.
@export_range(0.2, 3.0, 0.05) var pouncer_tell_s: float = 0.7
## Flight time to the spot the player was on at take-off (it commits).
@export_range(0.2, 3.0, 0.05) var pouncer_leap_s: float = 0.75
@export_range(1.0, 100.0, 0.5) var pouncer_leap_gravity_mps2: float = 28.0
@export_range(1.0, 100.0, 1.0) var pouncer_leap_damage: float = 18.0
@export_range(0.5, 5.0, 0.1) var pouncer_hit_reach_m: float = 2.0
## The leap aims at where a moving player will be: this fraction of the way along their flight-time path.
@export_range(0.0, 1.0, 0.05) var pouncer_lead_factor: float = 0.5
## Sideways correction (m/s) a Pouncer may steer in the air toward a strafing player.
@export_range(0.0, 15.0, 0.5) var pouncer_homing_mps: float = 4.0
## Fraction of the flight, from take-off, during which that homing works.
@export_range(0.0, 1.0, 0.05) var pouncer_homing_frac: float = 0.6
## The thwip and parry chime sound this long before the predicted contact.
@export_range(0.05, 0.5, 0.01) var pouncer_chime_lead_s: float = 0.2
## Standing still after landing.
@export_range(0.0, 3.0, 0.05) var pouncer_recovery_s: float = 0.6
## Spin time between a bottle bursting and the explosion.
@export_range(0.05, 2.0, 0.05) var pouncer_corkscrew_s: float = 0.45
@export_range(0.0, 30.0, 0.5) var pouncer_corkscrew_speed: float = 7.0
## Bottle explosion: damages enemies only, never the player.
@export_range(0.5, 12.0, 0.1) var pouncer_explosion_radius_m: float = 3.0
@export_range(1.0, 500.0, 1.0) var pouncer_explosion_damage: float = 60.0
@export_range(0.0, 60.0, 0.5) var pouncer_explosion_force: float = 12.0
@export_range(0.05, 2.0, 0.05) var pouncer_burst_vfx_s: float = 0.4

@export_group("Scrap Kite")
## ~150 HP (D-001): 2 pistol core hits, or one reflected harpoon (60 x 2.5).
@export_range(10.0, 1000.0, 1.0) var kite_health: float = 150.0
## Altitude above the player's feet and distance from the player while circling (D-001: 6-12 m).
@export_range(2.0, 30.0, 0.5) var kite_altitude_min_m: float = 6.0
@export_range(2.0, 30.0, 0.5) var kite_altitude_max_m: float = 12.0
@export_range(2.0, 30.0, 0.5) var kite_orbit_min_m: float = 6.0
@export_range(2.0, 40.0, 0.5) var kite_orbit_max_m: float = 12.0
## Under an arena ceiling the Kite stays this far below it.
@export_range(0.0, 5.0, 0.1) var kite_ceiling_margin_m: float = 1.5
@export_range(0.5, 12.0, 0.1) var kite_drift_speed: float = 4.0
@export_range(1.0, 40.0, 0.5) var kite_accel_mps2: float = 8.0
@export_range(0.0, 1.0, 0.05) var kite_bob_m: float = 0.2
@export_range(0.5, 6.0, 0.1) var kite_bob_period_s: float = 2.0
@export_range(0.0, 10.0, 0.05) var kite_first_attack_delay_s: float = 1.5
@export_range(0.5, 12.0, 0.1) var kite_attack_cooldown_s: float = 3.5
## Stop (wings snap flat) + wind-up; the cyan tell and the ratchet last stop + wind-up (~0.9 s).
@export_range(0.05, 1.0, 0.05) var kite_stop_s: float = 0.2
@export_range(0.1, 2.0, 0.05) var kite_windup_s: float = 0.7
@export_range(0.2, 4.0, 0.05) var kite_recovery_s: float = 1.2
@export_range(2.0, 60.0, 0.5) var kite_harpoon_speed: float = 18.0
@export_range(1.0, 100.0, 1.0) var kite_harpoon_damage: float = 15.0
## Own gravity while crashing, half the player's.
@export_range(2.0, 40.0, 0.5) var kite_fall_gravity_mps2: float = 14.0
@export_range(0.0, 6.0, 0.1) var kite_fall_spin_turns_per_s: float = 1.5
## Crash after a core kill: damages enemies only, never the player.
@export_range(0.5, 12.0, 0.1) var kite_crash_radius_m: float = 3.0
@export_range(1.0, 500.0, 1.0) var kite_crash_damage: float = 60.0
@export_range(0.0, 60.0, 0.5) var kite_crash_force: float = 10.0
## Wreck pieces stay this long before the corpse is freed.
@export_range(0.5, 20.0, 0.5) var kite_wreck_s: float = 5.0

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
## D-008 (c) warning ladder, cue onset to contact (`TellLadder`, `test_tell_ladder.gd`): fast cyan.
@export_range(0.3, 1.0, 0.05) var enemy_tell_fast_s: float = 0.55
## Committed cyan: the Pouncer leap, the Kite harpoon and the boss plasma bolt light up this long before contact.
@export_range(0.5, 1.2, 0.05) var enemy_tell_committed_s: float = 0.75
## Every cyan warning ends with this build-up: the pulse rate doubles and the glint jumps.
@export_range(0.05, 0.4, 0.01) var enemy_tell_crescendo_s: float = 0.2
## Default lead duration (seconds) for the cyan `#36f0ff` parry tell.
@export_range(0.1, 3.0, 0.05) var enemy_parry_tell_lead_s: float = 0.55
## Pulse rate (Hz) of the cyan parry tell glow and glint.
@export_range(1.0, 30.0, 0.5) var enemy_parry_tell_pulse_hz: float = 14.0
## Gravity applied to enemies launched by knockback.
@export_range(1.0, 100.0, 0.5) var enemy_knockback_gravity_mps2: float = 28.0
## Horizontal ground deceleration (m/s^2) bleeding off knockback velocity.
@export_range(1.0, 100.0, 0.5) var enemy_knockback_friction_mps2: float = 24.0
## Minimum upward direction component when an explosion knocks back a grounded enemy.
@export_range(0.0, 1.0, 0.05) var enemy_explosion_upward_bias: float = 0.35
## Enemies with `knockback_resistance` at or above this (Brute 0.9, Herald 0.6) take no explosion push at all.
@export_range(0.0, 1.0, 0.05) var enemy_heavy_knockback_resistance: float = 0.6
## Minimum impulse multiplier at the outer edge of an explosion's radius.
@export_range(0.0, 1.0, 0.05) var enemy_knockback_min_falloff: float = 0.25
## Seconds between death and `queue_free()` so hit/kill feedback settles cleanly.
@export_range(0.0, 5.0, 0.05) var enemy_death_cleanup_delay_s: float = 0.6
## Seconds a dead enemy holds its hit pose (visual unchanged) before the squash starts; part of the cleanup delay.
@export_range(0.0, 2.0, 0.05) var enemy_death_hold_s: float = 0.15
## Metres below its spawn height at which an enemy counts as fallen out of the world and is put back at its chute.
@export_range(5.0, 200.0, 1.0) var enemy_fall_limit_m: float = 30.0
## Seconds an enemy may make no progress (moved < 1 m, target > 6 m away) before it is put back at its chute.
@export_range(3.0, 60.0, 0.5) var enemy_stuck_time_s: float = 6.0

@export_subgroup("Presence Audio")
## Maximum simultaneous enemy positional presence loops so dense packs (8+ enemies) stay readable.
@export_range(0, 16, 1) var enemy_audio_max_loops: int = 3
## Quiet mix volume (dB) on the SFX bus for enemy presence loops (sits under gunfire and tells).
@export_range(-40.0, 0.0, 0.5) var enemy_audio_loop_volume_db: float = -10.0
## 3D inverse-distance reference radius (m) for enemy presence loops.
@export_range(1.0, 30.0, 0.5) var enemy_audio_loop_unit_size_m: float = 5.5
## Distance (m) beyond which distant enemy presence loops are attenuated out of the mix.
@export_range(5.0, 80.0, 1.0) var enemy_audio_loop_max_distance_m: float = 28.0
## Symmetric per-enemy pitch jitter (+/- fraction around 1.0) so same-type loops never flange.
@export_range(0.0, 0.2, 0.005) var enemy_audio_loop_pitch_jitter: float = 0.06
## Distance advantage (m) a waiting enemy needs over an active same-type looper to steal its slot.
@export_range(0.0, 10.0, 0.1) var enemy_audio_switch_hysteresis_m: float = 1.5
## Interval (seconds) between pool distance re-evaluations while enemies move.
@export_range(0.02, 1.0, 0.01) var enemy_audio_pool_refresh_s: float = 0.10

@export_group("Arena")
## The next wave starts when the arena's live threat is at or below this fraction of the current wave's threat (~20%).
@export_range(0.0, 1.0, 0.05) var arena_wave_advance_ratio: float = 0.2
## Threat weights (D-008 b): a living heavy holds the next wave.
@export_range(1, 20, 1) var threat_weight_claw: int = 1
@export_range(1, 20, 1) var threat_weight_pouncer: int = 1
@export_range(1, 20, 1) var threat_weight_kite: int = 2
@export_range(1, 20, 1) var threat_weight_herald: int = 3
@export_range(1, 20, 1) var threat_weight_brute: int = 6
## In the last wave, this many enemies or fewer hunt the player (D-008 d).
@export_range(0, 8, 1) var arena_hunt_remaining: int = 2
## A hunting enemy comes within this distance of the player and into view.
@export_range(4.0, 30.0, 0.5) var arena_hunt_distance_m: float = 10.0
## Seconds between consecutive enemy spawns from the same SpawnChute within a wave.
@export_range(0.0, 2.0, 0.05) var arena_spawn_stagger_s: float = 0.25
## Most non-chute enemies an arena instantiates per frame, so a big wave never lands in one frame (#787).
@export_range(1, 16, 1) var arena_spawns_per_frame: int = 1
## Seconds for an arena lock-in door slab to slide closed on entry.
@export_range(0.05, 5.0, 0.05) var arena_door_close_s: float = 0.3
## Seconds for an arena lock-in door slab to slide open when the arena clears.
@export_range(0.05, 5.0, 0.05) var arena_door_open_s: float = 0.5
## Seconds for a BlastShutter exit door to slide upward when its arena clears.
@export_range(0.05, 5.0, 0.05) var blast_shutter_open_time_s: float = 0.5
## Playback volume (dB) on the SFX bus for the BlastShutter hydraulic opening hiss.
@export_range(-40.0, 6.0, 0.5) var blast_shutter_hiss_volume_db: float = -3.0
## Lead time (seconds) for the SpawnChute hydraulic clang + dust puff tell before spawning an enemy.
@export_range(0.05, 5.0, 0.05) var spawn_chute_tell_s: float = 0.7
## Playback volume (dB) on the SFX bus for the SpawnChute warning clang.
@export_range(-40.0, 6.0, 0.5) var spawn_chute_clang_volume_db: float = -1.5
## Move speed (m/s) for placeholder stand-in capsule enemies in arena demos.
@export_range(0.5, 20.0, 0.1) var arena_standin_enemy_speed: float = 4.5
## Starting health for placeholder stand-in capsule enemies in arena demos.
@export_range(1.0, 500.0, 1.0) var arena_standin_enemy_health: float = 60.0

@export_group("Gore")
## Master comic gore toggle (will be wired to options menu once settings land).
@export var gore_enabled: bool = true
## Maximum pooled ink-splat Decal nodes alive at once.
@export_range(1, 256, 1) var gore_decal_max: int = 48
## Seconds a kill blood decal stays at full opacity before fading out.
@export_range(0.5, 120.0, 0.5) var gore_decal_life_s: float = 18.0
## Seconds a kill blood decal takes to fade out after `gore_decal_life_s`.
@export_range(0.1, 10.0, 0.1) var gore_decal_fade_s: float = 1.5
## Max raycast distance from a killed enemy to stamp floor/wall ink-splat decals.
@export_range(0.5, 12.0, 0.25) var gore_decal_search_radius_m: float = 4.0
@export_range(0.2, 4.0, 0.05) var gore_decal_size_min_m: float = 0.9
@export_range(0.2, 4.0, 0.05) var gore_decal_size_max_m: float = 1.55
## Pooled hit ink-splat burst capacity and lifetime.
@export_range(4, 256, 1) var gore_splat_pool_max: int = 48
@export_range(0.05, 1.0, 0.01) var gore_splat_life_s: float = 0.18
## Pooled ballistic ink-droplet capacity, lifetime, and count per damaging hit.
@export_range(16, 512, 1) var gore_droplet_pool_max: int = 160
@export_range(0.05, 1.5, 0.01) var gore_droplet_life_s: float = 0.28
@export_range(1, 24, 1) var gore_droplets_per_hit: int = 7
## Killing hit damage at or above this value bursts chunky gibs (weakpoint kills always gib).
@export_range(1.0, 500.0, 1.0) var gore_gib_damage_threshold: float = 60.0
@export_range(1, 16, 1) var gore_gib_min_count: int = 4
@export_range(1, 16, 1) var gore_gib_max_count: int = 8
## Maximum pooled gib chunks alive at once.
@export_range(4, 256, 1) var gore_gib_pool_max: int = 48
## Seconds a gib chunk lives before fading/shrinking out.
@export_range(0.5, 60.0, 0.5) var gore_gib_life_s: float = 6.0
@export_range(0.1, 5.0, 0.1) var gore_gib_fade_s: float = 1.0
@export_range(0.5, 30.0, 0.25) var gore_gib_speed_min: float = 4.5
@export_range(0.5, 30.0, 0.25) var gore_gib_speed_max: float = 9.0
@export_range(0.0, 20.0, 0.25) var gore_gib_upward_boost: float = 4.2
@export_range(1.0, 60.0, 0.5) var gore_gib_gravity_mps2: float = 20.0
@export_range(0.0, 0.9, 0.05) var gore_gib_bounce: float = 0.35
@export_group("Parry and melee")
## The first part of a swing that parries.
@export var parry_window_s: float = 0.15
@export var parry_window_rage_s: float = 0.3
## A hit that arrives this long before the press is held and still parried.
@export var parry_late_grace_s: float = 0.05
## Parryable only from inside this front arc (full width).
@export var parry_arc_deg: float = 150.0
## Real seconds of freeze on a parry (0 turns it off).
@export var parry_hitstop_s: float = 0.15
@export var parry_hitstop_time_scale: float = 0.05
## A hit landing this soon after the press is a perfect parry.
@export var parry_perfect_window_s: float = 0.06
@export var parry_perfect_rage_gain: float = 4.0
@export var parry_perfect_hitstop_s: float = 0.22
## Perfect parries this close together count up (x2, x3).
@export var parry_perfect_streak_s: float = 4.0
## Real seconds the black and white impact panel holds.
@export var parry_perfect_panel_s: float = 0.1
@export var parry_perfect_word_s: float = 0.5
## Field-of-view punch in degrees, scaled by the camera-shake option.
@export var parry_perfect_punch_deg: float = 4.0
## Metres an enemy's model is knocked back by a parry and a perfect one.
@export var parry_knock_m: float = 0.3
@export var parry_perfect_knock_m: float = 0.55
## Parry screen-edge flash (#746); the Options reduce_flashing setting also turns it off.
@export var parry_flash_enabled: bool = true
## Camera trauma a parry requests.
@export var parry_trauma: float = 0.3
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

@export_group("Weapon Audio")
## Base mix volume (dB) on the SFX bus for each gun mode and the mode-switch cue.
@export_range(-24.0, 6.0, 0.5) var weapon_audio_pistol_volume_db: float = -1.5
@export_range(-24.0, 6.0, 0.5) var weapon_audio_rifle_volume_db: float = -3.0
@export_range(-24.0, 6.0, 0.5) var weapon_audio_volley_volume_db: float = 0.0
@export_range(-24.0, 6.0, 0.5) var weapon_audio_switch_volume_db: float = -4.0
## Symmetric per-shot pitch jitter (+/- fraction around 1.0) to prevent machine-gun ear fatigue.
@export_range(0.0, 0.2, 0.005) var weapon_audio_pistol_pitch_jitter: float = 0.04
@export_range(0.0, 0.2, 0.005) var weapon_audio_rifle_pitch_jitter: float = 0.05
@export_range(0.0, 0.2, 0.005) var weapon_audio_volley_pitch_jitter: float = 0.035
@export_range(0.0, 0.2, 0.005) var weapon_audio_switch_pitch_jitter: float = 0.03
## Gain trim (dB) applied per already-active overlapping shot voice to preserve full-auto headroom.
@export_range(0.0, 6.0, 0.25) var weapon_audio_auto_voice_trim_db: float = 1.0
## Pre-allocated round-robin shot voice pool size (must hold >= 8 so 10/s rifle never cuts itself off).
@export_range(4, 32, 1) var weapon_audio_shot_pool_size: int = 8
@export_group("Combat Audio")
## Playback volume (dB) for the parry clang on `Events.parry_succeeded`.
@export_range(-40.0, 6.0, 0.5) var combat_audio_parry_clang_db: float = -1.5
## Playback volume (dB) for the parryable attack cyan-tell chime.
@export_range(-40.0, 6.0, 0.5) var combat_audio_parry_chime_db: float = -3.0
## Playback volume (dB) for weakpoint hits (`hit_landed` with `is_weakpoint = true`).
@export_range(-40.0, 6.0, 0.5) var combat_audio_weakpoint_hit_db: float = -2.0
## Extra dB boost added to weakpoint hits fired during Rage (`is_rage_shot = true`).
@export_range(0.0, 6.0, 0.25) var combat_audio_rage_weakpoint_boost_db: float = 1.5
## Playback volume (dB) for non-weakpoint body hits (`damage > 0`).
@export_range(-40.0, 6.0, 0.5) var combat_audio_body_hit_db: float = -7.0
## Minimum real-time seconds between weakpoint hit triggers (coalesces rapid Volley pellets).
@export_range(0.0, 0.5, 0.005) var combat_audio_weakpoint_cooldown_s: float = 0.055
## Minimum real-time seconds between body hit triggers (coalesces rapid Volley pellets).
@export_range(0.0, 0.5, 0.005) var combat_audio_body_hit_cooldown_s: float = 0.055
## Random pitch variation (±fraction) applied to combat audio cues so chains never sound robotic.
@export_range(0.0, 0.25, 0.005) var combat_audio_pitch_jitter: float = 0.045
@export_group("Rage")
@export_range(1.0, 1000.0, 1.0) var rage_max: float = 100.0
## Meter gained per point of weakpoint damage actually dealt by the gun (D-002).
@export_range(0.0, 1.0, 0.01) var rage_gain_per_weakpoint_damage: float = 0.1
@export_range(0.0, 100.0, 0.5) var rage_gain_parry: float = 8.0
## D-008 (a): extra Rage when the killing hit is a weakpoint hit, on top of the damage rule.
@export_range(0.0, 100.0, 0.5) var rage_gain_weakpoint_kill: float = 4.0
## D-008 (a): meter value on entering (or retrying) the Windmill Basin, where Rage unlocks.
@export_range(0.0, 100.0, 1.0) var rage_unlock_arena_start: float = 50.0
@export_range(0.0, 60.0, 0.5) var rage_drain_delay_s: float = 6.0
@export_range(0.0, 100.0, 0.5) var rage_drain_per_s: float = 5.0
@export_range(0.0, 100.0, 1.0) var rage_drain_floor: float = 50.0
@export_range(0.5, 60.0, 0.5) var rage_duration_s: float = 8.0
## `Events.rage_ending` goes out this many seconds before Rage runs out.
@export_range(0.0, 10.0, 0.1) var rage_end_warning_s: float = 2.0
## Level of the Rage ending warning on the SFX bus (DESIGN → Rage audio: the Rage cue, pitched down).
@export_range(-24.0, 12.0, 0.5) var rage_audio_db: float = 4.0
## Pitch of the Rage ending warning: the existing Rage cue played lower.
@export_range(0.3, 1.0, 0.05) var rage_audio_warning_pitch: float = 0.7
## Total damage of the Rage shot before the weakpoint multiplier, split across its rounds/pellets (D-002).
@export_range(1.0, 2000.0, 1.0) var rage_shot_damage: float = 200.0
## Second Round (D-005): damage of the bonus Rage shot (weakpoints scale by `weakpoint_multiplier`: 100 -> 250).
@export_range(1.0, 2000.0, 1.0) var skill_second_round_damage: float = 100.0
## Embers (D-005): weakpoint kills inside one Rage needed ...
@export_range(1, 20, 1) var skill_embers_kills: int = 3
## ... for the meter to restart here instead of 0 when that Rage ends.
@export_range(0.0, 100.0, 1.0) var skill_embers_restart: float = 30.0
## Stagger duration (seconds) applied to any enemy hit by a Rage shot.
@export_range(0.0, 10.0, 0.05) var rage_shot_stagger_s: float = 1.0
## Maximum distinct enemies pierced along one line by the Pistol Rage shot (200 each, 500 on weakpoint).
@export_range(1, 16, 1) var rage_pistol_pierce_count: int = 3
## Number of rounds fired by the Assault Rifle Rage burst (`rage_shot_damage / rounds` each = 20).
@export_range(1, 64, 1) var rage_rifle_burst_rounds: int = 10
## Total duration (seconds) over which the Assault Rifle Rage burst fires all its rounds.
@export_range(0.0, 5.0, 0.01) var rage_rifle_burst_duration_s: float = 0.3
## Tight spread (degrees) for tracking-friendly Assault Rifle Rage burst rounds.
@export_range(0.0, 45.0, 0.05) var rage_rifle_spread_deg: float = 0.5
## Number of pellets fired by the Volley Rage shot (`rage_shot_damage / pellets` each = 12.5).
@export_range(1, 64, 1) var rage_volley_pellets: int = 16
## Wider cone half-angle (degrees) for the Volley Rage shot (wider than `volley_spread_deg` 4.2).
@export_range(0.0, 45.0, 0.1) var rage_volley_spread_deg: float = 11.0
@export_range(1.0, 30.0, 0.5) var rage_dash_distance_m: float = 7.0
@export_range(0.05, 1.0, 0.01) var rage_dash_time_s: float = 0.15
## From the start of one dash to the next.
@export_range(0.0, 10.0, 0.05) var rage_dash_cooldown_s: float = 0.5
## Horizontal speed kept when the dash ends.
@export_range(0.0, 50.0, 0.5) var rage_dash_exit_speed_mps: float = 16.0
@export_range(1.0, 50.0, 0.5) var rage_burst_radius_m: float = 8.0
@export_range(0.0, 1000.0, 1.0) var rage_burst_damage: float = 40.0
@export_range(0.0, 10.0, 0.1) var rage_burst_stagger_s: float = 1.5
## `force` of the `Events.explosion` the Burst emits.
@export_range(0.0, 100.0, 0.5) var rage_burst_knockback_mps: float = 18.0
## D-005 Slow Burn: replaces `rage_drain_delay_s`.
@export_range(0.0, 60.0, 0.5) var skill_slow_burn_drain_delay_s: float = 10.0
## D-005 Riposte: replaces `rage_gain_parry`.
@export_range(0.0, 100.0, 0.5) var skill_riposte_parry_gain: float = 12.0
## D-005 Aftershock: replaces `rage_burst_radius_m`.
@export_range(1.0, 50.0, 0.5) var skill_aftershock_burst_radius_m: float = 10.0
## D-005 Aftershock: replaces `herald_burst_snap_s` for the Burst.
@export_range(0.5, 10.0, 0.1) var skill_aftershock_cable_snap_s: float = 6.0

@export_group("Grapple FX")
## Peak intensity (0..1.5) of comic radial speed lines while grappling, scaled by `impact_feel_intensity`.
@export_range(0.0, 1.5, 0.05) var grapple_fx_speedline_intensity: float = 1.0
## Extra inward surge burst (0..1.5) fired on `Events.grapple_started`, scaled by `impact_feel_intensity`.
@export_range(0.0, 1.5, 0.05) var grapple_fx_launch_burst: float = 0.85
## Normalized elliptical radius around center screen kept 100% clear so aiming is unobstructed.
@export_range(0.45, 0.90, 0.01) var grapple_fx_safe_radius: float = 0.62
## Stepped comic animation cadence (Hz) for speed-line snap (Spider-Verse feel).
@export_range(1.0, 60.0, 1.0) var grapple_fx_cadence_hz: float = 18.0
## Outward radial streak scroll rate while grappling.
@export_range(0.5, 16.0, 0.1) var grapple_fx_scroll_speed: float = 4.2
## Comic ink (#141012) wedge opacity strength (0..1).
@export_range(0.0, 1.0, 0.01) var grapple_fx_ink_strength: float = 0.90
## Reserved grapple acid-green (#9dff4a) kinetic streak strength (0..1).
@export_range(0.0, 1.0, 0.01) var grapple_fx_accent_strength: float = 0.88
## Seconds for speed lines and FOV kick to snap in on `Events.grapple_started`.
@export_range(0.01, 0.5, 0.01) var grapple_fx_fade_in_s: float = 0.05
## Seconds for the initial launch burst kick to settle into sustained flight lines.
@export_range(0.02, 0.5, 0.01) var grapple_fx_launch_burst_decay_s: float = 0.16
## Seconds for speed lines, burst, and FOV kick to clear completely on `Events.grapple_ended` (must stay <= 0.2 s).
@export_range(0.02, 0.2, 0.01) var grapple_fx_fade_out_s: float = 0.16
## Outward vertical FOV kick in degrees during grapple (`68 -> 74` deg per #103), scaled by `impact_feel_intensity`.
@export_range(0.0, 15.0, 0.5) var grapple_fx_fov_kick_deg: float = 6.0
## Launch clank + whoosh SFX playback gain (dB).
@export_range(-40.0, 6.0, 0.5) var grapple_fx_launch_volume_db: float = -3.0
## Sustained flight air-rush / cable-whir loop gain (dB).
@export_range(-40.0, 6.0, 0.5) var grapple_fx_loop_volume_db: float = -10.0
## Arrival detach snap + air-brake whoosh SFX playback gain (dB).
@export_range(-40.0, 6.0, 0.5) var grapple_fx_arrival_volume_db: float = -4.0
@export_group("Explosion VFX")
## Maximum simultaneous pooled comic explosion slots.
@export_range(2, 32, 1) var explosion_vfx_pool_size: int = 8
## Total visual duration (seconds) of the comic fireball + debris (must stay <= 0.8 s).
@export_range(0.2, 0.8, 0.02) var explosion_vfx_duration_s: float = 0.72
## Duration (seconds) of the expanding comic shock ring.
@export_range(0.1, 0.7, 0.02) var explosion_vfx_shockring_s: float = 0.38
## Duration (seconds) of the frame-0 comic starburst flash.
@export_range(0.03, 0.3, 0.01) var explosion_vfx_flash_s: float = 0.11
## Duration (seconds) of the warm blast OmniLight3D flash.
@export_range(0.05, 0.5, 0.01) var explosion_vfx_light_s: float = 0.22
## Number of chunky 3D ink-outlined debris shards launched per blast (halved in low_quality).
@export_range(2, 24, 1) var explosion_vfx_debris_count: int = 12
## Number of velocity-stretched comic ember needles launched per blast (halved in low_quality).
@export_range(4, 32, 1) var explosion_vfx_ember_count: int = 16
## Gravity (m/s^2) pulling flying explosion debris chunks back toward the floor.
@export_range(5.0, 50.0, 0.5) var explosion_vfx_debris_gravity_mps2: float = 22.0
## Volume (dB) of the spatialized satchel blast sound effect.
@export_range(-24.0, 6.0, 0.5) var explosion_sfx_volume_db: float = -1.5
@export_group("Combat Music")
## Hard crossfade duration ceiling (seconds); every layer fade is clamped to <= this value (max 1.0 s).
@export_range(0.05, 1.0, 0.05) var music_max_crossfade_s: float = 1.0
## Crossfade duration (seconds) when entering an arena fight (ambience -> Wave 1).
@export_range(0.05, 1.0, 0.05) var music_combat_enter_fade_s: float = 0.35
## Crossfade duration (seconds) when adding a new combat wave layer.
@export_range(0.05, 1.0, 0.05) var music_wave_add_fade_s: float = 0.60
## Crossfade duration (seconds) when returning to ambience on arena clear.
@export_range(0.05, 1.0, 0.05) var music_arena_clear_fade_s: float = 0.90
## Crossfade duration (seconds) when the Rage peak layer surges in.
@export_range(0.05, 1.0, 0.05) var music_rage_enter_fade_s: float = 0.18
## Crossfade duration (seconds) when the Rage peak layer drops back out.
@export_range(0.05, 1.0, 0.05) var music_rage_exit_fade_s: float = 0.45
## Nominal trim (dB) for the sparse traversal ambience layer.
@export_range(-24.0, 0.0, 0.5) var music_ambience_db: float = -6.0
## Nominal trim (dB) for each active combat wave layer.
@export_range(-24.0, 0.0, 0.5) var music_wave_layer_db: float = -3.0
## Nominal trim (dB) for the Rage peak layer.
@export_range(-24.0, 3.0, 0.5) var music_rage_peak_db: float = 0.0
## Trim (dB) of every final boss music layer (`BossMusic`).
@export_range(-24.0, 3.0, 0.5) var music_boss_db: float = -3.0
## Bar length (seconds) of NEFER's boss tracks (128 BPM, 4/4). Stand-ins use the arena loop's tempo.
@export_range(0.5, 4.0, 0.005) var music_boss_bar_s: float = 1.875
## Fade in (seconds) of the horn when the boss fight starts.
@export_range(0.1, 4.0, 0.05) var music_boss_intro_fade_s: float = 1.0
## Short boss crossfade (seconds): the windows, Phase 3, the finisher and checkpoint restarts.
@export_range(0.05, 2.0, 0.05) var music_boss_fade_s: float = 0.5
## Level (dB, relative) of the horn left hanging in the window after Phase 1.
@export_range(-24.0, 0.0, 0.5) var music_boss_window_horn_db: float = -3.0
## Duck (dB, relative) of Phase 2 before it fades out over its window.
@export_range(-24.0, 0.0, 0.5) var music_boss_duck_db: float = -9.0
## True silence (seconds) between the killing hit and the end drone.
@export_range(0.0, 5.0, 0.1) var music_boss_silence_s: float = 1.5
## Fade in (seconds) of the end drone.
@export_range(0.1, 10.0, 0.1) var music_boss_end_fade_s: float = 4.0
@export_group("Damage Numbers")
## Master toggle for floating damage numbers (for the options menu).
@export var damage_numbers_enabled: bool = true
## Global scale multiplier for floating damage numbers (for the options menu).
@export_range(0.5, 2.5, 0.05) var damage_numbers_scale: float = 1.0
## Half-size of the square box around the screen centre that damage numbers never cover (1280x720 px).
@export_range(0.0, 200.0, 1.0) var damage_number_crosshair_clear_px: float = 40.0

@export_group("Grapple")
## Maximum distance from the camera to target a grapple point.
@export_range(2.0, 100.0, 0.5) var grapple_range_m: float = 25.0
## Minimum distance to avoid zero-length pulls when already standing on a point.
@export_range(0.0, 10.0, 0.1) var grapple_min_range_m: float = 1.5
## Maximum angle from the crosshair to target a grapple point with mouse/keyboard (half-angle).
@export_range(1.0, 45.0, 0.5) var grapple_aim_cone_deg: float = 12.0
## Maximum angle from the crosshair to target a grapple point on gamepad (half-angle, D-002).
@export_range(1.0, 45.0, 0.5) var grapple_aim_cone_gamepad_deg: float = 18.0
## Reference pull duration at `grapple_ref_distance_m`.
@export_range(0.05, 3.0, 0.05) var grapple_pull_time_s: float = 0.5
## Minimum pull duration for short grapples (D-002).
@export_range(0.05, 2.0, 0.05) var grapple_min_pull_time_s: float = 0.25
## Maximum pull duration for long grapples (D-002).
@export_range(0.1, 3.0, 0.05) var grapple_max_pull_time_s: float = 0.65
## Reference distance at which pull duration equals `grapple_pull_time_s`.
@export_range(1.0, 50.0, 0.5) var grapple_ref_distance_m: float = 15.0
## Peak upward lift of the grapple arc above the straight line between start and point.
@export_range(0.0, 10.0, 0.1) var grapple_arc_height_m: float = 1.6
## Distance at or above which full `grapple_arc_height_m` is applied; shorter pulls scale linearly.
@export_range(0.5, 25.0, 0.5) var grapple_arc_height_ref_distance_m: float = 8.0
## Arrival tangent ratio of the pull curve so exit velocity lands near ~14 m/s (D-002).
@export_range(0.1, 1.5, 0.05) var grapple_arrival_speed_ratio: float = 0.6
## Fraction of arrival velocity kept on `Player.launch()` when the pull finishes.
@export_range(0.1, 2.0, 0.05) var grapple_exit_speed_scale: float = 0.8
## An arrival never leaves you slower than this horizontally (#727; run speed is 10.5).
@export_range(0.0, 30.0, 0.5) var grapple_exit_speed_min_mps: float = 13.0
## Landing hop (D-009 a): a jump this soon after landing from a grapple or blast keeps all speed.
@export_range(0.0, 0.5, 0.01) var grapple_hop_window_s: float = 0.15
## Minimum upward hop speed on arrival so feet clear ledges cleanly (D-002).
@export_range(0.0, 15.0, 0.5) var grapple_exit_hop_mps: float = 4.0
## Minimum pull time before `jump` can release early (D-002).
@export_range(0.0, 1.0, 0.01) var grapple_early_release_min_s: float = 0.15
## Upward velocity boost added when releasing early with `jump` (D-002).
@export_range(0.0, 20.0, 0.5) var grapple_early_release_lift_mps: float = 5.0
## Global cooldown between different points (0.0 per D-002; tunable for balance).
@export_range(0.0, 5.0, 0.05) var grapple_cooldown_s: float = 0.0
## Seconds before the same grapple point can be targeted again after a pull (D-002).
@export_range(0.0, 10.0, 0.1) var grapple_same_point_cooldown_s: float = 2.0
## Most line-of-sight checks one target scan may make (hooks nearest the crosshair first).
@export_range(1, 32, 1) var grapple_los_checks_max: int = 8
## Hooks farther than this show as out of range without a line-of-sight check.
@export_range(5.0, 100.0, 0.5) var grapple_state_scan_range_m: float = 40.0
## Press buffer window so mid-air chaining fires on the first valid tick.
@export_range(0.0, 0.5, 0.01) var grapple_input_buffer_s: float = 0.12
## Ledge mantle (#728): how far up a snagged pull may lift the player to clear a lip.
@export_range(0.0, 3.0, 0.1) var grapple_mantle_max_up_m: float = 1.2
## Ledge mantle: how far forward, along the pull, the player is set down past the lip.
@export_range(0.1, 2.0, 0.1) var grapple_mantle_forward_m: float = 0.6
## Ledge mantle: share of the pull that must be done before a snag may mantle.
@export_range(0.0, 1.0, 0.05) var grapple_mantle_min_progress: float = 0.7
## Outward vertical FOV kick during a grapple pull.
@export_range(0.0, 20.0, 0.5) var grapple_fov_kick_deg: float = 6.0
## Seconds to ease camera FOV back to `player_fov_deg` after release.
@export_range(0.02, 2.0, 0.01) var grapple_fov_recover_s: float = 0.25
## Rope look (#731, visual only): seconds for the rope end to fly from the hand to the point.
@export_range(0.0, 0.5, 0.01) var grapple_rope_shoot_s: float = 0.06
## Seconds the ring burst lasts at the point when the rope arrives.
@export_range(0.0, 0.5, 0.01) var grapple_rope_latch_s: float = 0.08
## Seconds for the rope to come back to the hand on arrival, release or cut.
@export_range(0.0, 0.5, 0.01) var grapple_rope_retract_s: float = 0.08
## How much thinner the taut rope is at mid-pull, in percent.
@export_range(0.0, 50.0, 0.5) var grapple_rope_thin_pct: float = 4.0

@export_group("Satchel")
## Maximum satchels the player can carry (DESIGN.md, D-002).
@export_range(1, 20, 1) var satchel_max: int = 3
## Satchels carried at the start of a level (DESIGN.md, D-002).
@export_range(0, 20, 1) var satchel_start: int = 2
## Peak blast damage (D-002: 80; never weakpoint): full inside `satchel_core_radius_m`, then a straight
## line down to 0 at `satchel_radius_m`.
@export_range(0.0, 1000.0, 1.0) var satchel_damage: float = 80.0
## Blast radius in metres for damage, knockback and blast jumping (DESIGN.md).
@export_range(0.5, 30.0, 0.25) var satchel_radius_m: float = 5.0
## Inner blast radius (m) that takes the full `satchel_damage` (#1554: a charge in a Claw ring kills it).
@export_range(0.0, 30.0, 0.25) var satchel_core_radius_m: float = 3.0
## Target blast-jump apex (m) when detonating at the player's feet (~21.2 m/s at g=28).
@export_range(1.0, 25.0, 0.25) var satchel_blast_jump_m: float = 8.0
## Target blast-jump apex (m) at the outer edge of the blast radius (DESIGN.md, D-002).
@export_range(0.5, 20.0, 0.25) var satchel_blast_jump_edge_m: float = 3.0
## Inner radius (m) receiving full blast-jump launch speed before tapering toward the edge.
@export_range(0.0, 5.0, 0.05) var satchel_self_sweetspot_m: float = 0.75
## Minimum upward direction component when blasting at or below torso height for clean floor/wall pops.
@export_range(0.0, 1.0, 0.05) var satchel_upward_bias: float = 0.45
## Fraction of existing upward velocity kept when jump-boosting a blast jump.
@export_range(0.0, 1.0, 0.05) var satchel_jump_carry: float = 0.3
## Cap on vertical blast-jump velocity (m/s) so jump+blast stays inside arena ceilings.
@export_range(5.0, 50.0, 0.5) var satchel_max_vert_mps: float = 23.5
## Cap on horizontal velocity (m/s) after additive blast-jump boost.
@export_range(5.0, 60.0, 0.5) var satchel_max_horiz_mps: float = 26.0
## Knockback force emitted on `Events.explosion` and applied to physics bodies (~6 m fodder throw).
@export_range(0.0, 60.0, 0.5) var satchel_knockback_force: float = 19.5
## Stagger/downed duration (s) applied to fodder enemies surviving a satchel blast (DESIGN.md, D-002).
@export_range(0.0, 5.0, 0.1) var satchel_fodder_stagger_s: float = 1.0
## Cooldown (s) after detonation before the next satchel can be thrown (DESIGN.md, D-002).
@export_range(0.0, 5.0, 0.05) var satchel_throw_cooldown_s: float = 0.8
## Minimum arming time (s) after throw before a second press detonates (early presses buffer).
@export_range(0.0, 1.0, 0.01) var satchel_arm_time_s: float = 0.15
## Forward launch speed (m/s) of a thrown satchel charge.
@export_range(1.0, 60.0, 0.5) var satchel_throw_speed_mps: float = 18.0
## Gentle upward loft (m/s) added to level/upward throws so arcs clear waist cover cleanly.
@export_range(0.0, 15.0, 0.25) var satchel_throw_loft_mps: float = 2.0
## Gravity (m/s^2) acting on a thrown satchel in flight.
@export_range(1.0, 100.0, 0.5) var satchel_gravity_mps2: float = 22.0

@export_group("Traversal Ambience", "ambience_")
## Trim (dB) of the looping wind bed between arenas (#328).
@export_range(-30.0, 0.0, 0.5) var ambience_wind_db: float = -12.0
## Trim (dB) of the metal knock and debris skitter one-shots.
@export_range(-30.0, 0.0, 0.5) var ambience_oneshot_db: float = -6.0
## Trim (dB) of the distant wreck groan.
@export_range(-30.0, 0.0, 0.5) var ambience_groan_db: float = -5.0
## Fade to silence (s) on `Events.arena_started`.
@export_range(0.1, 5.0, 0.1) var ambience_fade_out_s: float = 1.5
## Fade back in (s) on `Events.arena_cleared`.
@export_range(0.1, 10.0, 0.1) var ambience_fade_in_s: float = 3.0
## Random wait (s, min..max) between loose sheet metal knocks.
@export var ambience_knock_interval_s: Vector2 = Vector2(5.0, 13.0)
## Random wait (s, min..max) between debris skitters.
@export var ambience_skitter_interval_s: Vector2 = Vector2(7.0, 18.0)
## Random wait (s, min..max) between wreck groans; never shorter than 25 s.
@export var ambience_groan_interval_s: Vector2 = Vector2(25.0, 40.0)
## Random wait (s, min..max) before the first groan of a level.
@export var ambience_groan_first_s: Vector2 = Vector2(6.0, 12.0)

@export_group("Jackal Claw Audio", "jackal_claw_audio_")
## Level (dB) of the chase snarl: quiet, it only says "something is coming" (#366).
@export_range(-40.0, 0.0, 0.5) var jackal_claw_audio_snarl_db: float = -13.0
## Level (dB) of the swipe wind-up: the loudest Claw sound.
@export_range(-24.0, 6.0, 0.5) var jackal_claw_audio_windup_db: float = 0.0
@export_range(-24.0, 6.0, 0.5) var jackal_claw_audio_swipe_db: float = -6.0
@export_range(-24.0, 6.0, 0.5) var jackal_claw_audio_hit_db: float = -2.0
@export_range(-24.0, 6.0, 0.5) var jackal_claw_audio_parried_db: float = -6.0
@export_range(-24.0, 6.0, 0.5) var jackal_claw_audio_pain_db: float = -8.0
@export_range(-24.0, 6.0, 0.5) var jackal_claw_audio_pain_weak_db: float = -3.0
@export_range(-24.0, 6.0, 0.5) var jackal_claw_audio_death_db: float = -3.0
## Snarls heard at once across the whole pack.
@export_range(0, 8, 1) var jackal_claw_audio_max_snarls: int = 3
## Random wait (s, min..max) between one Jackal's snarls.
@export var jackal_claw_audio_snarl_interval_s: Vector2 = Vector2(1.6, 4.5)
## Shortest gap (s) between one Jackal's yelps, so full-auto doesn't machine-gun them.
@export_range(0.0, 1.0, 0.01) var jackal_claw_audio_pain_gap_s: float = 0.22
## Fixed per-Jackal voice pitch spread (+/- fraction).
@export_range(0.0, 0.2, 0.005) var jackal_claw_audio_voice_spread: float = 0.07
## Random volume (+/- dB) added on every play.
@export_range(0.0, 6.0, 0.25) var jackal_claw_audio_volume_jitter_db: float = 1.5
## Distance (m) at which a Claw sound plays at its own level.
@export_range(1.0, 30.0, 0.5) var jackal_claw_audio_unit_size_m: float = 7.0
## Distance (m) past which a Claw is not heard.
@export_range(5.0, 80.0, 1.0) var jackal_claw_audio_max_distance_m: float = 36.0

@export_group("Jackal Pouncer Audio", "jackal_pouncer_audio_")
## Level (dB) of the circling hiss: a quiet bed (#383).
@export_range(-40.0, 0.0, 0.5) var jackal_pouncer_audio_idle_db: float = -14.0
## Level (dB) of the crouch whistle: the loudest tell, so the jump is heard coming.
@export_range(-24.0, 6.0, 0.5) var jackal_pouncer_audio_whistle_db: float = 0.0
@export_range(-24.0, 6.0, 0.5) var jackal_pouncer_audio_whoosh_db: float = -5.0
@export_range(-24.0, 6.0, 0.5) var jackal_pouncer_audio_landing_db: float = -4.0
@export_range(-24.0, 6.0, 0.5) var jackal_pouncer_audio_parried_db: float = -5.0
## Louder than every other Pouncer cue and than a normal hit.
@export_range(-24.0, 6.0, 0.5) var jackal_pouncer_audio_burst_db: float = 3.0
@export_range(-24.0, 6.0, 0.5) var jackal_pouncer_audio_death_db: float = -4.0
## Circling hisses heard at once across the pack; the nearest win.
@export_range(0, 8, 1) var jackal_pouncer_audio_max_idle_loops: int = 2
## Fixed per-Pouncer voice pitch spread (+/- fraction).
@export_range(0.0, 0.2, 0.005) var jackal_pouncer_audio_voice_spread: float = 0.06
## Random volume (+/- dB) added on every one-shot.
@export_range(0.0, 6.0, 0.25) var jackal_pouncer_audio_volume_jitter_db: float = 1.0
## Distance (m) at which a Pouncer sound plays at its own level.
@export_range(1.0, 30.0, 0.5) var jackal_pouncer_audio_unit_size_m: float = 7.0
## Distance (m) past which a Pouncer is not heard.
@export_range(5.0, 80.0, 1.0) var jackal_pouncer_audio_max_distance_m: float = 36.0

@export_group("Scrap Kite Audio", "scrap_kite_audio_")
## Level (dB) of the circling creak: a bed that still carries to 12 m below (#398).
@export_range(-40.0, 0.0, 0.5) var scrap_kite_audio_circle_db: float = -9.0
## Level (dB) of the winch ratchet: the loudest Kite tell, so the throw is heard coming.
@export_range(-24.0, 6.0, 0.5) var scrap_kite_audio_tell_db: float = 0.0
@export_range(-24.0, 6.0, 0.5) var scrap_kite_audio_throw_db: float = -4.0
@export_range(-24.0, 6.0, 0.5) var scrap_kite_audio_impact_db: float = -2.0
## Louder than the impact: the parried harpoon ringing the lift core.
@export_range(-24.0, 6.0, 0.5) var scrap_kite_audio_clang_db: float = 2.0
@export_range(-24.0, 6.0, 0.5) var scrap_kite_audio_core_break_db: float = -2.0
@export_range(-24.0, 6.0, 0.5) var scrap_kite_audio_crash_db: float = 0.0
## Crash of a Kite shot down by body damage (core intact): quieter than the core crash.
@export_range(-24.0, 6.0, 0.5) var scrap_kite_audio_crash_soft_db: float = -8.0
## Fixed per-Kite pitch spread (+/- fraction), so three Kites don't creak in unison.
@export_range(0.0, 0.2, 0.005) var scrap_kite_audio_voice_spread: float = 0.06
## Random pitch (+/- fraction) added on every one-shot.
@export_range(0.0, 0.2, 0.005) var scrap_kite_audio_pitch_jitter: float = 0.04
## Random volume (+/- dB) added on every one-shot.
@export_range(0.0, 6.0, 0.25) var scrap_kite_audio_volume_jitter_db: float = 1.0
## Distance (m) at which a Kite sound plays at its own level.
@export_range(1.0, 30.0, 0.5) var scrap_kite_audio_unit_size_m: float = 8.0
## Distance (m) past which a Kite is not heard (it flies 6-12 m up, so this is generous).
@export_range(5.0, 120.0, 1.0) var scrap_kite_audio_max_distance_m: float = 60.0

@export_group("Brute Audio", "brute_audio_")
## Level (dB) of the heavy presence loop (diesel idle, hydraulics, drum rattle): the Brute's bed (#413).
@export_range(-40.0, 6.0, 0.5) var brute_audio_presence_db: float = -4.0
## Level (dB) of the gatling's roaring fire loop.
@export_range(-24.0, 6.0, 0.5) var brute_audio_fire_db: float = 0.0
## Level (dB) of the gatling wind-down after the sweep.
@export_range(-24.0, 6.0, 0.5) var brute_audio_winddown_db: float = -2.0
## Level (dB) of the feed-drum shatter: the loudest Brute sound.
@export_range(-24.0, 6.0, 0.5) var brute_audio_shatter_db: float = 3.0
## Level (dB) of the stomp tell (a falling hydraulic groan): audible behind the player at 8 m (#475).
@export_range(-24.0, 9.0, 0.5) var brute_audio_stomp_tell_db: float = 2.0
## Level (dB) of the stomp landing (thud and crack).
@export_range(-24.0, 9.0, 0.5) var brute_audio_stomp_land_db: float = 4.0
## Level (dB) of the Charge wind-up (diesel gunned, hoof scrape).
@export_range(-24.0, 9.0, 0.5) var brute_audio_charge_windup_db: float = 2.0
## Level (dB) of the Charge run loop (diesel roar, grinding hooves).
@export_range(-24.0, 9.0, 0.5) var brute_audio_charge_run_db: float = 2.0
## Level (dB) of the wall crunch when a Charge ends against a wall.
@export_range(-24.0, 9.0, 0.5) var brute_audio_wall_hit_db: float = 5.0
## Level (dB) of the rear tank blast: the loudest Brute sound.
@export_range(-24.0, 9.0, 0.5) var brute_audio_tank_blast_db: float = 6.0
## Fixed per-Brute pitch spread (+/- fraction), so two Brutes don't beat in unison.
@export_range(0.0, 0.2, 0.005) var brute_audio_pitch_spread: float = 0.05
## Distance (m) at which a Brute sound plays at its own level: large, it is a heavy source.
@export_range(1.0, 40.0, 0.5) var brute_audio_unit_size_m: float = 14.0
## Distance (m) past which the Brute is not heard.
@export_range(10.0, 120.0, 1.0) var brute_audio_max_distance_m: float = 70.0

@export_group("Boss Ending", "boss_end_")
## Seconds of real-time silence after the Heart dies before Level 5 completes and THE END opens.
@export_range(0.5, 15.0, 0.1) var boss_end_silence_s: float = 4.0

@export_group("Boss Arm", "boss_arm_")
## Weakpoint multiplier on the joint while a parried jab has it exposed.
@export_range(1.0, 5.0, 0.1) var boss_arm_joint_exposed_multiplier: float = 1.5
## Seconds the joint stays exposed after a parried jab.
@export_range(0.5, 10.0, 0.1) var boss_arm_expose_s: float = 3.0
## Seconds the arm recoils after a parried jab.
@export_range(0.1, 3.0, 0.05) var boss_arm_recoil_s: float = 0.8
@export_range(0.05, 1.0, 0.05) var boss_arm_slam_strike_s: float = 0.2
@export_range(0.2, 10.0, 0.1) var boss_arm_slam_radius_m: float = 3.5
@export_range(1.0, 300.0, 1.0) var boss_arm_slam_damage: float = 40.0
@export_range(0.2, 4.0, 0.05) var boss_arm_sweep_swing_s: float = 1.2
@export_range(30.0, 270.0, 5.0) var boss_arm_sweep_arc_deg: float = 150.0
@export_range(0.2, 3.0, 0.05) var boss_arm_sweep_height_m: float = 1.1
@export_range(2.0, 30.0, 0.5) var boss_arm_sweep_reach_min_m: float = 4.0
@export_range(4.0, 40.0, 0.5) var boss_arm_sweep_reach_max_m: float = 14.0
@export_range(1.0, 300.0, 1.0) var boss_arm_sweep_damage: float = 30.0
@export_range(0.05, 1.0, 0.05) var boss_arm_jab_strike_s: float = 0.15
@export_range(1.0, 300.0, 1.0) var boss_arm_jab_damage: float = 35.0
@export_range(1.0, 20.0, 0.5) var boss_arm_jab_hit_radius_m: float = 3.0
## Seconds the torn-loose arm takes to fall and go still.
@export_range(0.2, 5.0, 0.1) var boss_arm_tear_fall_s: float = 1.5

@export_group("Final boss", "boss_")
## D-004 final boss (`BossController`, contract `boss`, #553). HP values are starting guesses for a balance pass:
## a pistol shot is ~20 (x2.5 on a weakpoint = ~50), so a joint is ~6 hits, a valve ~8, an anchor ~5, the iris ~12 (or one Rage shot).
## Damage window between phases (s): the stun where the next phase's weakpoints glow for free Rage.
@export_range(1.0, 10.0, 0.1) var boss_window_s: float = 4.0
## How long the core's iris stays open after the 4th cable is cut (s).
@export_range(1.0, 15.0, 0.1) var boss_iris_open_s: float = 6.0
@export_range(10.0, 5000.0, 10.0) var boss_joint_hp: float = 300.0
@export_range(10.0, 5000.0, 10.0) var boss_valve_hp: float = 400.0
## Seconds a broken Core Valve keeps the slag cleared in its 120 degree sector of the floor ring (DESIGN: 15 s).
@export_range(1.0, 60.0, 0.5) var boss_valve_slag_clear_s: float = 15.0
@export_range(10.0, 5000.0, 10.0) var boss_anchor_hp: float = 250.0
@export_range(10.0, 5000.0, 10.0) var boss_iris_hp: float = 500.0
## Height of the cable anchors at the ring girder (m); DESIGN says 16-17.
@export_range(10.0, 22.0, 0.5) var boss_anchor_height_m: float = 16.5
## Arm attack wind-ups (s): slam circle, sweep, cyan jab. Each is on a step of `TellLadder` (the jab and slam
## land half a `strike_s` after the wind-up).
@export_range(0.2, 3.0, 0.05) var boss_slam_tell_s: float = 1.1
@export_range(0.2, 3.0, 0.05) var boss_sweep_tell_s: float = 1.0
@export_range(0.2, 3.0, 0.05) var boss_jab_tell_s: float = 0.475
## Pause between one arm attack ending and the next starting (s).
@export_range(0.0, 6.0, 0.1) var boss_arm_gap_s: float = 1.5
## Seconds into Phase 1 after which a second arm may attack at once ("a second joins late").
@export_range(10.0, 120.0, 1.0) var boss_second_arm_after_s: float = 50.0
## Gap between core attacks in Phase 2 (plasma) and Phase 3 (breath, cable lash) (s).
@export_range(1.0, 15.0, 0.1) var boss_core_attack_gap_s: float = 5.0
@export_group("Boss Core", "boss_core_")
## Cyan core flash before the bolt leaves.
@export var boss_core_plasma_tell_s: float = 0.9
## Plasma bolt speed: slow and large.
@export var boss_core_plasma_speed_mps: float = 9.0
## Plasma orb radius.
@export var boss_core_plasma_radius_m: float = 0.8
## Plasma bolt damage when it lands.
@export var boss_core_plasma_damage: float = 30.0
## Parried bolt damage to a valve, before the x2.5 weakpoint multiplier.
@export var boss_core_plasma_reflect_damage: float = 100.0
## Iris snaps wide, roar and white glow, before the flame.
@export var boss_core_breath_tell_s: float = 1.0
## How long the flame cone burns.
@export var boss_core_breath_flame_s: float = 1.2
## Seconds between flame damage ticks.
@export var boss_core_breath_tick_s: float = 0.2
## Damage per flame tick to a being inside the cone.
@export var boss_core_breath_tick_damage: float = 8.0
## Flame cone length.
@export var boss_core_breath_range_m: float = 26.0
## Flame cone half angle.
@export var boss_core_breath_half_angle_deg: float = 20.0
## Distance from the core at which the dropped petals lie.
@export var boss_core_petal_ring_radius_m: float = 9.0
## How long the petals take to fall to the floor ring.
@export var boss_core_petal_fall_s: float = 0.8
## How fast the core rises or lowers to a new hang height.
@export var boss_core_hang_speed_mps: float = 4.0
## How fast the core turns its iris toward the player.
@export var boss_core_turn_deg_s: float = 80.0

@export_group("Boss Swing", "boss_swing_")
## Phase 3 seconds before the first pendulum swing, then between a swing ending and the next tell.
## The tell itself is `boss_cable_groan_s`.
@export var boss_swing_first_s: float = 4.0
@export var boss_swing_gap_s: float = 9.0
## One swing: wind back, sweep out across the hall, come home (s).
@export var boss_swing_s: float = 3.5
## How far out the core swings, in metres, with 0, 1, 2 and 3 cables cut.
@export var boss_swing_arc_m: Array[float] = [14.0, 10.0, 6.0, 1.5]
## Height of the core's base above the floor at the bottom of the arc: head height.
@export var boss_swing_head_height_m: float = 1.7
## The swinging hull hits this close (horizontally) to its axis, and this far up from its base: a
## player above that (grapple, satchel) clears it.
@export var boss_swing_hit_radius_m: float = 3.5
@export var boss_swing_hit_height_m: float = 3.5
@export var boss_swing_damage: float = 30.0
@export var boss_swing_knockback_mps: float = 10.0
## How fast a cancelled swing (a cable cut under it) brings the core back to its hang position.
@export var boss_swing_return_mps: float = 14.0

@export_group("Boss Cable", "boss_cable_")
## Rigid cylinder segments per cable.
@export_range(4, 20, 1) var boss_cable_segments: int = 10
## Visual thickness of a cable (m).
@export_range(0.1, 1.0, 0.05) var boss_cable_thickness_m: float = 0.32
## Default drop from the anchor to the core when the controller sets no core point (m).
@export_range(4.0, 30.0, 0.5) var boss_cable_hang_m: float = 14.0
## The groan and tightening before a pendulum swing.
@export_range(0.3, 4.0, 0.1) var boss_cable_groan_s: float = 1.2
## How far a taut cable's segments shake sideways (m).
@export_range(0.0, 0.5, 0.01) var boss_cable_taut_shake_m: float = 0.06
## Cyan flash on the cable tip before a lash (D-004: 0.5 s).
@export_range(0.1, 2.0, 0.05) var boss_cable_lash_tell_s: float = 0.5
## Time to swing the tip out to the floor, then to whip across it.
@export_range(0.05, 1.5, 0.05) var boss_cable_lash_swing_s: float = 0.3
@export_range(0.05, 1.5, 0.05) var boss_cable_lash_whip_s: float = 0.35
## Half-length of the whip's path across the floor, through the player (m).
@export_range(2.0, 20.0, 0.5) var boss_cable_lash_reach_m: float = 7.0
## The whip hits a player this close (horizontally) to the tip (m).
@export_range(0.5, 5.0, 0.1) var boss_cable_lash_hit_radius_m: float = 1.8
@export_range(0.0, 100.0, 1.0) var boss_cable_lash_damage: float = 22.0
## Time the tip lies on the floor after a lash before it is hauled back up.
@export_range(0.1, 3.0, 0.1) var boss_cable_lash_recover_s: float = 0.8
## A parried lash severs the last segment and hits the anchor for this much (not multiplied).
@export_range(0.0, 1000.0, 5.0) var boss_cable_parry_anchor_damage: float = 120.0
## The core staggers this long when an anchor is destroyed (the controller applies it).
@export_range(0.1, 5.0, 0.1) var boss_cable_cut_stagger_s: float = 1.5
## Time for a cut cable to fall and lie slack on the floor.
@export_range(0.2, 3.0, 0.1) var boss_cable_fall_s: float = 0.9
## A player whose feet are this far above the floor clears the whip (jump over it).
@export_range(0.2, 3.0, 0.1) var boss_cable_lash_clear_height_m: float = 1.0

@export_group("Herald Audio", "herald_audio_")
## Level (dB) of the stilt-hiss + feedback-hum presence loop (#474).
@export_range(-40.0, 6.0, 0.5) var herald_audio_presence_db: float = -4.0
## Level (dB) of the cable snap (attach, removed, burst).
@export_range(-24.0, 6.0, 0.5) var herald_audio_cable_db: float = -1.0
## Level (dB) of the rising feedback howl during the blast tell.
@export_range(-24.0, 6.0, 0.5) var herald_audio_tell_db: float = 0.0
## Level (dB) of the horn blast.
@export_range(-24.0, 6.0, 0.5) var herald_audio_blast_db: float = 3.0
## Level (dB) of the blown-speaker shriek when the crown breaks.
@export_range(-24.0, 6.0, 0.5) var herald_audio_crown_db: float = 3.0
## Fixed per-Herald pitch spread (+/- fraction).
@export_range(0.0, 0.2, 0.005) var herald_audio_pitch_spread: float = 0.03
## Distance (m) at which a Herald sound plays at its own level.
@export_range(1.0, 40.0, 0.5) var herald_audio_unit_size_m: float = 14.0
## Distance (m) past which the Herald is not heard.
@export_range(10.0, 120.0, 1.0) var herald_audio_max_distance_m: float = 70.0

## Player movement sounds (#607): footsteps, jump clank, landing thump.
## Distance (m) travelled on the ground per footstep.
@export_range(1.0, 8.0, 0.1) var player_footstep_stride_m: float = 3.2
## Peak level (dB) of a footstep; quiet so gunfire stays on top.
@export_range(-40.0, 0.0, 0.5) var player_footstep_db: float = -18.0
## Ground speed (m/s) under which no steps play.
@export_range(0.0, 5.0, 0.1) var player_footstep_min_speed_mps: float = 1.0
## Level (dB) of the jump take-off clank.
@export_range(-40.0, 0.0, 0.5) var player_footstep_jump_db: float = -14.0
## Fall speed (m/s) under which a landing makes no sound.
@export_range(0.0, 10.0, 0.1) var player_footstep_land_min_mps: float = 4.0
## Fall speed (m/s) at and above which a landing is at full level (a blast jump).
@export_range(5.0, 40.0, 0.5) var player_footstep_land_max_mps: float = 14.0
## Landing level (dB) just over the minimum fall speed.
@export_range(-40.0, 0.0, 0.5) var player_footstep_land_soft_db: float = -22.0
## Landing level (dB) at the full fall speed.
@export_range(-40.0, 6.0, 0.5) var player_footstep_land_hard_db: float = -6.0

@export_group("Bad Ideas")
## Red Ink Everywhere: extra red particles per enemy kill.
@export_range(4, 200, 1) var bad_idea_red_ink_particles: int = 48
## Red Ink Everywhere: extra red floor/wall decals per kill (ray-cast, skipped when nothing is hit).
@export_range(0, 12, 1) var bad_idea_red_ink_decals: int = 6
## Seconds the Looks effects (red ink decals, scrap chips) stay before they are freed.
@export_range(0.5, 60.0, 0.5) var bad_idea_look_life_s: float = 8.0
## Pinata Dead: scrap chips per enemy kill (visual only).
@export_range(4, 200, 1) var bad_idea_pinata_chips: int = 40
## Ink Only: grey value where paper turns to ink (higher = more black).
@export_range(0.1, 0.9, 0.01) var bad_idea_ink_threshold: float = 0.46
@export_group("Fun layer", "fun_layer_")
## Distance (m) from the player inside which an unfound Remnant pulses (#653).
@export_range(1.0, 30.0, 0.5) var fun_layer_remnant_pulse_range_m: float = 6.0
## Remnant pulses per second.
@export_range(0.1, 5.0, 0.1) var fun_layer_remnant_pulse_hz: float = 0.9
## Extra size of a Remnant at the top of its pulse (fraction).
@export_range(0.0, 1.0, 0.01) var fun_layer_remnant_pulse_scale: float = 0.18
## Strength of the bone-white glow at the top of the pulse.
@export_range(0.0, 1.0, 0.01) var fun_layer_remnant_pulse_glow: float = 0.18
## How see-through an already found Remnant is (0 solid, 1 invisible).
@export_range(0.0, 1.0, 0.01) var fun_layer_remnant_ghost_transparency: float = 0.82
## Skill tree, Marksman forks (#530, D-005 proposal A §3).
## Deadeye: pistol weakpoint hits in a row that load the piercing shot.
@export_range(1, 10, 1) var skill_deadeye_streak_needed: int = 3
## Deadeye: enemies the loaded shot pierces (at normal damage).
@export_range(1, 16, 1) var skill_deadeye_pierce_count: int = 3
## Domino: radius (m) around a fodder weakpoint kill in which other fodder are staggered.
@export_range(0.5, 10.0, 0.1) var skill_domino_radius_m: float = 3.0
## Domino: stagger time (s) given to those fodder.
@export_range(0.1, 3.0, 0.05) var skill_domino_stagger_s: float = 0.6

## Skill tree, Skyline movement nodes (#531, D-005 proposal A §3).
## Hang Time: seconds a weakpoint hit in the air holds your fall (once per jump or grapple).
@export_range(0.05, 2.0, 0.05) var skill_hang_time_s: float = 0.25
## Quick Winch: seconds the same grapple point stays locked instead of `grapple_same_point_cooldown_s`.
@export_range(0.0, 10.0, 0.1) var skill_quick_winch_relock_s: float = 0.8
## Wind Loader: stowed reload time (s) while flying off a grapple or blast.
@export_range(0.1, 10.0, 0.1) var skill_wind_loader_reload_s: float = 0.8
## Return Charge and the parry satchel drop share this limit (s) between satchel refunds.
@export_range(1.0, 120.0, 1.0) var skill_return_charge_limit_s: float = 15.0

## Skill tree, Skyline forks (#532, D-005 proposal A §3).
## Comet: radius (m) around a grapple/blast landing in which fodder are knocked down.
@export_range(0.5, 12.0, 0.1) var skill_comet_radius_m: float = 4.0
## Comet: knockdown (stagger) time (s) given to that fodder. No damage.
@export_range(0.1, 3.0, 0.05) var skill_comet_knockdown_s: float = 0.8
## Comet: seconds before it can trigger again.
@export_range(0.5, 30.0, 0.5) var skill_comet_cooldown_s: float = 4.0
## Hawk: volley full-damage range (m) while airborne from a grapple or blast (normally `volley_falloff_start_m`).
@export_range(0.0, 30.0, 0.5) var skill_hawk_volley_range_m: float = 9.5
@export_group("Fun layer", "fun_")
## Hits a marked prop (crate, drum, lamp, jar, junk) takes to break. Any blast breaks it at once.
@export_range(1, 10, 1) var fun_marked_hits: int = 1
## Hits an arena cover crate takes to break. One blast breaks it.
@export_range(1, 10, 1) var fun_cover_hits: int = 2
## A blast breaks a prop whose origin is within the blast radius plus this much.
@export_range(0.0, 3.0, 0.1) var fun_blast_reach_m: float = 0.6
## A crate or jar drops small health instead of ammo while the player has less than this.
@export_range(1.0, 200.0, 1.0) var fun_drop_health_below_hp: float = 50.0
## A drop is collected from this far (its pickup area is widened to it), so nobody sweeps for loot.
@export_range(0.5, 10.0, 0.5) var fun_drop_collect_m: float = 3.0
## Most ammo drops cover crates give per arena.
@export_range(0, 10, 1) var fun_arena_cover_drop_cap: int = 2
## Radius (m) of the fire (drum) or ink (lamp) burst. It hurts enemies only.
@export_range(0.5, 10.0, 0.1) var fun_burst_radius_m: float = 3.5
## Damage the burst deals to each enemy in its radius.
@export_range(0.0, 500.0, 1.0) var fun_burst_damage: float = 60.0
## Debris pieces thrown per break (planks, bone chips, ink flecks).
@export_range(0, 40, 1) var fun_debris_count: int = 12
## Seconds debris and burst puffs last.
@export_range(0.2, 5.0, 0.1) var fun_debris_life_s: float = 1.4
@export_group("Secret kit", "secret_kit_")
## Seconds the pocket door takes to slide open.
@export_range(0.1, 5.0, 0.1) var secret_kit_door_open_s: float = 0.7
## A satchel blast opens a vent plate when it goes off within its radius plus this many metres of the plate.
@export_range(0.0, 5.0, 0.1) var secret_kit_vent_reach_m: float = 1.5
## Hit points of a padlock weakpoint (it never dies; the first weakpoint hit opens the pocket).
@export_range(1.0, 100000.0, 1.0) var secret_kit_padlock_health: float = 100000.0
## Pocket size: width, height, depth in metres (walk-in alcove, inside volume).
@export var secret_kit_pocket_size: Vector3 = Vector3(2.6, 2.6, 3.0)
@export_group("Boss title card", "boss_title_card_")
## Seconds the final boss's comic title card stays up after `boss_started`.
@export_range(0.5, 5.0, 0.1) var boss_title_card_s: float = 2.0
## Seconds the one-line goal stays under the pips at the start of each boss stage.
@export_range(1.0, 15.0, 0.5) var boss_goal_line_s: float = 6.0

@export_group("Codex", "codex_")
## #1953: an unmet enemy in view within this range is introduced.
@export_range(5.0, 80.0, 1.0) var codex_intro_range_m: float = 25.0
## Buttons close the introduction only after this long.
@export_range(0.0, 2.0, 0.1) var codex_intro_close_delay_s: float = 0.5
## Fight time between two introductions.
@export_range(0.0, 10.0, 0.5) var codex_intro_gap_s: float = 2.0
