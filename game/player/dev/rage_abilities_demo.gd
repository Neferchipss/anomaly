extends Node3D
## Dev only: the Rage dash and Rage Burst among idle Claws, seen from above. Runs itself: Rage on,
## one dash into the pack, then the Burst.

const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ACTIVATE_AT := 30
const DASH_AT := 60
const BURST_AT := 110
const CLAW_SPOTS: Array[Vector3] = [
	Vector3(-2.5, 0.0, -2.5), Vector3(-3.5, 0.0, 0.0), Vector3(-2.5, 0.0, 2.5),
	Vector3(0.0, 0.0, -3.2), Vector3(0.5, 0.0, 3.2),
]

var _frame: int = 0

@onready var _player: Player = $Player
@onready var _label: Label = %Caption


func _ready() -> void:
	for spot: Vector3 in CLAW_SPOTS:
		var claw: CharacterBody3D = CLAW.instantiate()
		claw.set(&"ai_enabled", false)
		claw.position = spot
		add_child(claw)
		claw.look_at(Vector3.ZERO)
	_player.get_node(^"Camera/MultiF").visible = false
	$Spectator.make_current()


func _physics_process(_delta: float) -> void:
	_frame += 1
	match _frame:
		ACTIVATE_AT:
			var rage: Node = _player.get_node(^"Rage")
			rage.set(&"meter", Tune.data.rage_max)
			rage.call(&"try_activate")
			_label.text = "RAGE"
		DASH_AT:
			_player.get_node(^"Abilities/RageDash").call(&"try_dash")
			_label.text = "RAGE DASH"
		BURST_AT:
			_player.get_node(^"Abilities/RageBurst").call(&"try_burst")
			_label.text = "RAGE BURST"
