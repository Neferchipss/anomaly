extends RefCounted

const CONNECTORS: Array[String] = [
	"res://levels/level1/l1_c1a_sunlit_ridge.tscn",
	"res://levels/level1/l1_c1b_siphon_culvert.tscn",
	"res://levels/level1/l1_c2_exit_connector.tscn",
]
const MAX_SPACING_M := 8.0
const MIN_LAMPS := 4
const DIM := 0.4
const LIT := 1.2

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_connector_has_a_lamp_trail_entry_to_exit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in CONNECTORS:
		var scene: Node3D = await _load_scene(tree, path)
		if scene == null:
			fail("failed to load %s" % path)
			continue
		var crumbs: BreadcrumbLamps = scene.get_node_or_null("BreadcrumbLamps") as BreadcrumbLamps
		if crumbs == null:
			fail("%s has no BreadcrumbLamps node" % path)
			_cleanup(tree, scene)
			continue
		var lamps: Array[Node3D] = crumbs.lamp_points()  # #1149: real lights + glow-only housings
		if lamps.size() < MIN_LAMPS:
			fail("%s has %d lamps, need >= %d" % [path, lamps.size(), MIN_LAMPS])
		var start: Vector3 = (scene.get_node("Start") as Node3D).global_position
		var end: Vector3 = (scene.get_node("End") as Node3D).global_position
		if not lamps.is_empty():
			if lamps[0].global_position.distance_to(start) > MAX_SPACING_M:
				fail("%s first lamp is more than %.0f m from Start" % [path, MAX_SPACING_M])
			if lamps[lamps.size() - 1].global_position.distance_to(end) > MAX_SPACING_M:
				fail("%s last lamp is more than %.0f m from End" % [path, MAX_SPACING_M])
		for i: int in range(1, lamps.size()):
			var gap: float = lamps[i - 1].global_position.distance_to(lamps[i].global_position)
			if gap > MAX_SPACING_M:
				fail("%s lamps %d and %d are %.2f m apart (max %.0f m)" % [path, i, i + 1, gap, MAX_SPACING_M])
		if path.contains("sunlit_ridge") or path.contains("exit_connector"):
			var real: int = 0
			for l: Node in scene.find_children("*", "Light3D", true, false):
				if l is OmniLight3D or l is SpotLight3D:
					real += 1
					var ll: Light3D = l as Light3D
					if not ll.distance_fade_enabled or ll.distance_fade_begin != 25.0 or ll.distance_fade_length != 10.0 or ll.shadow_enabled:
						fail("%s %s lacks distance fade 25/10 or has shadows" % [path, l.name])
			if real > 6:
				fail("%s has %d real lights, budget is 6" % [path, real])
		_cleanup(tree, scene)


func test_lamps_dim_at_load_lit_after_clear_and_never_cast_shadows() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in CONNECTORS:
		var scene: Node3D = await _load_scene(tree, path)
		if scene == null:
			fail("failed to load %s" % path)
			continue
		var crumbs: BreadcrumbLamps = scene.get_node_or_null("BreadcrumbLamps") as BreadcrumbLamps
		if crumbs == null:
			fail("%s has no BreadcrumbLamps node" % path)
			_cleanup(tree, scene)
			continue
		var lamps: Array[OmniLight3D] = crumbs.lamps()
		var expected_at_load: float = LIT if crumbs.arena_ids.is_empty() else DIM  # #828: C1A is always lit
		for lamp: OmniLight3D in lamps:
			if not is_equal_approx(lamp.light_energy, expected_at_load):
				fail("%s %s energy %.2f at load, expected %.1f" % [path, lamp.name, lamp.light_energy, expected_at_load])
			if lamp.shadow_enabled:
				fail("%s %s has shadows enabled" % [path, lamp.name])
		# A clear of an unrelated arena must not light the walk.
		Events.arena_cleared.emit(&"some_other_arena")
		if not crumbs.arena_ids.is_empty() and crumbs.lit:
			fail("%s lit by an unrelated arena" % path)
		for id: StringName in crumbs.arena_ids:
			Events.arena_cleared.emit(id)
			break
		if crumbs.arena_ids.is_empty():
			Events.arena_cleared.emit(&"any")
		if not crumbs.lit:
			fail("%s not lit after its arena cleared" % path)
		for i: int in range(24):
			await tree.create_timer(0.25).timeout
			if is_equal_approx(lamps[0].light_energy, LIT):
				break
		for lamp: OmniLight3D in lamps:
			if not is_equal_approx(lamp.light_energy, LIT):
				fail("%s %s energy %.2f after clear, expected %.1f" % [path, lamp.name, lamp.light_energy, LIT])
			if lamp.shadow_enabled:
				fail("%s %s has shadows enabled when lit" % [path, lamp.name])
		_cleanup(tree, scene)


func test_exit_connector_has_downward_amber_glow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree, CONNECTORS[2])
	if scene == null:
		fail("failed to load exit connector")
		return
	var glow: SpotLight3D = scene.get_node_or_null("BreadcrumbLamps/ExitGlow") as SpotLight3D
	if glow == null:
		fail("exit connector missing BreadcrumbLamps/ExitGlow")
	else:
		var forward: Vector3 = -glow.global_transform.basis.z
		if forward.dot(Vector3.DOWN) < 0.95:
			fail("ExitGlow does not point down (forward %s)" % forward)
		if glow.shadow_enabled:
			fail("ExitGlow has shadows enabled")
		if glow.light_color.r < 0.9 or glow.light_color.b < 0.8:  # #828: warm-white, not amber
			fail("ExitGlow is not warm white")
	_cleanup(tree, scene)


func _load_scene(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	for i: int in range(2):
		await tree.physics_frame
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
