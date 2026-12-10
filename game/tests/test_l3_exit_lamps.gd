extends RefCounted
## #830: each Level 3 arena has one BreadcrumbLamps at its exit stub: 4 lamps + ExitGlow,
## dim until Events.arena_cleared for its id, then lit; warm-white colour.

const ARENAS := {
	"res://levels/level3/l3_a1_slanted_bazaar.tscn": &"l3_a1_slanted_bazaar",
	"res://levels/level3/l3_a2_overpass_plaza.tscn": &"l3_a2_overpass_plaza",
}
const ORANGE := Color("#ff7329")
const AMBER := Color("#ffb21f")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _glow_energy(g: BreadcrumbLamps) -> float:
	return (g.get_node("ExitGlow") as SpotLight3D).light_energy


func test_exit_lamps_dim_then_lit_on_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var id: StringName = ARENAS[path]
		var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		await tree.physics_frame
		var found: Array[BreadcrumbLamps] = []
		for c: Node in scene.find_children("*", "BreadcrumbLamps", true, false):
			found.append(c as BreadcrumbLamps)
		if found.size() != 1:
			fail("%s: expected 1 BreadcrumbLamps, got %d" % [id, found.size()])
			tree.root.remove_child(scene)
			scene.free()
			continue
		var g: BreadcrumbLamps = found[0]
		if g.lamps().size() != 4:
			fail("%s: expected 4 lamps, got %d" % [id, g.lamps().size()])
		if not (g.get_node_or_null("ExitGlow") is SpotLight3D):
			fail("%s: missing ExitGlow SpotLight3D" % id)
			tree.root.remove_child(scene)
			scene.free()
			continue
		if g.arena_ids != [id]:
			fail("%s: arena_ids wrong: %s" % [id, g.arena_ids])
		if g.lit:
			fail("%s: lit before the clear" % id)
		for l: OmniLight3D in g.lamps():
			if not is_equal_approx(l.light_energy, BreadcrumbLamps.DIM_ENERGY):
				fail("%s: %s not dim before clear (%.2f)" % [id, l.name, l.light_energy])
		if not is_equal_approx(_glow_energy(g), BreadcrumbLamps.EXIT_DIM_ENERGY):
			fail("%s: ExitGlow not dim before clear" % id)
		var lights := g.find_children("*", "Light3D", true, false)
		if lights.size() > 5:
			fail("%s: %d lights, max 5" % [id, lights.size()])
		for l: Node in lights:
			var lc: Color = (l as Light3D).light_color
			if (l as Light3D).shadow_enabled:
				fail("%s: %s casts shadows" % [id, l.name])
			for ref: Color in [ORANGE, AMBER]:
				if absf((lc.r - lc.b) - (ref.r - ref.b)) < 0.4:
					fail("%s: %s colour too orange/amber" % [id, l.name])
		Events.arena_cleared.emit(&"some_other_arena")
		if g.lit:
			fail("%s: lit by another arena" % id)
		Events.arena_cleared.emit(id)
		if not g.lit:
			fail("%s: not lit after its clear" % id)
		for i: int in range(24):
			await tree.create_timer(0.25).timeout
			if is_equal_approx(g.lamps()[0].light_energy, BreadcrumbLamps.LIT_ENERGY):
				break
		for l: OmniLight3D in g.lamps():
			if not is_equal_approx(l.light_energy, BreadcrumbLamps.LIT_ENERGY):
				fail("%s: %s not lit after clear (%.2f)" % [id, l.name, l.light_energy])
		if not is_equal_approx(_glow_energy(g), BreadcrumbLamps.EXIT_LIT_ENERGY):
			fail("%s: ExitGlow not lit after clear" % id)
		tree.root.remove_child(scene)
		scene.free()
