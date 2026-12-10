extends Node3D
## Proof (#849): the real Level 4 Checkpoint Rampart with the glb Herald on the watch-bridge and three
## cabled Claws. After BREAK_AFTER_FRAMES the crown takes real weakpoint damage and breaks, so a later
## shot shows `horn_crown_broken`.

const StageScene := preload("res://levels/level4/l4_a1_proof.tscn")
const BREAK_AFTER_FRAMES := 70

var _frames: int = 0
var _done: bool = false


func _ready() -> void:
	add_child(StageScene.instantiate())


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _done or _frames < BREAK_AFTER_FRAMES:
		return
	_done = true
	for h: Node in get_tree().get_nodes_in_group(&"herald"):
		var crown: Node = h.call(&"get_crown_hitbox")
		if crown != null:
			crown.call(&"hit", 30.0, null)
			crown.call(&"hit", 30.0, null)
