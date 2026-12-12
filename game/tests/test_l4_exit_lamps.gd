extends RefCounted
## #831: each Level 4 arena has a warm-white lamp trail + ExitGlow at its exit
## that stays dim until that arena's Events.arena_cleared.

const ARENAS := {
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn": &"l4_a1_checkpoint_rampart",
	"res://levels/level4/l4_a2_killing_yard.tscn": &"l4_a2_killing_yard",
}
## A2 already has 3 lights, so its trail is 2 lamps to stay within the 6-light budget.
const LAMP_COUNT := {
	&"l4_a1_checkpoint_rampart": 4,
	&"l4_a2_killing_yard": 2,
}
const MAX_LIGHTS := 5
const DIM := 0.4
const LIT := 1.2
const GLOW_LIT := 1.4

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_lamps_dim_then_lit_on_own_arena_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var id: StringName = ARENAS[path]
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			fail("failed to load %s" % path)
			continue
		var scene: Node3D = packed.instantiate() as Node3D
		tree.root.add_child(scene)
		for i: int in range(2):
			await tree.physics_frame
		var crumbs: BreadcrumbLamps = scene.get_node_or_null("BreadcrumbLamps") as BreadcrumbLamps
		if crumbs == null:
			fail("%s has no BreadcrumbLamps" % path)
			scene.free()
			continue
		var lamps: Array[OmniLight3D] = crumbs.lamps()
		var glow: SpotLight3D = crumbs.get_node_or_null("ExitGlow") as SpotLight3D
		if lamps.size() != LAMP_COUNT[id]:
			fail("%s has %d lamps, need %d" % [path, lamps.size(), LAMP_COUNT[id]])
		if glow == null:
			fail("%s missing ExitGlow" % path)
			tree.root.remove_child(scene)
			scene.free()
			continue
		if lamps.size() + 1 > MAX_LIGHTS:
			fail("%s uses more than %d lights" % [path, MAX_LIGHTS])
		if crumbs.arena_ids != [id]:
			fail("%s arena_ids %s, expected [%s]" % [path, crumbs.arena_ids, id])
		var all_lights: Array[Light3D] = [glow]
		for l: OmniLight3D in lamps:
			all_lights.append(l)
			if absf(l.light_energy - DIM) > 0.01:
				fail("%s %s not dim before clear (%.2f)" % [path, l.name, l.light_energy])
		if glow.light_energy > 0.6:
			fail("%s ExitGlow not dim before clear" % path)
		for l: Light3D in all_lights:
			if l.shadow_enabled:
				fail("%s %s casts shadows" % [path, l.name])
			# warm white #fff4e0: not amber/orange (orange has b < 0.3)
			if l.light_color.r < 0.95 or l.light_color.g < 0.9 or l.light_color.b < 0.8:
				fail("%s %s is not warm white (%s)" % [path, l.name, l.light_color])
		Events.arena_cleared.emit(&"some_other_arena")
		if crumbs.lit:
			fail("%s lit by an unrelated arena" % path)
		Events.arena_cleared.emit(id)
		if not crumbs.lit:
			fail("%s not lit after its arena cleared" % path)
		for i: int in range(24):
			await tree.create_timer(0.25).timeout
			if absf(glow.light_energy - GLOW_LIT) < 0.01:
				break
		for l: OmniLight3D in lamps:
			if absf(l.light_energy - LIT) > 0.01:
				fail("%s %s energy %.2f after clear" % [path, l.name, l.light_energy])
		if absf(glow.light_energy - GLOW_LIT) > 0.01:
			fail("%s ExitGlow energy %.2f after clear" % [path, glow.light_energy])
		tree.root.remove_child(scene)
		scene.free()
