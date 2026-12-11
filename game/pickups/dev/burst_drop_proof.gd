extends Node3D
## Proof scene for Rage Burst's health drop (#1072) in the Windmill Basin: the Burst staggers two
## Jackal Claws, then one is killed through its mask. The ordinary drop chance is 0.

const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BURST_AT_TICK := 20
const KILL_AT_TICK := 28
const SPOT := Vector3(-7, 0.1, 9)

var _ticks: int = 0
var _victim: Node3D

@onready var _basin: Node3D = $Basin


func _ready() -> void:
	Tune.data.health_drop_weakpoint_chance = 0.0
	# no waves: only the two staged Claws
	_basin.get_node(^"Arena").free()
	(_basin.get_node(^"Player") as Node3D).position = SPOT + Vector3(0, 0, 4.5)
	_victim = _claw(SPOT + Vector3(-1.3, 0, 0))
	_claw(SPOT + Vector3(1.3, 0, 0))


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks == BURST_AT_TICK:
		Events.rage_activated.emit()
	elif _ticks == BURST_AT_TICK + 2:
		_basin.get_node(^"Player/Abilities/RageBurst").call(&"try_burst")
	elif _ticks == KILL_AT_TICK:
		_victim.call(&"apply_damage", 10000.0, null, true)


func _claw(at: Vector3) -> Node3D:
	var claw: Node3D = CLAW.instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = at
	claw.rotation.y = PI
	add_child(claw)
	return claw
