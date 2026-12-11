extends Node3D
## Proof scene for #1187. Not shipped. Run through the screenshot rig (`tools/shots/task-1187.json`):
## the Foundry at the origin and the Spine Catwalk 300 m east. The arena clear fires on a
## frame count, so the early shots show the locked, dark lamps and the late ones the lit trail.

const FOUNDRY := preload("res://levels/level5/l5_a1_furnace_foundry.tscn")
const CATWALK := preload("res://levels/level5/l5_c5b_spine_catwalk.tscn")
const CLEAR_FRAME := 120

var _frame: int = 0


func _ready() -> void:
	var foundry: Node3D = FOUNDRY.instantiate() as Node3D
	add_child(foundry)
	var catwalk: Node3D = CATWALK.instantiate() as Node3D
	catwalk.position = Vector3(300, 0, 0)
	add_child(catwalk)
	for n: Node3D in [foundry, catwalk]:
		var h: Node = n.get_node_or_null(^"HUD")
		if h is CanvasItem:
			(h as CanvasItem).visible = false
		elif h is CanvasLayer:
			(h as CanvasLayer).visible = false
	var ceiling := foundry.get_node_or_null(^"Geometry/Walls/Ceiling") as Node3D
	if ceiling != null:
		ceiling.visible = false


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == CLEAR_FRAME:
		Events.arena_cleared.emit(&"l5_a1_furnace_foundry")
