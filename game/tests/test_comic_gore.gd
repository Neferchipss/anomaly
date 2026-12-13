extends RefCounted

const GORE_SCENE := preload("res://vfx/gore/gore_vfx.tscn")
const GoreVfxScript := preload("res://vfx/gore/gore_vfx.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _mount_gore(with_room: bool = false) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	if with_room:
		root.add_child(_make_box(Vector3(30.0, 1.0, 30.0), Vector3(0.0, -0.5, 0.0)))
		root.add_child(_make_box(Vector3(10.0, 6.0, 0.5), Vector3(0.0, 3.0, -2.0)))
	var gore: GoreVfxScript = GORE_SCENE.instantiate() as GoreVfxScript
	root.add_child(gore)
	tree.root.add_child(root)
	return {"tree": tree, "root": root, "gore": gore}


func _unmount(ctx: Dictionary) -> void:
	var tree: SceneTree = ctx["tree"]
	var root: Node = ctx["root"]
	if is_instance_valid(root):
		if root.is_inside_tree():
			tree.root.remove_child(root)
		root.free()


func _make_box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.position = at
	return body


func _count_nodes(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children():
		total += _count_nodes(child)
	return total


func test_hit_landed_spawns_splat_burst_and_weakpoint_amber_tint() -> void:
	var orig_enabled: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = true
	var ctx: Dictionary = _mount_gore(false)
	var gore: GoreVfxScript = ctx["gore"]

	# Zero-damage world hit must never spawn gore.
	Events.hit_landed.emit(null, Vector3(0.0, 1.5, 0.0), Vector3.BACK, 0.0, false, false)
	if gore.get_active_splat_count() != 0 or gore.get_active_droplet_count() != 0:
		fail("zero-damage hit spawned gore (splats=%d drops=%d)" % [
			gore.get_active_splat_count(), gore.get_active_droplet_count()
		])

	# Body hit (damage > 0): crimson ink-splat burst + droplets.
	Events.hit_landed.emit(null, Vector3(0.0, 1.5, 0.0), Vector3.BACK, 30.0, false, false)
	if gore.get_active_splat_count() != 1:
		fail("expected 1 ink-splat burst on body hit, got %d" % gore.get_active_splat_count())
	if gore.get_active_droplet_count() < Tune.data.gore_droplets_per_hit:
		fail("expected >= %d ink droplets on body hit, got %d" % [
			Tune.data.gore_droplets_per_hit, gore.get_active_droplet_count()
		])
	var body_col: Color = gore.get_last_splat_color()
	if body_col.r < 0.5 or body_col.g > 0.3:
		fail("body hit ink-splat should be crimson, got %s" % str(body_col))

	# Weakpoint hit: amber-tinted ink-splat (#ffb21f).
	Events.hit_landed.emit(null, Vector3(0.5, 1.8, 0.0), Vector3.BACK, 75.0, true, false)
	var wp_col: Color = gore.get_last_splat_color()
	if wp_col.r < 0.9 or wp_col.g < 0.55 or wp_col.b > 0.3:
		fail("weakpoint hit ink-splat should be amber-tinted, got %s" % str(wp_col))

	# Frame-0 hitch guard: a large first _process delta still keeps freshly spawned splat visible.
	gore._process(0.15)
	if gore.get_active_splat_count() < 2:
		fail("ink-splat expired on frame-0 hitch before rendering")

	# Stepping past lifetimes expires bursts and sleeps _process.
	for _i: int in range(6):
		gore._process(0.15)
	if gore.get_active_splat_count() != 0 or gore.get_active_droplet_count() != 0:
		fail("hit splats/droplets did not expire (splats=%d drops=%d)" % [
			gore.get_active_splat_count(), gore.get_active_droplet_count()
		])
	if gore.is_processing():
		fail("GoreVfx did not disable _process() when idle")

	Tune.data.gore_enabled = orig_enabled
	_unmount(ctx)


func test_enemy_killed_stamps_pooled_decals_with_max_limit_and_fade() -> void:
	var orig_enabled: bool = Tune.data.gore_enabled
	var orig_max: int = Tune.data.gore_decal_max
	var orig_life: float = Tune.data.gore_decal_life_s
	var orig_fade: float = Tune.data.gore_decal_fade_s

	Tune.data.gore_enabled = true
	Tune.data.gore_decal_max = 4
	Tune.data.gore_decal_life_s = 2.0
	Tune.data.gore_decal_fade_s = 0.5

	var ctx: Dictionary = _mount_gore(true)
	var tree: SceneTree = ctx["tree"]
	var root: Node3D = ctx["root"]
	var gore: GoreVfxScript = ctx["gore"]
	await tree.physics_frame
	await tree.physics_frame

	var initial_nodes: int = _count_nodes(gore)
	if gore.get_decal_node_count() != 4:
		fail("expected 4 pre-allocated Decal nodes for gore_decal_max=4, got %d" % gore.get_decal_node_count())

	# Trigger 10 kills near floor + wall; pool must cap at gore_decal_max=4 with zero allocations.
	for k: int in range(10):
		var dummy := Node3D.new()
		dummy.position = Vector3(float(k % 3) * 0.4, 0.0, -0.8)
		root.add_child(dummy)
		Events.hit_landed.emit(dummy, dummy.global_position + Vector3(0.0, 1.2, 0.0), Vector3.BACK, 20.0, false, false)
		Events.enemy_killed.emit(dummy, false)
		root.remove_child(dummy)
		dummy.free()
		if gore.get_active_decal_count() > 4:
			fail("active decals (%d) exceeded gore_decal_max (4) on kill %d" % [gore.get_active_decal_count(), k])

	if gore.get_active_decal_count() != 4:
		fail("expected saturated decal pool of 4 active decals, got %d" % gore.get_active_decal_count())
	if _count_nodes(gore) != initial_nodes:
		fail("Decal pool allocated nodes during kills (before=%d after=%d)" % [initial_nodes, _count_nodes(gore)])

	# Before gore_decal_life_s (1.0 s < 2.0 s): decals stay at full opacity.
	gore._process(1.0)
	if gore.get_decal_max_alpha() < 0.99:
		fail("decals faded prematurely before gore_decal_life_s (alpha=%.2f)" % gore.get_decal_max_alpha())

	# Past gore_decal_life_s, halfway through gore_decal_fade_s (2.25 s): alpha fades smoothly.
	gore._process(1.25)
	var mid_alpha: float = gore.get_decal_max_alpha()
	if mid_alpha <= 0.05 or mid_alpha >= 0.95:
		fail("expected decals mid-fade after gore_decal_life_s, got alpha=%.2f" % mid_alpha)

	# Past life + fade (2.75 s): all decals expire cleanly.
	gore._process(0.5)
	if gore.get_active_decal_count() != 0:
		fail("decals did not finish fading out (still active=%d)" % gore.get_active_decal_count())

	Tune.data.gore_enabled = orig_enabled
	Tune.data.gore_decal_max = orig_max
	Tune.data.gore_decal_life_s = orig_life
	Tune.data.gore_decal_fade_s = orig_fade
	_unmount(ctx)


func test_gibs_trigger_on_weakpoint_or_big_damage_and_respect_pool_and_physics() -> void:
	var orig_enabled: bool = Tune.data.gore_enabled
	var orig_thresh: float = Tune.data.gore_gib_damage_threshold
	var orig_pool: int = Tune.data.gore_gib_pool_max
	var orig_life: float = Tune.data.gore_gib_life_s
	var orig_fade: float = Tune.data.gore_gib_fade_s

	Tune.data.gore_enabled = true
	Tune.data.gore_gib_damage_threshold = 60.0
	Tune.data.gore_gib_pool_max = 10
	Tune.data.gore_gib_life_s = 1.5
	Tune.data.gore_gib_fade_s = 0.5

	var ctx: Dictionary = _mount_gore(true)
	var tree: SceneTree = ctx["tree"]
	var root: Node3D = ctx["root"]
	var gore: GoreVfxScript = ctx["gore"]
	await tree.physics_frame
	await tree.physics_frame

	var initial_nodes: int = _count_nodes(gore)

	# 1. Small non-weakpoint kill (< threshold) -> 0 gibs.
	var enemy_small := Node3D.new()
	enemy_small.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(enemy_small)
	Events.hit_landed.emit(enemy_small, Vector3(0.0, 1.2, 0.0), Vector3.BACK, 20.0, false, false)
	Events.enemy_killed.emit(enemy_small, false)
	if gore.get_active_gib_count() != 0 or gore.get_last_gib_burst_count() != 0:
		fail("small body kill (< threshold) should not burst gibs (got %d)" % gore.get_active_gib_count())

	# 2. Weakpoint kill (even with lower damage) -> 4-8 gibs.
	var enemy_wp := Node3D.new()
	enemy_wp.position = Vector3(1.0, 0.0, 0.0)
	root.add_child(enemy_wp)
	Events.hit_landed.emit(enemy_wp, Vector3(1.0, 1.5, 0.0), Vector3.BACK, 25.0, true, false)
	Events.enemy_killed.emit(enemy_wp, true)
	var wp_gibs: int = gore.get_last_gib_burst_count()
	if wp_gibs < 4 or wp_gibs > 8:
		fail("weakpoint kill should burst 4-8 gibs, got %d" % wp_gibs)
	if gore.get_active_gib_count() != wp_gibs:
		fail("expected %d active gibs after weakpoint kill, got %d" % [wp_gibs, gore.get_active_gib_count()])

	# Verify gib physics actually moves chunks over physics ticks.
	var start_gib_pos: Vector3 = gore.get_any_active_gib_position()
	for _t: int in range(10):
		gore._physics_process(1.0 / 60.0)
	var moved_gib_pos: Vector3 = gore.get_any_active_gib_position()
	if start_gib_pos.distance_to(moved_gib_pos) < 0.05:
		fail("gib physics did not move chunk (start=%s after=%s)" % [start_gib_pos, moved_gib_pos])

	# 3. High-damage body kill (>= gore_gib_damage_threshold) -> 4-8 gibs.
	gore.clear_all()
	var enemy_big := Node3D.new()
	enemy_big.position = Vector3(-1.0, 0.0, 0.0)
	root.add_child(enemy_big)
	Events.hit_landed.emit(enemy_big, Vector3(-1.0, 1.1, 0.0), Vector3.BACK, 60.0, false, false)
	Events.enemy_killed.emit(enemy_big, false)
	var big_gibs: int = gore.get_last_gib_burst_count()
	if big_gibs < 4 or big_gibs > 8:
		fail("high-damage kill (>= threshold) should burst 4-8 gibs, got %d" % big_gibs)

	# 4. Same-frame multi-pellet volley kill (6 x 14 = 84 >= 60) -> 4-8 gibs.
	gore.clear_all()
	var enemy_volley := Node3D.new()
	enemy_volley.position = Vector3(0.0, 0.0, 1.0)
	root.add_child(enemy_volley)
	for _p: int in range(6):
		Events.hit_landed.emit(enemy_volley, Vector3(0.0, 1.2, 1.0), Vector3.BACK, 14.0, false, false)
	Events.enemy_killed.emit(enemy_volley, false)
	var volley_gibs: int = gore.get_last_gib_burst_count()
	if volley_gibs < 4 or volley_gibs > 8:
		fail("multi-pellet volley kill should accumulate damage and burst 4-8 gibs, got %d" % volley_gibs)

	# 5. Pool limit: 5 consecutive big kills must never exceed gore_gib_pool_max=10 or allocate nodes.
	for _k: int in range(5):
		Events.hit_landed.emit(enemy_big, Vector3(-1.0, 1.1, 0.0), Vector3.BACK, 120.0, false, false)
		Events.enemy_killed.emit(enemy_big, false)
		if gore.get_active_gib_count() > 10:
			fail("active gibs (%d) exceeded gore_gib_pool_max (10)" % gore.get_active_gib_count())

	if _count_nodes(gore) != initial_nodes:
		fail("gib pool allocated nodes during kills (before=%d after=%d)" % [initial_nodes, _count_nodes(gore)])

	# 6. Fade & expiry: stepping past life * 1.15 + fade removes all gibs.
	for _s: int in range(10):
		gore._process(0.5)
	if gore.get_active_gib_count() != 0:
		fail("gibs did not expire after gore_gib_life_s + fade (active=%d)" % gore.get_active_gib_count())

	Tune.data.gore_enabled = orig_enabled
	Tune.data.gore_gib_damage_threshold = orig_thresh
	Tune.data.gore_gib_pool_max = orig_pool
	Tune.data.gore_gib_life_s = orig_life
	Tune.data.gore_gib_fade_s = orig_fade
	_unmount(ctx)


func test_gore_toggle_off_spawns_nothing_and_clears_active() -> void:
	var orig_enabled: bool = Tune.data.gore_enabled
	var ctx: Dictionary = _mount_gore(true)
	var root: Node3D = ctx["root"]
	var gore: GoreVfxScript = ctx["gore"]

	var dummy := Node3D.new()
	dummy.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(dummy)

	# Toggle OFF: hit_landed (body/weakpoint/rage) and enemy_killed must spawn NOTHING.
	Tune.data.gore_enabled = false
	Events.hit_landed.emit(dummy, Vector3(0.0, 1.4, 0.0), Vector3.BACK, 30.0, false, false)
	Events.hit_landed.emit(dummy, Vector3(0.0, 1.7, 0.0), Vector3.BACK, 90.0, true, false)
	Events.hit_landed.emit(dummy, Vector3(0.0, 1.3, 0.0), Vector3.BACK, 150.0, true, true)
	Events.enemy_killed.emit(dummy, true)

	if gore.get_active_splat_count() != 0 \
			or gore.get_active_droplet_count() != 0 \
			or gore.get_active_decal_count() != 0 \
			or gore.get_active_gib_count() != 0:
		fail("gore_enabled=false spawned effects (splats=%d drops=%d decals=%d gibs=%d)" % [
			gore.get_active_splat_count(),
			gore.get_active_droplet_count(),
			gore.get_active_decal_count(),
			gore.get_active_gib_count(),
		])

	# Toggle ON, spawn all 3 layers, then toggle OFF and verify active gore clears cleanly.
	Tune.data.gore_enabled = true
	Events.hit_landed.emit(dummy, Vector3(0.0, 1.5, 0.0), Vector3.BACK, 90.0, true, false)
	Events.enemy_killed.emit(dummy, true)
	if gore.get_active_splat_count() <= 0 or gore.get_active_decal_count() <= 0 or gore.get_active_gib_count() <= 0:
		fail("re-enabling gore_enabled did not spawn splats/decals/gibs")

	Tune.data.gore_enabled = false
	gore._process(0.016)
	if gore.get_active_splat_count() != 0 \
			or gore.get_active_droplet_count() != 0 \
			or gore.get_active_decal_count() != 0 \
			or gore.get_active_gib_count() != 0:
		fail("toggling gore_enabled=false did not clear active gore")

	Tune.data.gore_enabled = orig_enabled
	_unmount(ctx)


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


## Fills every gore pool: splats and droplets from a hit, stains and gibs from a weakpoint kill.
func _stain_the_floor(root: Node3D) -> void:
	var enemy := Node3D.new()
	enemy.position = Vector3(0.0, 0.0, -0.8)
	root.add_child(enemy)
	Events.hit_landed.emit(enemy, Vector3(0.0, 1.2, -0.8), Vector3.BACK, 80.0, true, false)
	Events.enemy_killed.emit(enemy, true)
	root.remove_child(enemy)
	enemy.free()


func _gore_left(gore: GoreVfxScript) -> String:
	return "decals=%d splats=%d droplets=%d gibs=%d" % [
		gore.get_active_decal_count(),
		gore.get_active_splat_count(),
		gore.get_active_droplet_count(),
		gore.get_active_gib_count(),
	]


func _gore_is_clean(gore: GoreVfxScript) -> bool:
	return gore.get_active_decal_count() == 0 \
		and gore.get_active_splat_count() == 0 \
		and gore.get_active_droplet_count() == 0 \
		and gore.get_active_gib_count() == 0


func test_scene_change_leaves_no_blood_or_gibs_from_the_last_run() -> void:
	var orig_enabled: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = true
	var ctx: Dictionary = _mount_gore(true)
	var tree: SceneTree = ctx["tree"]
	var gore: GoreVfxScript = ctx["gore"]
	await tree.physics_frame
	await tree.physics_frame

	_stain_the_floor(ctx["root"])
	if gore.get_active_decal_count() == 0 or gore.get_active_splat_count() == 0 \
			or gore.get_active_droplet_count() == 0 or gore.get_active_gib_count() == 0:
		fail("setup should fill every gore pool before the scene change (%s)" % _gore_left(gore))

	await _change_scene(tree)
	if not _gore_is_clean(gore):
		fail("a new scene should start with no gore from the last run (%s)" % _gore_left(gore))

	Tune.data.gore_enabled = orig_enabled
	_unmount(ctx)


func test_same_scene_restart_leaves_no_blood_or_gibs() -> void:
	var orig_enabled: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = true
	var ctx: Dictionary = _mount_gore(true)
	var tree: SceneTree = ctx["tree"]
	var gore: GoreVfxScript = ctx["gore"]
	await tree.physics_frame
	await tree.physics_frame

	_stain_the_floor(ctx["root"])
	if gore.get_active_decal_count() == 0 or gore.get_active_gib_count() == 0:
		fail("setup should leave stains and gibs before the restart (%s)" % _gore_left(gore))

	# Pause RESTART ARENA and the death screen's restart both send this and keep the scene.
	Events.restart_requested.emit()
	if not _gore_is_clean(gore):
		fail("a same-scene restart should clear gore from the last run (%s)" % _gore_left(gore))

	Tune.data.gore_enabled = orig_enabled
	_unmount(ctx)
