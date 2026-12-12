extends Node3D
## Proof scene for #1114: the real boss hall (`l5_boss_heart.tscn`) with its `BossFeel`, no HUD/player.
## Fires Phase 1 early, Phase 2 (slow motion) at frame 70 and Phase 3 at frame 110, so the capture
## shows dim crimson, the slow-motion moment and full crimson.

const FRAME_PHASE_1 := 5
const FRAME_PHASE_2 := 70
const FRAME_PHASE_3 := 110

var _hall: Node3D
var _fired: Dictionary = {}


func _ready() -> void:
	_hall = load("res://levels/level5/l5_boss_heart.tscn").instantiate()
	add_child(_hall)
	await get_tree().process_frame
	for n: String in ["HUD", "Player"]:
		var node: Node = _hall.get_node_or_null(NodePath(n))
		if node != null:
			if node is CanvasItem or node is CanvasLayer:
				node.set("visible", false)
			else:
				node.queue_free()


func _process(_delta: float) -> void:
	var f: int = Engine.get_process_frames()
	_fire(FRAME_PHASE_1, f, 1)
	_fire(FRAME_PHASE_2, f, 2)
	_fire(FRAME_PHASE_3, f, 3)


func _fire(at: int, f: int, phase: int) -> void:
	if f < at or _fired.has(phase):
		return
	_fired[phase] = true
	if phase == 1:
		Events.boss_started.emit([4, 3, 4])
	Events.boss_phase_changed.emit(phase)
