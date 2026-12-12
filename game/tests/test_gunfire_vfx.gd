extends RefCounted

const VFX_SCENE := preload("res://vfx/gunfire/gunfire_vfx.tscn")
const GunfireVfxScript := preload("res://vfx/gunfire/gunfire_vfx.gd")
const TEST_ARENA_SCENE := preload("res://levels/test/test_arena.tscn")
const PLAYER_SCENE := preload("res://player/player.tscn")
const DUMMY_SCENE := preload("res://weapons/dev/target_dummy.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _mount_vfx() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0.24, 1.5, -0.9)
	root.add_child(muzzle)
	var vfx: GunfireVfxScript = VFX_SCENE.instantiate() as GunfireVfxScript
	root.add_child(vfx)
	tree.root.add_child(root)
	vfx.set_muzzle(muzzle)
	return {"tree": tree, "root": root, "muzzle": muzzle, "vfx": vfx}


func _unmount(ctx: Dictionary) -> void:
	var tree: SceneTree = ctx["tree"]
	var root: Node = ctx["root"]
	if is_instance_valid(root):
		if root.is_inside_tree():
			tree.root.remove_child(root)
		root.free()


func test_muzzle_flash_differs_per_mode_and_snaps_off() -> void:
	var ctx: Dictionary = _mount_vfx()
	var tree: SceneTree = ctx["tree"]
	var vfx: GunfireVfxScript = ctx["vfx"]
	var muzzle: Marker3D = ctx["muzzle"]

	# Pistol
	Events.weapon_fired.emit(&"pistol", Vector3(0, 1.7, 0), Vector3.FORWARD)
	if not vfx.is_muzzle_flash_active():
		fail("pistol weapon_fired did not activate muzzle flash")
	var pistol_scale: Vector3 = vfx.get_last_muzzle_scale()
	var rig: Node3D = vfx.get_node("MuzzleFlashRig") as Node3D
	if rig.global_position.distance_to(muzzle.global_position) > 0.01:
		fail("muzzle flash did not align to Muzzle marker (got %s vs %s)" % [rig.global_position, muzzle.global_position])

	# First _process renders frame 0 even on a hitch; subsequent 3 frames (> 50 ms) extinguish cleanly.
	vfx._process(0.016)
	if not vfx.is_muzzle_flash_active():
		fail("pistol muzzle flash should still be active on frame 0")
	vfx._process(0.06)
	if vfx.is_muzzle_flash_active():
		fail("pistol muzzle flash did not extinguish after its 3-frame lifetime")

	# Rifle (smaller than pistol)
	Events.weapon_fired.emit(&"rifle", Vector3(0, 1.7, 0), Vector3.FORWARD)
	var rifle_scale: Vector3 = vfx.get_last_muzzle_scale()
	if rifle_scale.x >= pistol_scale.x:
		fail("rifle muzzle flash width (%s) should be smaller than pistol (%s)" % [rifle_scale.x, pistol_scale.x])

	vfx._process(0.016)
	vfx._process(0.04)
	if vfx.is_muzzle_flash_active():
		fail("rifle muzzle flash did not extinguish within 2-frame lifetime")

	# Volley (wider than pistol)
	Events.weapon_fired.emit(&"volley", Vector3(0, 1.7, 0), Vector3.FORWARD)
	var volley_scale: Vector3 = vfx.get_last_muzzle_scale()
	if volley_scale.x <= pistol_scale.x * 1.4:
		fail("volley muzzle flash width (%s) should be much wider than pistol (%s)" % [volley_scale.x, pistol_scale.x])

	await tree.process_frame
	_unmount(ctx)


func test_tracers_handle_single_shots_and_volley_pellets() -> void:
	var ctx: Dictionary = _mount_vfx()
	var tree: SceneTree = ctx["tree"]
	var vfx: GunfireVfxScript = ctx["vfx"]

	# Single pistol shot + hit on same physics frame -> 1 tracer total (clamped, not duplicated).
	Events.weapon_fired.emit(&"pistol", Vector3(0, 1.7, 0), Vector3.FORWARD)
	Events.hit_landed.emit(null, Vector3(0, 1.7, -8), Vector3.BACK, 0.0, false, false)
	if vfx.get_active_tracer_count() != 1:
		fail("expected 1 tracer for pistol shot + hit, got %d" % vfx.get_active_tracer_count())

	vfx.clear_all()
	await tree.physics_frame

	# Volley shot: 1 weapon_fired + 8 pellet hit_landed calls -> 8 active tracers!
	Events.weapon_fired.emit(&"volley", Vector3(0, 1.7, 0), Vector3.FORWARD)
	for i: int in range(8):
		Events.hit_landed.emit(null, Vector3(-0.7 + float(i) * 0.2, 1.7, -8.0), Vector3.BACK, 0.0, false, false)
	if vfx.get_active_tracer_count() != 8:
		fail("expected 8 pellet tracers for volley shot, got %d" % vfx.get_active_tracer_count())

	_unmount(ctx)


func test_world_vs_damageable_impacts_are_distinct() -> void:
	var ctx: Dictionary = _mount_vfx()
	var vfx: GunfireVfxScript = ctx["vfx"]

	# World hit (damage == 0): sparks/dust + comic bullet hole decal, zero damageable bursts.
	Events.hit_landed.emit(null, Vector3(0, 1.5, -6), Vector3.BACK, 0.0, false, false)
	if vfx.get_active_decal_count() != 1:
		fail("world hit should spawn 1 comic bullet hole decal, got %d" % vfx.get_active_decal_count())
	if vfx.get_active_world_particle_count() <= 0:
		fail("world hit should spawn sparks/debris particles")
	if vfx.get_active_damageable_burst_count() != 0:
		fail("world hit should not spawn damageable impact bursts")

	vfx.clear_all()

	# Damageable hit (damage > 0): meatier burst (starburst + ring + shards), zero bullet hole decals.
	Events.hit_landed.emit(null, Vector3(0, 1.5, -6), Vector3.BACK, 30.0, false, false)
	if vfx.get_active_decal_count() != 0:
		fail("damageable hit should not stamp a world bullet hole decal, got %d" % vfx.get_active_decal_count())
	if vfx.get_active_damageable_burst_count() < 11:
		fail("damageable hit should spawn starburst + shock ring + meaty shards, got %d" % vfx.get_active_damageable_burst_count())
	if vfx.get_active_world_particle_count() != 0:
		fail("damageable hit should not spawn world dust/sparks")

	vfx.clear_all()

	# Contract damage: parent node with a direct child `Damageable` triggers Damageable impact even when damage == 0.
	var enemy_stub := Node3D.new()
	var dmg_stub := Node.new()
	dmg_stub.name = "Damageable"
	var stub_script := GDScript.new()
	stub_script.source_code = "extends Node\nfunc apply_damage(_a: float, _s: Node, _w := false) -> float:\n\treturn 0.0\n"
	stub_script.reload()
	dmg_stub.set_script(stub_script)
	enemy_stub.add_child(dmg_stub)
	Events.hit_landed.emit(enemy_stub, Vector3(0, 1.5, -6), Vector3.BACK, 0.0, false, false)
	if vfx.get_active_damageable_burst_count() < 11 or vfx.get_active_decal_count() != 0:
		fail("target with direct Damageable child should trigger Damageable burst, not world decal")
	enemy_stub.free()

	_unmount(ctx)


func test_short_effects_survive_spawn_hitch_frame() -> void:
	var ctx: Dictionary = _mount_vfx()
	var vfx: GunfireVfxScript = ctx["vfx"]

	Events.weapon_fired.emit(&"rifle", Vector3(0, 1.7, 0), Vector3.FORWARD)
	Events.hit_landed.emit(null, Vector3(0, 1.5, -6), Vector3.BACK, 12.0, false, false)

	# Simulate a large hitch frame (150 ms) immediately after spawn: frame 0 must still render!
	vfx._process(0.15)
	if not vfx.is_muzzle_flash_active():
		fail("rifle muzzle flash expired before rendering on a 150ms spawn hitch frame")
	if vfx.get_active_tracer_count() != 1:
		fail("tracer expired before rendering on a 150ms spawn hitch frame")
	if vfx.get_active_damageable_burst_count() < 11:
		fail("damageable burst expired before rendering on a 150ms spawn hitch frame")

	# Next frame after showing frame 0 cleanly expires the short-lived flash and tracer.
	vfx._process(0.15)
	if vfx.is_muzzle_flash_active():
		fail("rifle muzzle flash did not expire after its visible frame")
	if vfx.get_active_tracer_count() != 0:
		fail("tracer did not expire after its visible frame")

	_unmount(ctx)


func test_pooled_zero_node_allocations_and_sleeps_when_idle() -> void:
	var ctx: Dictionary = _mount_vfx()
	var vfx: GunfireVfxScript = ctx["vfx"]

	var initial_children: int = vfx.get_child_count()
	var initial_total_nodes: int = _count_subtree_nodes(vfx)

	# Fire 120 rapid shots (exceeding every pool's capacity) with alternating world and damageable hits.
	for i: int in range(120):
		Events.weapon_fired.emit(&"rifle", Vector3(0, 1.7, 0), Vector3.FORWARD)
		var dmg: float = 12.0 if (i % 3 == 0) else 0.0
		Events.hit_landed.emit(null, Vector3(float(i % 5) * 0.2, 1.5, -8.0), Vector3.BACK, dmg, (i % 9 == 0), false)
		vfx._process(0.016)

	var after_children: int = vfx.get_child_count()
	var after_total_nodes: int = _count_subtree_nodes(vfx)
	if after_children != initial_children or after_total_nodes != initial_total_nodes:
		fail("pooled VFX allocated nodes during firing (before=%d/%d after=%d/%d)" % [
			initial_children, initial_total_nodes, after_children, after_total_nodes
		])

	if vfx.get_active_decal_count() > vfx.decal_pool_size:
		fail("decal pool exceeded capacity (%d > %d)" % [vfx.get_active_decal_count(), vfx.decal_pool_size])
	if vfx.get_active_tracer_count() > vfx.tracer_pool_size:
		fail("tracer pool exceeded capacity (%d > %d)" % [vfx.get_active_tracer_count(), vfx.tracer_pool_size])

	# Step past decal lifetime so all pools expire and `_process` disables itself.
	for _step: int in range(20):
		vfx._process(1.0)
	if vfx.is_processing():
		fail("GunfireVfx did not disable _process() once all pooled effects expired")

	_unmount(ctx)


func test_full_auto_rifle_in_test_arena_holds_60fps_budget() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var arena: Node3D = TEST_ARENA_SCENE.instantiate() as Node3D
	var player: CharacterBody3D = PLAYER_SCENE.instantiate() as CharacterBody3D
	var dummy: StaticBody3D = DUMMY_SCENE.instantiate() as StaticBody3D
	var vfx: GunfireVfxScript = VFX_SCENE.instantiate() as GunfireVfxScript

	root.add_child(arena)
	root.add_child(player)
	root.add_child(dummy)
	root.add_child(vfx)

	player.position = Vector3(0.0, 0.0, 16.0)
	dummy.position = Vector3(0.0, 0.0, 8.0)

	tree.root.add_child(root)
	# Let CSG arena collision register.
	for _i: int in range(4):
		await tree.physics_frame

	var gun: Node3D = player.get_node("Camera/MultiF") as Node3D
	var muzzle: Marker3D = player.get_node("Camera/MultiF/Muzzle") as Marker3D
	vfx.set_muzzle(muzzle)
	gun.call(&"set_mode", &"rifle")

	var shots_fired: Array[int] = [0]
	var count_cb: Callable = func(_m: StringName, _o: Vector3, _d: Vector3) -> void:
		shots_fired[0] += 1
	Events.weapon_fired.connect(count_cb)

	Input.action_press(&"fire")
	var vfx_work_us: int = 0
	const TICKS := 120
	for _t: int in range(TICKS):
		await tree.physics_frame
		var step_start: int = Time.get_ticks_usec()
		vfx._process(1.0 / 60.0)
		vfx_work_us += Time.get_ticks_usec() - step_start
	Input.action_release(&"fire")
	Events.weapon_fired.disconnect(count_cb)

	var avg_vfx_ms: float = (float(vfx_work_us) / 1000.0) / float(TICKS)
	print("[test_gunfire_vfx] full-auto rifle in test_arena: shots=%d ticks=%d avg_vfx_cpu_ms=%.4f (60fps budget=16.67ms)" % [
		shots_fired[0], TICKS, avg_vfx_ms
	])

	if shots_fired[0] < 15:
		fail("expected >=15 full-auto rifle shots over 2s, got %d" % shots_fired[0])
	if avg_vfx_ms >= 2.0:
		fail("GunfireVfx CPU step exceeded 2.0 ms VFX budget: %.4f ms/frame" % avg_vfx_ms)

	tree.root.remove_child(root)
	root.free()


func _count_subtree_nodes(node: Node) -> int:
	var count: int = 1
	for child: Node in node.get_children():
		count += _count_subtree_nodes(child)
	return count


## Swaps in a stub scene the way a level change does, then puts the test runner's scene back.
func _change_scene(tree: SceneTree) -> void:
	var previous: Node = tree.current_scene
	var stub := Node3D.new()
	tree.change_scene_to_node(stub)
	await tree.scene_changed
	await tree.process_frame
	if is_instance_valid(previous) and previous.is_inside_tree():
		tree.current_scene = previous
	if is_instance_valid(stub):
		if stub.is_inside_tree():
			stub.get_parent().remove_child(stub)
		stub.free()


func test_scene_change_and_restart_leave_no_bullet_holes() -> void:
	var ctx: Dictionary = _mount_vfx()
	var tree: SceneTree = ctx["tree"]
	var vfx: GunfireVfxScript = ctx["vfx"]

	Events.hit_landed.emit(null, Vector3(0, 1.5, -6), Vector3.BACK, 0.0, false, false)
	Events.hit_landed.emit(null, Vector3(0.4, 1.5, -6), Vector3.BACK, 0.0, false, false)
	if vfx.get_active_decal_count() != 2:
		fail("setup should leave 2 bullet holes, got %d" % vfx.get_active_decal_count())
	await _change_scene(tree)
	if vfx.get_active_decal_count() != 0 or vfx.get_active_world_particle_count() != 0:
		fail("a new scene should start with no bullet holes or sparks (holes=%d particles=%d)" % [
			vfx.get_active_decal_count(), vfx.get_active_world_particle_count()])

	Events.hit_landed.emit(null, Vector3(0, 1.5, -6), Vector3.BACK, 0.0, false, false)
	if vfx.get_active_decal_count() != 1:
		fail("bullet holes should still stamp after a scene change, got %d" % vfx.get_active_decal_count())
	Events.restart_requested.emit()
	if vfx.get_active_decal_count() != 0:
		fail("a same-scene restart should clear bullet holes, got %d" % vfx.get_active_decal_count())

	_unmount(ctx)
