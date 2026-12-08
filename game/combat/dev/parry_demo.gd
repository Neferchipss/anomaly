extends Node3D
## Dev only: parry a swing, then throw a bolt back. Play by hand (RMB / RB), or `-- --autoplay`
## to watch it parry by itself.

const SWING_PHASE_S := 4.0

var _autoplay := false
var _time: float = 0.0

@onready var _player: Player = $Player
@onready var _dummy: Node3D = $ParryDummy
@onready var _shooter: Node3D = $ParryShooter
@onready var _label: Label = %Caption


func _ready() -> void:
	_autoplay = OS.get_cmdline_user_args().has("--autoplay")
	_player.get_node(^"Abilities/Parry").connect(&"parry_succeeded", _on_parry_succeeded)
	_shooter.set(&"auto_attack", false)


func _physics_process(delta: float) -> void:
	_time += delta
	if _time >= SWING_PHASE_S and is_instance_valid(_dummy):
		_dummy.queue_free()
		_dummy = null
		_shooter.set(&"auto_attack", true)
		_label.text = "Cyan = parry it  (RMB / RB)"
	if _autoplay:
		_drive()


func _drive() -> void:
	# one press per attack: releasing and pressing in the same tick delays the press
	var due := false
	if is_instance_valid(_dummy):
		var left: float = _dummy.call(&"get_windup_left")
		due = left >= 0.0 and left <= 0.06
	for bolt: Node in get_tree().get_nodes_in_group(&"enemy_projectile"):
		var chest: Vector3 = _player.global_position + Vector3.UP * 1.2
		if not bolt.get(&"reflected") and (bolt as Node3D).global_position.distance_to(chest) < 1.5:
			due = true
	if not due:
		Input.action_release(&"parry")
	elif not Input.is_action_pressed(&"parry"):
		Input.action_press(&"parry")


func _on_parry_succeeded(_attacker: Node) -> void:
	_label.text = "PARRIED"
