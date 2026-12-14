extends RefCounted
## #2030: every scrap-metal plate behind a HUD container covers the whole container, so the bolts and
## edges stay off the text. Low health grows the health plate, flickers its cells and has no red.

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_plates_cover_their_containers() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	tree.root.add_child(view)
	var hud: Node = HUD.instantiate()
	view.add_child(hud)
	await tree.process_frame
	Events.player_health_changed.emit(18.0, 100.0)
	Events.satchels_changed.emit(2)
	Events.boss_started.emit([4, 3, 2] as Array[int])
	for i: int in range(4):
		await tree.process_frame

	var checked: int = 0
	for node: Node in _plates(hud):
		var plate := node as HudPlate
		if plate == null or not (plate.get_parent() is Container):
			continue
		var target := plate.get_parent() as Control
		if not target.is_visible_in_tree():
			continue
		checked += 1
		if not plate.position.is_zero_approx() or not plate.size.is_equal_approx(target.size):
			fail("%s plate %s does not cover its %s" % [target.name, plate.get_rect(), target.size])
	if checked < 4:
		fail("expected at least 4 visible plates, checked %d" % checked)

	var health := hud.get_node("Root/HealthPanel") as HealthPanel
	if not health.is_low() or health.scale.x <= 1.0:
		fail("18 health must grow the health plate (scale %s)" % health.scale)
	var flash: Color = health.flash_color()
	if flash.r > flash.g * 1.3:
		fail("low health must not flash red, got %s" % flash)

	Events.boss_defeated.emit()
	Events.player_health_changed.emit(100.0, 100.0)
	tree.root.remove_child(view)
	view.free()


## `test_hud_layout.gd`'s overlap and clear-centre check at the task's two wider window sizes.
func test_no_overlap_at_1080p_and_ultrawide() -> void:
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		var layout: RefCounted = (load("res://tests/test_hud_layout.gd") as GDScript).new()
		await layout.call(&"_check", size)
		for message: String in layout.get(&"_failed"):
			fail("%s: %s" % [size, message])


## Plates are internal children, which `find_children` skips.
func _plates(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in node.get_children(true):
		if child is HudPlate:
			found.append(child)
		found.append_array(_plates(child))
	return found
