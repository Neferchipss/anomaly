extends RefCounted

const EXPLOSION_VFX_SCENE := preload("res://vfx/explosion/explosion_vfx.tscn")
const ExplosionVfxScript := preload("res://vfx/explosion/explosion_vfx.gd")

const SHADER_FIREBALL := preload("res://shaders/vfx/spatial_vfx_comic_fireball.gdshader")
const SHADER_FIREBALL_OUTLINE := preload("res://shaders/vfx/spatial_vfx_comic_fireball_outline.gdshader")
const SHADER_SHOCKRING := preload("res://shaders/vfx/spatial_vfx_comic_shockring.gdshader")
const SHADER_STAR := preload("res://shaders/vfx/spatial_vfx_comic_blast_star.gdshader")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _mount_vfx(low_quality: bool = false) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var vfx: ExplosionVfxScript = EXPLOSION_VFX_SCENE.instantiate() as ExplosionVfxScript
	vfx.low_quality = low_quality
	root.add_child(vfx)
	tree.root.add_child(root)
	# Run alone (or first), the file starts before the tree has processed a frame, so `_ready` (which
	# builds the pool and listens for Events.explosion) runs a frame later (#1668). Wait for it.
	while not vfx.is_node_ready():
		await tree.process_frame
	return {"tree": tree, "root": root, "vfx": vfx}


func _unmount(ctx: Dictionary) -> void:
	var tree: SceneTree = ctx["tree"]
	var root: Node = ctx["root"]
	if is_instance_valid(root):
		if root.is_inside_tree():
			tree.root.remove_child(root)
		root.free()


func test_explosion_activates_one_pooled_effect_and_clears_within_0_8s() -> void:
	var ctx: Dictionary = await _mount_vfx()
	var vfx: ExplosionVfxScript = ctx["vfx"]

	if vfx.get_active_explosion_count() != 0:
		fail("expected 0 active explosions before emit, got %d" % vfx.get_active_explosion_count())
	if vfx.is_processing():
		fail("ExplosionVfx should sleep (_process disabled) when idle")

	var origin := Vector3(2.0, 0.25, -4.0)
	Events.explosion.emit(origin, 5.0, 22.0, null)

	if vfx.get_active_explosion_count() != 1:
		fail("emitting Events.explosion should activate 1 pooled effect, got %d" % vfx.get_active_explosion_count())
	if vfx.get_active_fireball_lobe_count() < 5:
		fail("expected multi-lobe fireball active, got %d lobes" % vfx.get_active_fireball_lobe_count())
	if vfx.get_active_ring_count() < 1:
		fail("expected active shock ring(s), got %d" % vfx.get_active_ring_count())
	if vfx.get_active_debris_count() < 4:
		fail("expected active debris chunks, got %d" % vfx.get_active_debris_count())
	if vfx.get_active_ember_count() < 4:
		fail("expected active ember streaks, got %d" % vfx.get_active_ember_count())
	if vfx.get_last_explosion_origin().distance_to(origin) > 0.001:
		fail("recorded origin mismatch: %s vs %s" % [vfx.get_last_explosion_origin(), origin])
	if not is_equal_approx(vfx.get_last_explosion_radius(), 5.0):
		fail("recorded radius mismatch: %s" % vfx.get_last_explosion_radius())
	if not vfx.is_processing():
		fail("ExplosionVfx did not enable _process() on explosion")

	# Step 48 frames at 60 Hz (exactly 0.80 s): every visual layer must be completely gone.
	for _i: int in range(48):
		vfx._process(1.0 / 60.0)

	if vfx.get_active_explosion_count() != 0:
		fail("explosion did not finish within 0.8 s (active=%d)" % vfx.get_active_explosion_count())
	if vfx.get_active_fireball_lobe_count() != 0 or vfx.get_active_ring_count() != 0 or vfx.get_active_debris_count() != 0 or vfx.get_active_ember_count() != 0:
		fail("sub-layers still active after 0.8 s")
	if vfx.is_processing():
		fail("ExplosionVfx did not disable _process() after all effects cleared")

	_unmount(ctx)


