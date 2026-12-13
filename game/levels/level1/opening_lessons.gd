extends Node3D
## The guided lesson on Level 1's opening street (#1955): one step at a time on the HUD's lesson
## prompt. A step ends when its move is done (even before its prompt is up) or when the player walks
## past it. The last step is a slow, harmless practice swing (`ParryTrainer`); the Claws wait for it.

## [id, the street z (piece local) past which walking on skips it], in order.
const STEPS: Array = [
	[&"move", -20.0], [&"jump", -40.0], [&"shoot", -66.0],
	[&"weakpoint", -76.0], [&"reload", -93.0], [&"parry", -103.0],
]
const MOVE_M := 4.0
const LOOK_DEG := 20.0

@export var trainer_path: NodePath = NodePath("../ParryTrainer")

var _prompt: Node
var _trainer: Node
var _spawn: Vector3 = Vector3.INF
var _last_basis := Basis.IDENTITY
var _looked_deg: float = 0.0
## Signals sent while the level builds (the gun equipping) are not the player's moves.
var _frames: int = 0


func _ready() -> void:
	_trainer = get_node_or_null(trainer_path)
	if _trainer != null:
		_trainer.connect(&"parried", _did.bind(&"parry"))
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.hit_landed.connect(_on_hit_landed)
	Events.reload_started.connect(_on_reload_started)
	Events.weapon_mode_changed.connect(_on_mode_changed)


## True while the practice swing is the lesson: no real enemy may attack then.
func holds_claws() -> bool:
	return _prompt != null and is_instance_valid(_prompt) and _prompt.call(&"current_id") == &"parry"


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _prompt == null or not is_instance_valid(_prompt):
		_prompt = get_tree().get_first_node_in_group(&"lesson_prompt")
	var player: Node3D = EnemyBase.find_player_cached(get_tree())
	if _prompt == null or player == null or not bool(_prompt.call(&"enabled")):
		_arm_trainer(false)
		return
	# A save that already finished the level has had this lesson.
	if (_prompt.call(&"save_data") as Progress).is_completed(&"level_1"):
		_arm_trainer(false)
		return
	_watch_move(player)
	var z: float = to_local(player.global_position).z
	if player.has_method(&"airborne_cause") and player.call(&"airborne_cause") == &"jump":
		_did(&"jump")
	var current: StringName = &""
	for step: Array in STEPS:
		if bool(_prompt.call(&"is_done", step[0])):
			continue
		if z < float(step[1]):
			_prompt.call(&"finish", step[0])
			continue
		current = step[0]
		break
	if current != &"":
		_prompt.call(&"show_step", current)
	_arm_trainer(current == &"parry")


func _arm_trainer(on: bool) -> void:
	if _trainer != null:
		_trainer.set(&"active", on)


func _watch_move(player: Node3D) -> void:
	if not _spawn.is_finite():
		_spawn = player.global_position
		_last_basis = player.global_basis
		return
	_looked_deg += rad_to_deg(_last_basis.z.angle_to(player.global_basis.z))
	_last_basis = player.global_basis
	var walked: Vector3 = player.global_position - _spawn
	walked.y = 0.0
	if walked.length() >= MOVE_M and _looked_deg >= LOOK_DEG:
		_did(&"move")


func _did(id: StringName) -> void:
	if _prompt != null and is_instance_valid(_prompt) and _frames > 2 and not bool(_prompt.call(&"is_done", id)):
		_prompt.call(&"complete", id)


func _on_weapon_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_did(&"shoot")


func _on_hit_landed(_target: Node, _point: Vector3, _normal: Vector3, _damage: float,
		is_weakpoint: bool, _rage: bool) -> void:
	if is_weakpoint:
		_did(&"weakpoint")


func _on_reload_started(_mode: StringName, _seconds: float) -> void:
	_did(&"reload")


func _on_mode_changed(_mode: StringName) -> void:
	_did(&"reload")
