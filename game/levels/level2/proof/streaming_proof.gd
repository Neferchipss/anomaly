extends Node3D
## #780 proof: Level 2 with the player standing in the Derrick (the first arena). `culled = false` shows the level as it was before
## (every piece on, no visibility ranges). Prints what is live and what the renderer drew.

@export var culled: bool = true

var _level: Node3D = null
var _frames: int = 0


func _ready() -> void:
	_level = (load("res://levels/level2/level_2.tscn") as PackedScene).instantiate() as Node3D
	add_child(_level)
	var derrick: Node3D = _level.get_node("A2HangingDerrick") as Node3D
	var player: Node3D = _level.get_node("Player") as Node3D
	player.global_position = derrick.to_global(Vector3(0, 0.2, 8.0))
	player.process_mode = Node.PROCESS_MODE_DISABLED
	(_level.get_node("HUD") as CanvasLayer).visible = false
	# the exit shutter is hidden in both shots so the view runs on into the Bazaar
	(_level.get_node("A2HangingDerrick/Arena/Doors/ExitDoor") as Node3D).visible = false
	if culled:
		return
	_level.set_process(false)
	for piece_name: String in Level2.PIECE_ORDER:
		var piece: Node3D = _level.get_node(piece_name) as Node3D
		piece.visible = true
		piece.process_mode = Node.PROCESS_MODE_INHERIT
	for n: Node in _level.find_children("*", "GeometryInstance3D", true, false):
		if not String(n.name).begins_with(InkHull.HULL_NAME):
			(n as GeometryInstance3D).visibility_range_end = 0.0


func _process(_delta: float) -> void:
	_frames += 1
	if _frames != 60:
		return
	var live: Array[int] = [0, 0]
	_count(_level, live)
	var budget: GDScript = load("res://tests/test_perf_budget.gd")
	var m: Dictionary = budget.call("measure_tree", _level)
	var out := FileAccess.open("res://proof_out/task-780-numbers-%s.txt" % culled, FileAccess.WRITE)
	out.store_line("NUMBERS culled=%s nodes=%d meshes=%d draw_items=%d casters=%d render_draws=%d render_objects=%d render_prims=%d" % [
		culled, live[0], live[1], m["draw_items"], m["casters"],
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	out.close()


## Nodes and mesh instances that are not under a streamed-off piece.
func _count(n: Node, live: Array[int]) -> void:
	if n is Node3D and not (n as Node3D).visible and n.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	live[0] += 1
	if n is MeshInstance3D or n is MultiMeshInstance3D:
		live[1] += 1
	for c: Node in n.get_children():
		_count(c, live)
