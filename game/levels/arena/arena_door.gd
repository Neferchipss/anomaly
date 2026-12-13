class_name ArenaDoor
extends Node3D
## Sliding slab door that locks an `Arena` on entry and opens on clear.
## Uses `Tune.data.arena_door_close_s` and `Tune.data.arena_door_open_s` for slide durations.
## Mesh nodes on the slab with "chevron" in their name are the locked marking (DESIGN, Arena rules): they show
## while the door is locked and hide once it is fully open (the raised slab is still in view above the doorway).

const PaintedMetal := preload("res://levels/props/painted_metal.gd")

enum State { OPEN, CLOSING, CLOSED, OPENING }

signal locked()
signal unlocked()

## When true, the door begins closed and locked in `_ready()`.
@export var start_locked: bool = false
## Local offset of the slab when fully open (slides straight up into the frame by default).
@export var open_offset: Vector3 = Vector3(0.0, 3.4, 0.0)

var _state: State = State.OPEN
var _tween: Tween

@onready var _slab: AnimatableBody3D = %Slab


func _ready() -> void:
	add_to_group(&"arena_door")
	_slab.sync_to_physics = false
	PaintedMetal.paint(self)
	if start_locked:
		lock(true)
	else:
		unlock(true)


## Returns true while the door is closing or closed (blocking the passage).
func is_locked() -> bool:
	return _state == State.CLOSING or _state == State.CLOSED


func is_fully_closed() -> bool:
	return _state == State.CLOSED


func is_fully_open() -> bool:
	return _state == State.OPEN


func get_state() -> State:
	return _state


## Slides the slab into the doorway (local origin). Pass `instant = true` to snap immediately.
func lock(instant: bool = false) -> void:
	if not is_node_ready():
		start_locked = true
		_state = State.CLOSED
		return
	if instant or not is_inside_tree():
		_kill_tween()
		_slab.position = Vector3.ZERO
		_state = State.CLOSED
		_show_chevrons(true)
		locked.emit()
		return
	if _state == State.CLOSED or _state == State.CLOSING:
		return
	_kill_tween()
	_state = State.CLOSING
	_show_chevrons(true)
	_on_lock_started()
	var duration: float = _get_close_duration()
	_tween = create_tween()
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_slab, "position", Vector3.ZERO, duration)
	_tween.finished.connect(_on_close_finished)


## Slides the slab out of the doorway to `open_offset`. Pass `instant = true` to snap immediately.
func unlock(instant: bool = false) -> void:
	if not is_node_ready():
		start_locked = false
		_state = State.OPEN
		return
	if instant or not is_inside_tree():
		_kill_tween()
		_slab.position = open_offset
		_state = State.OPEN
		_show_chevrons(false)
		unlocked.emit()
		return
	if _state == State.OPEN or _state == State.OPENING:
		return
	_kill_tween()
	_state = State.OPENING
	_on_unlock_started()
	var duration: float = _get_open_duration()
	_tween = create_tween()
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_slab, "position", open_offset, duration)
	_tween.finished.connect(_on_open_finished)


func _show_chevrons(shown: bool) -> void:
	for node: Node in _slab.find_children("*hevron*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).visible = shown


func _get_close_duration() -> float:
	return Tune.data.arena_door_close_s


func _get_open_duration() -> float:
	return Tune.data.arena_door_open_s


func _on_lock_started() -> void:
	pass


func _on_unlock_started() -> void:
	pass


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _on_close_finished() -> void:
	_tween = null
	_state = State.CLOSED
	locked.emit()


func _on_open_finished() -> void:
	_tween = null
	_state = State.OPEN
	_show_chevrons(false)
	unlocked.emit()
