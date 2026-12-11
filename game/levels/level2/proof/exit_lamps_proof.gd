extends Node3D
## Proof scene for #829: both Level 2 arenas just after their clear (A2 sits 200 m east
## of A1). The exit shutters lift and the lamp trails fade up in the exit stubs.

const ARENAS: Array[String] = [
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
]
const IDS: Array[StringName] = [&"l2_a1_crusher_pit", &"l2_a2_hanging_derrick"]


func _ready() -> void:
	for i: int in range(ARENAS.size()):
		var inst: Node3D = (load(ARENAS[i]) as PackedScene).instantiate() as Node3D
		inst.position = Vector3(200.0 * i, 0, 0)
		add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	for id: StringName in IDS:
		Events.arena_cleared.emit(id)
