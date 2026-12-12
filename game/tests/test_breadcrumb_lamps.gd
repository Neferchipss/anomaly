extends RefCounted
## #828: empty arena_ids = lit at _ready; an arena id = dim until its clear;
## lamp colours are warm-white (not orange/amber); C1A is lit on load.

const C1A := "res://levels/level1/l1_c1a_sunlit_ridge.tscn"
const SCRIPT_PATH := "res://levels/level1/breadcrumb_lamps.gd"
const ORANGE := Color("#ff7329")
const AMBER := Color("#ffb21f")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _make(ids: Array[StringName]) -> BreadcrumbLamps:
	var tree := Engine.get_main_loop() as SceneTree
	var g := BreadcrumbLamps.new()
	g.arena_ids = ids
	for i: int in range(3):
		var l := OmniLight3D.new()
		l.position = Vector3(0, 0.9, -3.0 * i)
		g.add_child(l)
	tree.root.add_child(g)
	if not g.is_node_ready():  # the root defers _ready while the runner is still adding tests
		await tree.process_frame
	return g


func _free(g: Node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.remove_child(g)
	g.free()


func test_empty_arena_ids_is_lit_at_ready() -> void:
	var g := await _make([] as Array[StringName])
	if not g.lit:
		fail("empty arena_ids group not lit at _ready")
	for l: OmniLight3D in g.lamps():
		if not is_equal_approx(l.light_energy, BreadcrumbLamps.LIT_ENERGY):
			fail("lamp energy %.2f at _ready, expected lit" % l.light_energy)
	_free(g)


func test_arena_id_is_dim_until_its_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var g := await _make([&"arena_x"] as Array[StringName])
	if g.lit:
		fail("group with arena id lit at _ready")
	for l: OmniLight3D in g.lamps():
		if not is_equal_approx(l.light_energy, BreadcrumbLamps.DIM_ENERGY):
			fail("lamp energy %.2f at _ready, expected dim" % l.light_energy)
	Events.arena_cleared.emit(&"other")
	if g.lit:
		fail("lit by an unrelated arena")
	Events.arena_cleared.emit(&"arena_x")
	if not g.lit:
		fail("not lit after its arena cleared")
	for i: int in range(24):
		await tree.create_timer(0.25).timeout
		if is_equal_approx(g.lamps()[0].light_energy, BreadcrumbLamps.LIT_ENERGY):
			break
	if not is_equal_approx(g.lamps()[0].light_energy, BreadcrumbLamps.LIT_ENERGY):
		fail("lamp did not reach lit energy after the clear")
	_free(g)


func test_lamp_colours_are_not_orange_or_amber() -> void:
	var c: Color = BreadcrumbLamps.LAMP_COLOR
	# Warm white: blue stays high, so red minus blue is small. Orange is 0.65, amber 0.77.
	var spread: float = c.r - c.b
	for ref: Color in [ORANGE, AMBER]:
		var ref_spread: float = ref.r - ref.b
		if absf(spread - ref_spread) < 0.4:
			fail("LAMP_COLOR r-b %.2f too close to %s (%.2f)" % [spread, ref.to_html(false), ref_spread])
	var g := await _make([&"a"] as Array[StringName])
	for l: OmniLight3D in g.lamps():
		if absf((l.light_color.r - l.light_color.b) - spread) > 0.01:
			fail("lamp light_color not LAMP_COLOR")
		var mat := l.get_node("Housing").material_override as StandardMaterial3D
		if absf((mat.emission.r - mat.emission.b) - spread) > 0.01:
			fail("housing emission not LAMP_COLOR")
	_free(g)
	var src: String = FileAccess.get_file_as_string(SCRIPT_PATH)
	if src.count("Color(") + src.count("Color.from") > 1 or src.contains("ff7329") or src.contains("ffb21f"):
		fail("script has colour literals besides the one LAMP_COLOR constant")


func test_c1a_lamps_all_lit_on_load() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(C1A) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await tree.physics_frame
	var crumbs := scene.get_node("BreadcrumbLamps") as BreadcrumbLamps
	if crumbs.lamps().size() < 4:
		fail("C1A has too few lamps")
	if not crumbs.lit:
		fail("C1A BreadcrumbLamps not lit on load")
	for l: OmniLight3D in crumbs.lamps():
		if not is_equal_approx(l.light_energy, BreadcrumbLamps.LIT_ENERGY):
			fail("C1A %s not lit on load (%.2f)" % [l.name, l.light_energy])
	tree.root.remove_child(scene)
	scene.free()
