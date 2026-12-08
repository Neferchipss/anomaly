extends Node3D
## Proof scene for weakpoint health drops: a Jackal Claw hangs in the air, is killed through its
## mask after `KILL_AT_TICK`, and the pickup lands under it. The chance is forced to 1 for the demo.

const KILL_AT_TICK := 60

var _ticks: int = 0

@onready var _claw: Node3D = %Claw


func _ready() -> void:
	Tune.data.health_drop_weakpoint_chance = 1.0
	_claw.process_mode = Node.PROCESS_MODE_DISABLED


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks == KILL_AT_TICK:
		_claw.call(&"apply_damage", 10000.0, null, true)
		_claw.queue_free()
