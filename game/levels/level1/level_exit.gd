class_name LevelExit
extends Area3D
## The gate at the end of a level. Walking the player into it finishes the level: it emits
## `Events.level_completed(level_id, time_sec)` once. `time_sec` is play time since this node
## entered the tree (it counts in `_process`, so a paused tree does not advance it; dying does not stop it).
## A loaded save sets the clock back (`SaveSlots.apply_resume`); when the save has no clock, `time_known` is false
## and the time sent is `NO_TIME` (-1), so it never becomes a best time (#2111).
## It stays shut until every arena in `required_arena_ids` has emitted `Events.arena_cleared`.

const PlayerScript := preload("res://player/player.gd")

## Level id sent to `Events.level_completed`.
@export var level_id: StringName = &"level_1"
## Arenas that must be cleared before the gate counts. Empty = always open.
@export var required_arena_ids: Array[StringName] = []
## Group that also counts as the player.
@export var player_group: StringName = &"player"

## Emitted right after `Events.level_completed`.
signal level_finished(time_sec: float)

## Sent as the time when the run's real length is not known.
const NO_TIME := -1.0

var elapsed_s: float = 0.0
## False when the level was resumed from a save that did not keep the level's clock.
var time_known: bool = true
var _cleared: Dictionary = {} # StringName -> true
var _fired: bool = false


func _ready() -> void:
	monitoring = true
	body_entered.connect(_on_body_entered)
	if not Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)


func _process(delta: float) -> void:
	if not _fired:
		elapsed_s += delta


func has_fired() -> bool:
	return _fired


func is_open() -> bool:
	for id: StringName in required_arena_ids:
		if not _cleared.has(id):
			return false
	return true


func _on_arena_cleared(arena_id: StringName) -> void:
	_cleared[arena_id] = true
	# A player already standing in the gate when the last arena clears still counts.
	for body: Node3D in get_overlapping_bodies():
		_try_finish(body)


func _on_body_entered(body: Node3D) -> void:
	_try_finish(body)


func _try_finish(body: Node3D) -> void:
	if _fired or not is_open():
		return
	if not (body is PlayerScript or body.is_in_group(player_group)):
		return
	_fired = true
	var t: float = maxf(elapsed_s, 0.001) if time_known else NO_TIME
	Events.level_completed.emit(level_id, t)
	level_finished.emit(t)
