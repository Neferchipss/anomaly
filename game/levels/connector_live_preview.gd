class_name ConnectorLivePreview
extends Node3D
## A creature the player SEES from a connector and never fights (#1188): a Brute patrolling a plaza far
## below an overlook, or a perched Scrap Kite that lifts off. It is only the enemy's real visual
## (`BruteVisual` / `ScrapKiteVisual`): no enemy script, no groups, no attack tokens, no hit points, no
## weapons. Every collision shape under it is switched off, so a shot passes through and nothing can be
## dropped, raged or scored from it. Missing model scene = the preview is skipped, nothing else changes.
## It builds its model only while the player is near and frees it again when they are far, and frees itself when it has done its
## job: the Kite once it is out of view, both when an arena starts.

enum Kind { BRUTE_PATROL, KITE_LIFTOFF }

const BRUTE_VISUAL := "res://enemies/brute/brute_visual.gd"
const KITE_VISUAL := "res://enemies/scrap_kite/scrap_kite_visual.gd"

signal finished

@export var kind: Kind = Kind.BRUTE_PATROL
## Brute: the patrol runs from `Vector3.ZERO` to this local offset and back.
@export var patrol_offset := Vector3(14.0, 0.0, 0.0)
@export var patrol_speed_mps: float = 1.6
## Kite: the drop-in volume (local box centred on this node) that sets it off.
@export var trigger_size := Vector3(8.0, 6.0, 8.0)
@export var trigger_offset := Vector3(0.0, 0.0, 0.0)
@export var liftoff_climb_mps: float = 7.0
@export var liftoff_forward_mps: float = 9.0
## Seconds after the trigger before the Kite starts to climb (it first slips straight out of a low window).
@export var liftoff_climb_delay_s: float = 0.0
@export var liftoff_dir := Vector3(0.0, 0.0, -1.0)
@export var liftoff_life_s: float = 4.0
## Beyond this distance from the player (or with no player) the preview is asleep: no model, no work.
@export var wake_range_m: float = 110.0

var visual: Node3D
var triggered: bool = false
var _t: float = 0.0
var _leg_dir: float = 1.0
var _origin := Vector3.ZERO
var _sleeping: bool = false
var _trigger: Area3D


func _ready() -> void:
	add_to_group(&"connector_preview")
	_origin = position
	_sleeping = true
	if not Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.connect(_on_arena_started)


## Builds the real model the first time the player is near; frees the preview when it cannot.
func _build() -> bool:
	var path: String = BRUTE_VISUAL if kind == Kind.BRUTE_PATROL else KITE_VISUAL
	if not ResourceLoader.exists(path):
		queue_free()
		return false
	var script: Script = load(path) as Script
	if script == null:
		queue_free()
		return false
	visual = Node3D.new()
	visual.set_script(script)
	visual.name = "Visual"
	add_child(visual)
	if kind == Kind.KITE_LIFTOFF and visual.call(&"get_model") == null:
		queue_free()
		return false
	_strip_hit_nodes(visual)
	if visual.get(&"core") != null:
		visual.set(&"core", null)
	_defang(visual)
	return true


## The model leaves memory while the player is far (nothing of it is left to cost frames).
func _release() -> void:
	if visual != null:
		remove_child(visual)
		visual.free()
		visual = null


func _exit_tree() -> void:
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)


func _process(delta: float) -> void:
	step(delta)


## One tick, driven by hand in tests.
func step(delta: float) -> void:
	if not _awake():
		if not (kind == Kind.KITE_LIFTOFF and triggered):
			_release()
		return
	if visual == null:
		if not _build():
			return
		if kind == Kind.KITE_LIFTOFF and _trigger == null:
			_build_trigger()
	match kind:
		Kind.BRUTE_PATROL:
			_step_patrol(delta)
		Kind.KITE_LIFTOFF:
			_step_kite(delta)


## Starts the Kite's lift-off (the drop-in trigger calls this; tests may too).
func trigger() -> void:
	if kind != Kind.KITE_LIFTOFF or triggered:
		return
	triggered = true
	_t = 0.0


func is_sleeping() -> bool:
	return _sleeping


func _awake() -> bool:
	if kind == Kind.KITE_LIFTOFF and triggered:
		return true
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D if is_inside_tree() else null
	var near: bool = player != null and player.global_position.distance_to(global_position) <= wake_range_m
	_sleeping = not near
	return near


func _step_patrol(delta: float) -> void:
	var len_m: float = maxf(patrol_offset.length(), 0.01)
	_t = clampf(_t + _leg_dir * patrol_speed_mps * delta / len_m, 0.0, 1.0)
	if _t >= 1.0:
		_leg_dir = -1.0
	elif _t <= 0.0:
		_leg_dir = 1.0
	position = _origin + patrol_offset * _t
	var heading: Vector3 = patrol_offset * _leg_dir
	rotation.y = atan2(-heading.x, -heading.z)
	visual.call(&"update_pose", delta, 0.55)


func _step_kite(delta: float) -> void:
	if not triggered:
		return
	_t += delta
	var dir: Vector3 = liftoff_dir.normalized()
	var fwd: float = clampf(_t / 0.6, 0.0, 1.0)
	var climb: float = clampf((_t - liftoff_climb_delay_s) / 1.0, 0.0, 1.0)
	position += (Vector3.UP * liftoff_climb_mps * climb + dir * liftoff_forward_mps * fwd) * delta
	rotation.y = atan2(-dir.x, -dir.z)
	visual.call(&"update_pose", delta, 1.0)
	if _t >= liftoff_life_s:
		finish()


## Frees the preview (it did its job, or an arena started).
func finish() -> void:
	finished.emit()
	queue_free()


func _on_arena_started(_arena_id: StringName) -> void:
	finish()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		trigger()


func _build_trigger() -> void:
	var area := Area3D.new()
	area.name = "DropInTrigger"
	area.position = trigger_offset
	area.collision_layer = 0
	area.collision_mask = 0xFFFFF
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = trigger_size
	shape.shape = box
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)
	_trigger = area


## Nothing in the preview may be hit or hit back: layers and masks off on every collision object.
static func _defang(root: Node) -> void:
	for child: Node in root.get_children():
		if child is CollisionObject3D:
			(child as CollisionObject3D).collision_layer = 0
			(child as CollisionObject3D).collision_mask = 0
			if child is Area3D:
				(child as Area3D).monitorable = false
				(child as Area3D).monitoring = false
		for g: StringName in child.get_groups():
			if not String(g).begins_with("_"):
				child.remove_from_group(g)
		_defang(child)


## The Kite's model builds a weak-point and wing hurtboxes: they have no place on scenery, so they go.
static func _strip_hit_nodes(root: Node) -> void:
	for child: Node in root.get_children():
		if child is Hurtbox or child is EnemyWeakpoint:
			root.remove_child(child)
			child.free()
		else:
			_strip_hit_nodes(child)