func test_radius_scales_fireball_shockring_and_debris() -> void:
	var ctx: Dictionary = await _mount_vfx()
	var vfx: ExplosionVfxScript = ctx["vfx"]

	Events.explosion.emit(Vector3.ZERO, 2.5, 12.0, null)
	vfx._process(0.12)
	var small_fb_scale: float = vfx.get_last_fireball_core_scale()
	var small_ring_diam: float = vfx.get_last_shockring_diameter()
	var small_debris_scale: float = vfx.get_last_debris_avg_scale()

	vfx.clear_all()

	Events.explosion.emit(Vector3.ZERO, 7.5, 28.0, null)
	vfx._process(0.12)
	var big_fb_scale: float = vfx.get_last_fireball_core_scale()
	var big_ring_diam: float = vfx.get_last_shockring_diameter()
	var big_debris_scale: float = vfx.get_last_debris_avg_scale()

	if big_fb_scale <= small_fb_scale * 2.5:
		fail("fireball did not scale proportionally with radius (small=%.3f big=%.3f)" % [small_fb_scale, big_fb_scale])
	if big_ring_diam <= small_ring_diam * 2.5:
		fail("shock ring did not scale proportionally with radius (small=%.3f big=%.3f)" % [small_ring_diam, big_ring_diam])
	if big_debris_scale <= small_debris_scale * 1.5:
		fail("debris did not scale up with radius (small=%.3f big=%.3f)" % [small_debris_scale, big_debris_scale])

	_unmount(ctx)


func test_pool_reuses_slots_with_zero_node_allocations() -> void:
	var ctx: Dictionary = await _mount_vfx()
	var vfx: ExplosionVfxScript = ctx["vfx"]

	var initial_nodes: int = _count_subtree_nodes(vfx)
	var pool_cap: int = vfx.get_pool_size()

	for i: int in range(pool_cap + 6):
		Events.explosion.emit(Vector3(float(i), 0.2, -3.0), 5.0, 20.0, null)
		vfx._process(0.016)

	var after_nodes: int = _count_subtree_nodes(vfx)
	if after_nodes != initial_nodes:
		fail("ExplosionVfx allocated nodes during bursts (before=%d after=%d)" % [initial_nodes, after_nodes])
	if vfx.get_active_explosion_count() > pool_cap:
		fail("active count (%d) exceeded pool capacity (%d)" % [vfx.get_active_explosion_count(), pool_cap])
	if vfx.get_active_explosion_count() != pool_cap:
		fail("expected saturated pool to hold %d active slots, got %d" % [pool_cap, vfx.get_active_explosion_count()])

	_unmount(ctx)


func test_low_quality_reduces_counts_and_skips_dynamic_light() -> void:
	var hi_ctx: Dictionary = await _mount_vfx(false)
	var hi_vfx: ExplosionVfxScript = hi_ctx["vfx"]
	Events.explosion.emit(Vector3.ZERO, 5.0, 22.0, null)
	var hi_lobes: int = hi_vfx.get_active_fireball_lobe_count()
	var hi_debris: int = hi_vfx.get_active_debris_count()
	var hi_embers: int = hi_vfx.get_active_ember_count()
	var hi_light: OmniLight3D = hi_vfx.get_node("BlastLight0") as OmniLight3D
	var hi_light_vis: bool = hi_light.visible
	_unmount(hi_ctx)

	var lo_ctx: Dictionary = await _mount_vfx(true)
	var lo_vfx: ExplosionVfxScript = lo_ctx["vfx"]
	Events.explosion.emit(Vector3.ZERO, 5.0, 22.0, null)
	var lo_lobes: int = lo_vfx.get_active_fireball_lobe_count()
	var lo_debris: int = lo_vfx.get_active_debris_count()
	var lo_embers: int = lo_vfx.get_active_ember_count()
	var lo_light: OmniLight3D = lo_vfx.get_node("BlastLight0") as OmniLight3D
	var lo_light_vis: bool = lo_light.visible
	_unmount(lo_ctx)

	if not hi_light_vis:
		fail("high-quality blast should enable pooled OmniLight3D")
	if lo_light_vis:
		fail("low_quality blast should skip dynamic OmniLight3D")
	if lo_lobes >= hi_lobes or lo_debris >= hi_debris or lo_embers >= hi_embers:
		fail("low_quality should reduce counts (lobes %d<%d, debris %d<%d, embers %d<%d)" % [
			lo_lobes, hi_lobes, lo_debris, hi_debris, lo_embers, hi_embers
		])


