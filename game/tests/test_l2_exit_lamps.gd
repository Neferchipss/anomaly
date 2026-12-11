extends RefCounted
## #829: each Level 2 arena has a BreadcrumbLamps trail at its exit stub that is
## dim until Events.arena_cleared for that arena, then lit, in warm-white.

const PATHS: Array[String] = [
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
]
const IDS: Array[StringName] = [&"l2_a1_crusher_pit", &"l2_a2_hanging_derrick"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _warm_white(c: Color) -> bool:
	return c.r > 0.95 and c.g > 0.9 and c.b > 0.8 and c.b < 0.95


func test_exit_lamps_dim_then_lit_on_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for n: int in range(PATHS.size()):
		var path: String = PATHS[n]
		var id: StringName = IDS[n]
		var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		await tree.process_frame
		var crumbs: BreadcrumbLamps = scene.get_node_or_null("BreadcrumbLamps") as BreadcrumbLamps
		if crumbs == null:
			fail("%s: no BreadcrumbLamps" % path)
			_free(tree, scene)
			continue
		if crumbs.arena_ids.size() != 1 or crumbs.arena_ids[0] != id:
			fail("%s: arena_ids is %s" % [path, crumbs.arena_ids])
		var lamps: Array[OmniLight3D] = crumbs.lamps()
		if lamps.size() != 4:
			fail("%s: %d lamps, need 4" % [path, lamps.size()])
		var glow: SpotLight3D = crumbs.get_node_or_null("ExitGlow") as SpotLight3D
		if glow == null:
			fail("%s: no ExitGlow" % path)
		var all: Array[Light3D] = []
		for l: OmniLight3D in lamps:
			all.append(l)
		if glow != null:
			all.append(glow)
		for l: Light3D in all:
			if l.light_energy > 0.6:
				fail("%s: %s not dim before clear (%.2f)" % [path, l.name, l.light_energy])
			if not _warm_white(l.light_color):
				fail("%s: %s colour %s is not warm white" % [path, l.name, l.light_color])
			if l.shadow_enabled:
				fail("%s: %s has shadows" % [path, l.name])
		Events.arena_cleared.emit(&"some_other_arena")
		if crumbs.lit:
			fail("%s: lit by another arena's clear" % path)
		Events.arena_cleared.emit(id)
		if not crumbs.lit:
			fail("%s: not lit after its arena cleared" % path)
		for i: int in range(24):
			await tree.create_timer(0.25).timeout
			if all[0].light_energy > 1.0:
				break
		for l: Light3D in all:
			if l.light_energy < 1.0:
				fail("%s: %s not lit after clear (%.2f)" % [path, l.name, l.light_energy])
		_free(tree, scene)


func _free(tree: SceneTree, n: Node) -> void:
	if n.get_parent() == tree.root:
		tree.root.remove_child(n)
	n.free()
