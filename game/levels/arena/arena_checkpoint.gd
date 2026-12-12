class_name ArenaCheckpoint
extends Resource
## Snapshot saved when the player enters an `Arena`.
## Exposed by `Arena` for the death/restart flow, which reads `spawn_transform` to respawn the player.

@export var arena_id: StringName = &""
## World transform where the player should respawn on arena restart.
@export var spawn_transform: Transform3D = Transform3D.IDENTITY
## Player health at arena entry (captured from `Events.player_health_changed` or tuning default).
@export var player_health: float = 100.0
@export var player_max_health: float = 100.0
## Equipped weapon mode at arena entry (captured from `Events.weapon_mode_changed`).
@export var weapon_mode: StringName = &""
## Magazine counts per weapon mode at arena entry (captured from `Events.ammo_changed`).
@export var ammo_in_mag: Dictionary[StringName, int] = {}
## Reserve counts per weapon mode at arena entry (`-1` means infinite).
@export var ammo_reserve: Dictionary[StringName, int] = {}
## Engine monotonic timestamp (`Time.get_ticks_msec()`) when captured.
@export var saved_at_msec: int = 0
