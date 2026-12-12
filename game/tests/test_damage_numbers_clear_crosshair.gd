extends RefCounted

const DAMAGE_NUMBERS_SCENE := preload("res://ui/damage_numbers/damage_numbers.tscn")
const DamageNumbersScript := preload("res://ui/damage_numbers/damage_numbers.gd")
const DamageNumberScript := preload("res://ui/damage_numbers/damage_number.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_numbers_never_cover_the_crosshair_at_720p() -> void:
	await _run_size(Vector2i(1280, 720))


func test_numbers_never_cover_the_crosshair_at_1440p() -> void:
	await _run_size(Vector2i(2560, 1440))


func test_popup_300px_from_centre_keeps_its_old_position() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var p := DamageNumberScript.new()
	tree.root.add_child(p)
	var centre: Vector2 = tree.root.get_visible_rect().size * 0.5
	var base: Vector2 = centre + Vector2(300.0, 0.0)
	for dir: float in [1.0, -1.0]:
		p.start_hit(1, Vector3.ZERO, 30.0, false, false, false, dir, 1.0, 1.0)
		p.update_screen_position(null, base)
		var expect: Vector2 = base + Vector2(p._scatter_x, 0.0)
		if not is_equal_approx(p.position.x, expect.x) or not is_equal_approx(p.position.y, expect.y):
			fail("far popup moved: %s expected %s" % [str(p.position), str(expect)])
	tree.root.remove_child(p)
	p.free()


func _run_size(size: Vector2i) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var sub := SubViewport.new()
	sub.size = size
	tree.root.add_child(sub)
	var world := Node3D.new()
	var dn: DamageNumbersScript = DAMAGE_NUMBERS_SCENE.instantiate() as DamageNumbersScript
	world.add_child(dn)
	sub.add_child(world)
	await tree.process_frame
	var view: Vector2 = sub.get_visible_rect().size
	var scale_f: float = minf(view.x / 1280.0, view.y / 720.0)
	var half: float = 40.0 * scale_f
	var centre: Vector2 = view * 0.5
	var box := Rect2(centre - Vector2(half, half), Vector2(half, half) * 2.0)
	var checked: int = 0
	for _round: int in 6:
		var cases: Array = [[false, false], [true, false], [true, true]]
		for c: Array in cases:
			var target := Node3D.new()
			world.add_child(target)
			Events.hit_landed.emit(target, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 40.0, c[0], c[1])
		var guard: int = 0
		while not dn.get_active_numbers().is_empty() and guard < 40:
			for p: DamageNumberScript in dn.get_active_numbers():
				if not p.visible:
					continue
				checked += 1
				if p.get_screen_rect().intersects(box):
					fail("%s: style %d covers clear box at t=%.2f rect=%s" % [str(view), p.style, p.elapsed_s, str(p.get_screen_rect())])
			dn.advance(0.05)
			guard += 1
	if view != Vector2(size):
		fail("viewport is %s, wanted %s" % [str(view), str(size)])
	if checked == 0:
		fail("%s: no popups were checked" % str(view))
	tree.root.remove_child(sub)
	sub.free()
