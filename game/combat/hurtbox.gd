class_name Hurtbox
extends CollisionObject3D
## A shootable part (contract `damage`). Attach to an Area3D or a physics body that has its own
## collision shape. Without `damageable` set, it uses the nearest ancestor's Damageable.

const DamageableScript := preload("res://combat/damageable.gd")

@export var damageable: DamageableScript
@export var is_weakpoint: bool = false

## Hit-stops still running; only the last one to end restores the speed.
static var _stops: int = 0
static var _speed_before: float = 1.0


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
## one count, so the speed comes back only when the last one ends.
static func hit_stop(tree: SceneTree, seconds: float, time_scale: float) -> void:
	if seconds <= 0.0:
		return
	if _stops == 0:
		_speed_before = Engine.time_scale
	_stops += 1
	Engine.time_scale = time_scale
	# real time: the timer must not be slowed by the stop it ends
	tree.create_timer(seconds, true, false, true).timeout.connect(_end_hit_stop)


static func _end_hit_stop() -> void:
	_stops -= 1
	if _stops == 0:
		Engine.time_scale = _speed_before
