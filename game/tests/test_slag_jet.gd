extends RefCounted
## The boss hall's slag jet looks like the column that burns you: up at once, full height, gone when it ends.

const GEYSER := preload("res://levels/level5/l5_slag_geyser.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_jet_stands_exactly_while_the_column_burns() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var geyser: SlagGeyser = GEYSER.new()
	tree.root.add_child(geyser)
	var column := geyser.get_node(^"Column") as MeshInstance3D
	var jet := column.material_override as ShaderMaterial
	if not is_equal_approx(float(jet.get_shader_parameter(&"height_m")), geyser.column_height_m):
		fail("the jet's height must be the burning column's height")
	geyser.start()
	geyser.step(geyser.rest_s + geyser.tell_s * 0.5)
	if column.visible:
		fail("no jet during the warning")
	geyser.step(geyser.tell_s * 0.5 + geyser.active_s * 0.5)
	if not geyser.is_active() or not column.visible:
		fail("the jet must stand while the column burns")
	if not is_equal_approx(float(jet.get_shader_parameter(&"rise")), 1.0):
		fail("the jet must be at full height by the middle of the burn")
	geyser.step(geyser.active_s)
	if column.visible:
		fail("the jet must be gone after the burn")
	geyser.queue_free()
