extends RefCounted
var _failed: Array[String] = []
func fail(m: String) -> void:
	_failed.append(m)
func _dump(P, n: Node, depth: int) -> void:
	var t: int = P.measure_tree(n)["tris"]
	if t < 1500:
		return
	print("T ", "  ".repeat(depth), n.name, " ", t, " ", n.scene_file_path)
	if depth < 4:
		for c in n.get_children():
			_dump(P, c, depth + 1)
func test_tris() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var P := load("res://tests/test_perf_budget.gd")
	var inst: Node = (load("res://levels/level4/level_4.tscn") as PackedScene).instantiate()
	inst.get_node("L4Ledger").free()
	tree.root.add_child(inst)
	await tree.process_frame
	await tree.process_frame
	_dump(P, inst, 0)
