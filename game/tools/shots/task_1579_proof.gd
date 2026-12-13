extends Node3D
## Proof for #1579: the player's real satchel kills a Pouncer; time freezes once the fireball has cleared so the
## gibs can be seen. Gore and explosion art come from the CombatFx autoload, as in a level.

const DETONATE_TICK := 30
const FREEZE_TICK := DETONATE_TICK + 37

var _tick: int = 0

@onready var _satchel: Node = $Player/Abilities/Satchel
@onready var _pouncer: Node = $Pouncer


func _ready() -> void:
	_pouncer.set(&"ai_enabled", false)


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick == DETONATE_TICK - 10:
		_satchel.call(&"throw_charge")
		var charge: Node3D = _satchel.call(&"get_live_charge")
		var at := Vector3(0.0, 0.3, 10.0)
		charge.call(&"stick_at", at, Vector3.UP, null)
		charge.global_position = at
	elif _tick == DETONATE_TICK:
		_satchel.call(&"detonate")
	elif _tick == FREEZE_TICK:
		Engine.time_scale = 0.0001
