extends Node3D
## #2030 proof: the test arena, eight frozen enemies and the HUD, with each state sent through the
## bus by `deadpump_state.gd`.

const ARENA := preload("res://levels/test/test_arena.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const ENEMIES: Array[String] = [
	"res://enemies/jackal_claw/jackal_claw.tscn", "res://enemies/jackal_pouncer/jackal_pouncer.tscn",
	"res://enemies/brute/brute.tscn", "res://enemies/herald/herald.tscn",
]


func _ready() -> void:
	add_child(ARENA.instantiate())
	add_child(HUD.instantiate())
	for i: int in 8:
		var enemy: Node3D = (load(ENEMIES[i % ENEMIES.size()]) as PackedScene).instantiate()
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.position = Vector3(-8.0 + 2.3 * i, 0.1, -3.0 - 3.0 * (i % 3))
		add_child(enemy)
	Events.arena_started.emit(&"proof_arena")
