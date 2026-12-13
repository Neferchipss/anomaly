extends Node
## Global event bus autoload (`Events`).
## Lanes emit and listen here per contract `event-bus` (#5); never reach into another lane's nodes.

@warning_ignore("unused_signal")
signal player_damaged(amount: float, health_left: float, source: Node)
@warning_ignore("unused_signal")
signal player_died()
@warning_ignore("unused_signal")
signal player_health_changed(health: float, max_health: float)
## Contract `restart`: the death screen asks, `Player/Health` answers once the player is back.
@warning_ignore("unused_signal")
signal restart_requested()
@warning_ignore("unused_signal")
signal player_respawned()

## `mode` uses StringName values: `&"pistol"`, `&"rifle"`, `&"volley"`.
@warning_ignore("unused_signal")
signal weapon_fired(mode: StringName, origin: Vector3, direction: Vector3)
## A Rage shot left the gun (#740), sent next to `weapon_fired`. `mode` is the index of the mode in the gun's `modes`.
@warning_ignore("unused_signal")
signal rage_shot_fired(mode: int)
## The loaded Rage shot was used (sent with `rage_shot_fired`).
@warning_ignore("unused_signal")
signal rage_shot_spent()
## This activation's Rage Burst was used.
@warning_ignore("unused_signal")
signal rage_burst_spent()
@warning_ignore("unused_signal")
signal weapon_mode_changed(mode: StringName)
## `reserve` of `-1` means infinite reserve ammo.
@warning_ignore("unused_signal")
signal ammo_changed(mode: StringName, in_mag: int, reserve: int)
## A reload began; it ends with `reload_finished` after `seconds`, or `reload_cancelled` (mode switch, volley shot).
## `mode` is a StringName like the other weapon signals.
@warning_ignore("unused_signal")
signal reload_started(mode: StringName, seconds: float)
@warning_ignore("unused_signal")
signal reload_finished(mode: StringName)
@warning_ignore("unused_signal")
signal reload_cancelled(mode: StringName)

## Emitted once per pellet; damage numbers merge per target.
@warning_ignore("unused_signal")
signal hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
)
@warning_ignore("unused_signal")
signal enemy_killed(enemy: Node, by_weakpoint: bool)

@warning_ignore("unused_signal")
signal arena_started(arena_id: StringName)
@warning_ignore("unused_signal")
signal arena_cleared(arena_id: StringName)
@warning_ignore("unused_signal")
signal wave_started(arena_id: StringName, wave: int)
## Emitted by the level's exit trigger. `level_id` is `&"level_1"` ... `&"level_5"`.
@warning_ignore("unused_signal")
signal level_completed(level_id: StringName, time_sec: float)

## M2 Rage signals (declared upfront per contract `event-bus`).
@warning_ignore("unused_signal")
signal rage_changed(value: float)
@warning_ignore("unused_signal")
signal rage_activated()
## Once per activation, `Tune.data.rage_end_warning_s` before Rage runs out (#1172).
@warning_ignore("unused_signal")
signal rage_ending()
## Same moment as `rage_ending`, for the HUD flash and the tick cue (#741).
@warning_ignore("unused_signal")
signal rage_ending_soon()
@warning_ignore("unused_signal")
signal rage_ended()
@warning_ignore("unused_signal")
signal rage_burst(position: Vector3, radius: float)

## M2 ability & pickup signals (declared upfront per contract `event-bus`, #96).
@warning_ignore("unused_signal")
signal grapple_target_changed(point: Node3D)
@warning_ignore("unused_signal")
signal grapple_started(point: Node3D)
@warning_ignore("unused_signal")
signal grapple_ended()
@warning_ignore("unused_signal")
signal player_landed(cause: StringName, position: Vector3, air_time_s: float)
@warning_ignore("unused_signal")
signal satchels_changed(count: int)
@warning_ignore("unused_signal")
signal parry_succeeded(attacker: Node)
## The same parry, timed within `parry_perfect_window_s`; `parry_succeeded` still fires after it.
@warning_ignore("unused_signal")
signal parry_perfect(attacker: Node)
@warning_ignore("unused_signal")
signal explosion(origin: Vector3, radius: float, force: float, source: Node)
## `kind` uses StringName values: `&"health"`, `&"ammo_rifle"`, `&"ammo_volley"`, `&"satchel"`.
@warning_ignore("unused_signal")
signal pickup_collected(kind: StringName, amount: float)
## Contract `tool-unlocks`: `&"grapple"`, `&"volley"` or `&"satchel"`, once per tool.
@warning_ignore("unused_signal")
signal tool_unlocked(tool: StringName)

## D-006 Ledger signals (#627). `kind` is `&"salvage"`, `&"remnant"`, `&"secret"` or `&"contraband"`.
@warning_ignore("unused_signal")
signal ledger_item_found(level_id: StringName, kind: StringName, item_id: StringName)
## `mark` is `&"salvage"`, `&"remnants"` or `&"secret"`. Fires once per Mark per save.
@warning_ignore("unused_signal")
signal ledger_mark_completed(level_id: StringName, mark: StringName)
## A level's first Mark: the one that pays the skill point. Fires once per level per save.
@warning_ignore("unused_signal")
signal ledger_first_mark(level_id: StringName, mark: StringName)

## Contract `boss` (#553): the D-004 final boss. `weakpoints_per_phase` is [4, 3, 4]; the iris finisher is not counted.
@warning_ignore("unused_signal")
signal boss_started(weakpoints_per_phase: Array[int])
## 1 Strip, 2 Climb, 3 Cut, 4 defeated.
@warning_ignore("unused_signal")
signal boss_phase_changed(phase: int)
## `part_id`: arm_0..arm_3, valve_0..valve_2, anchor_0..anchor_3 or iris (StringNames).
@warning_ignore("unused_signal")
signal boss_weakpoint_destroyed(part_id: StringName, remaining_in_phase: int)
## The damage window between phases, in seconds.
@warning_ignore("unused_signal")
signal boss_window(seconds: float)
@warning_ignore("unused_signal")
signal boss_defeated()
## Contract `skills` (#5): the D-005 skill tree, emitted by the `Skills` autoload.
## Points earned or spent changed.
@warning_ignore("unused_signal")
signal skill_points_changed(earned: int, free: int)
## Any buy, refund or restore.
@warning_ignore("unused_signal")
signal skills_changed()
## A source (`&"arena:<id>"`, `&"level:<id>"`, `&"feat:<id>"`, ...) paid points for the first time on this save.
@warning_ignore("unused_signal")
signal skill_point_awarded(source_id: StringName, amount: int)
## The tree opened or closed for changes.
@warning_ignore("unused_signal")
signal skills_open_changed(open: bool)

