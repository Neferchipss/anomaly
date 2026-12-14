extends Node3D
## The guided lesson on Level 1's opening street (#1955): one step at a time on the HUD's lesson
## prompt. A step ends when its move is done (even before its prompt is up) or when the player walks
## past it. The last step is a held Claw behind a gate (`ParryTrainer`); the free Claws wait for it.
## The padlocked pocket (#2290) takes the prompt while the player looks at it: no other lesson over it.

## [id, the street z (piece local) past which walking on skips it], in order.
const STEPS: Array = [
	[&"move", -32.0], [&"jump", -40.0], [&"shoot", -66.0],
	[&"weakpoint", -76.0], [&"reload", -93.0], [&"parry", -103.0],
]
const MOVE_M := 4.0
const LOOK_DEG := 20.0
## The padlock prompt: only this near, looking this close to it, and before the jump wall.
const PADLOCK_GROUP := &"lesson_padlock"
const PADLOCK_NEAR_M := 11.0
const PADLOCK_LOOK_DEG := 40.0
const PADLOCK_PAST_Z := -36.0

@export var trainer_path: NodePath = NodePath("../ParryTrainer")
@export var targets_path: NodePath = NodePath("../Targets/Shoot")

var _prompt: Node
var _trainer: Node
var _targets: Array[Node] = []
var _spawn: Vector3 = Vector3.INF
var _last_basis := Basis.IDENTITY
var _looked_deg: float = 0.0
## Signals sent while the level builds (the gun equipping) are not the player's moves.
var _frames: int = 0


func _ready() -> void:
	_trainer = get_node_or_null(trainer_path)
	if _trainer != null:
		_trainer.connect(&"parried", _did.bind(&"parry"))
		_trainer.connect(&"progressed", _on_parry_progress)
		_trainer.connect(&"cue", _on_parry_cue)
	var bank: Node = get_node_or_null(targets_path)
	if bank != null:
		_targets = bank.get_children()
		for target: Node in _targets:
			if target.has_signal(&"struck"):
				target.connect(&"struck", _on_target_struck)
	Events.reload_started.connect(_on_reload_started)
	Events.weapon_mode_changed.connect(_on_mode_changed)


## True while the held Claw is the lesson: no free enemy may attack then.
func holds_claws() -> bool:
	return _prompt != null and is_instance_valid(_prompt) and _prompt.call(&"current_id") == &"parry"


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _prompt == null or not is_instance_valid(_prompt):
		_prompt = get_tree().get_first_node_in_group(&"lesson_prompt")
	var player: Node3D = EnemyBase.find_player_cached(get_tree())
	if _prompt == null or player == null:
		_arm_trainer(false)
		return
	# Prompts off, or a save that already had this lesson: nothing holds the way.
	if not bool(_prompt.call(&"enabled")) or (_prompt.call(&"save_data") as Progress).is_completed(&"level_1"):
		_open_trainer()
		return
	_watch_move(player)
	var z: float = to_local(player.global_position).z
	if player.has_method(&"airborne_cause") and player.call(&"airborne_cause") == &"jump":
		_did(&"jump")
	if not _targets.is_empty() and _targets.all(func(t: Node) -> bool: return bool(t.get(&"is_broken"))):
		_did(&"shoot")
		_did(&"weakpoint")
	var current: StringName = &""
	for step: Array in STEPS:
		if bool(_prompt.call(&"is_done", step[0])):
			continue
		if z < float(step[1]):
			_prompt.call(&"finish", step[0])
			continue
		current = step[0]
		break
	if bool(_prompt.call(&"is_done", &"parry")):
		_open_trainer()
	if _watch_padlock(player, z):
		current = &"padlock"
	if current != &"":
		_prompt.call(&"show_step", current)
	_arm_trainer(current == &"parry")


## True while the padlock is the thing to teach.
func _watch_padlock(player: Node3D, z: float) -> bool:
	if bool(_prompt.call(&"is_done", &"padlock")):
		return false
	var lock := get_tree().get_first_node_in_group(PADLOCK_GROUP) as Node3D
	if lock == null:
		return false
	var pocket: Node = lock.get_node_or_null(lock.get(&"pocket") as NodePath)
	if z < PADLOCK_PAST_Z or (pocket != null and bool(pocket.get(&"is_open"))):
		_prompt.call(&"finish", &"padlock")
		return false
	var to: Vector3 = lock.global_position - player.global_position
	to.y = 0.0
	var ahead: Vector3 = -player.global_basis.z
	ahead.y = 0.0
	var near: bool = to.length() <= PADLOCK_NEAR_M and rad_to_deg(ahead.angle_to(to)) <= PADLOCK_LOOK_DEG
	# looking away: drop the prompt, it comes back with the next look
	if not near and _prompt.call(&"current_id") == &"padlock":
		_prompt.call(&"hide_step")
	return near


func _arm_trainer(on: bool) -> void:
	if _trainer != null:
		_trainer.set(&"active", on)


func _open_trainer() -> void:
	_arm_trainer(false)
	if _trainer != null:
		_trainer.call(&"open_now")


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


func _on_target_struck(_weak: bool) -> void:
	_did(&"shoot")


func _on_parry_progress(count: int, needed: int) -> void:
	if _prompt != null and is_instance_valid(_prompt):
		_prompt.call(&"set_parry_count", count, needed)


func _on_parry_cue(on: bool) -> void:
	if _prompt != null and is_instance_valid(_prompt):
		_prompt.call(&"set_urgent", on)


func _on_reload_started(_mode: StringName, _seconds: float) -> void:
	_did(&"reload")


func _on_mode_changed(_mode: StringName) -> void:
	_did(&"reload")