func test_blast_sound_asset_exists_and_plays_on_explosion() -> void:
	for n: int in [1, 2, 3]:
		var path: String = "res://audio/sfx/abilities/sfx_satchel_blast_%02d.ogg" % n
		var ogg := load(path) as AudioStreamOggVorbis
		if ogg == null:
			fail("blast take missing at %s" % path)
			return
		if ogg.get_length() < 0.4 or ogg.get_length() > 1.5:
			fail("unexpected blast take duration %.3f s" % ogg.get_length())

	var ctx: Dictionary = await _mount_vfx()
	var vfx: ExplosionVfxScript = ctx["vfx"]
	Events.explosion.emit(Vector3(0.0, 0.5, -5.0), 5.0, 22.0, null)
	if not vfx.get_last_audio_played():
		fail("ExplosionVfx did not trigger spatialized blast sound on Events.explosion")
	_unmount(ctx)


func test_shaders_declare_ink_outline_and_halftone_erosion() -> void:
	var shaders: Array[Shader] = [SHADER_FIREBALL, SHADER_FIREBALL_OUTLINE, SHADER_SHOCKRING, SHADER_STAR]
	for sh: Shader in shaders:
		if sh == null or sh.code.is_empty():
			fail("comic explosion shader failed to load")
			return
		if not sh.code.contains("ink_color"):
			fail("shader %s missing art-bible ink_color uniform" % sh.resource_path)
	if not SHADER_FIREBALL.code.contains("halftone_cell_px"):
		fail("fireball shader missing 45-deg halftone dissolve uniform")
	if not SHADER_FIREBALL_OUTLINE.code.contains("cull_front"):
		fail("fireball outline shader must use inverted-hull cull_front")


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


func test_scene_change_and_restart_cut_a_blast_in_progress() -> void:
	var ctx: Dictionary = await _mount_vfx()
	var tree: SceneTree = ctx["tree"]
	var vfx: ExplosionVfxScript = ctx["vfx"]

	Events.explosion.emit(Vector3.ZERO, 5.0, 22.0, null)
	if vfx.get_active_explosion_count() != 1:
		fail("setup should start 1 blast, got %d" % vfx.get_active_explosion_count())
	await _change_scene(tree)
	if vfx.get_active_explosion_count() != 0 or vfx.get_active_debris_count() != 0:
		fail("a new scene should not show the last level's blast (blasts=%d debris=%d)" % [
			vfx.get_active_explosion_count(), vfx.get_active_debris_count()])

	Events.explosion.emit(Vector3.ZERO, 5.0, 22.0, null)
	Events.restart_requested.emit()
	if vfx.get_active_explosion_count() != 0:
		fail("a same-scene restart should cut a blast in progress, got %d" % vfx.get_active_explosion_count())

	_unmount(ctx)


## The ink hull must draw before the fire, or the blast is a black lump.
func test_fireball_outline_draws_behind_the_fire() -> void:
	var ctx: Dictionary = await _mount_vfx()
	var vfx: Node = ctx["vfx"]
	var lobes := vfx.find_child("FireballLobes", true, false) as MultiMeshInstance3D
	var fire: Material = lobes.multimesh.mesh.surface_get_material(0)
	if fire.next_pass == null or fire.next_pass.render_priority >= fire.render_priority:
		fail("the fireball's ink outline can draw over the fire")
	_unmount(ctx)
