class_name Hurtbox
extends CollisionObject3D
## A shootable part (contract `damage`). Attach to an Area3D or a physics body that has its own
## collision shape. Without `damageable` set, it uses the nearest ancestor's Damageable.

const DamageableScript := preload("res://combat/damageable.gd")

@export var damageable: DamageableScript
@export var is_weakpoint: bool = false

## Hit-stops still running; only the last one to end restores the speed.
const MAX_INTENSITY_SCALE := 1.5
static var _stops: int = 0
static var _stop_scales: Array[float] = []
static var _base_scale: float = 1.0


func _ready() -> void:
	var node: Node = get_parent()
	while damageable == null and node != null:
		damageable = DamageableScript.find_on(node)
		node = node.get_parent()
	if damageable == null:
		push_warning("Hurtbox %s has no Damageable" % get_path())
		return
	damageable.has_hurtboxes = true


## Passes a hit on to the Damageable and returns the damage dealt.
func hit(amount: float, source: Node) -> float:
	if damageable == null:
		return 0.0
	var dealt: float = damageable.apply_damage(amount, source, is_weakpoint)
	# the tree is gone if a death listener removed us from it
	if is_weakpoint and dealt > 0.0 and Engine.get_main_loop() is SceneTree:
		hit_stop(Engine.get_main_loop() as SceneTree,
				Tune.data.weakpoint_hitstop_s, Tune.data.weakpoint_hitstop_time_scale)
	return dealt


## Almost freezes the game for `seconds` of real time. Overlapping stops (weakpoint, parry) share
## one count, so the speed comes back only when the last one ends. The duration is scaled by the
## Options "Camera shake and hit-stop" slider (`impact_feel_intensity`): 0 does nothing at all.
static func hit_stop(tree: SceneTree, seconds: float, time_scale: float) -> void:
	seconds *= clampf(Tune.data.impact_feel_intensity, 0.0, MAX_INTENSITY_SCALE)
	if seconds <= 0.0:
		return
	begin_slow(time_scale)
	# real time: the timer must not be slowed by the stop it ends
	tree.create_timer(seconds, true, false, true).timeout.connect(end_slow)


## Starts one slow-down on the shared stack (CameraFeel's kill and Rage hit-stops use it too).
static func begin_slow(time_scale: float) -> void:
	_stops += 1
	_stop_scales.append(time_scale)
	_apply()


## Ends one slow-down (the oldest one); with none left the speed is the base scale again.
static func end_slow() -> void:
	if _stops <= 0:
		return
	_stops -= 1
	_stop_scales.pop_front()
	_apply()


## The slow motion's scale (BossFeel drives it). Hit-stops multiply on top of it.
static func set_base_scale(scale: float) -> void:
	_base_scale = scale
	_apply()


## The one place `Engine.time_scale` is written: base scale x the lowest active hit-stop scale.
static func _apply() -> void:
	var s: float = _base_scale
	if not _stop_scales.is_empty():
		s *= _stop_scales.min()
	Engine.time_scale = s if (_stops > 0 or _base_scale != 1.0) else 1.0


## Drops every hit-stop and the base scale: back to exactly 1.0 (death, restart, level change,
## quit to title, pause, a freed scene).
static func reset_time_scale() -> void:
	_stops = 0
	_stop_scales.clear()
	_base_scale = 1.0
	Engine.time_scale = 1.0


## The speed the game runs at when no hit-stop is on.
static func base_time_scale() -> float:
	return _base_scale
