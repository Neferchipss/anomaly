extends RefCounted
## #788: the shader warm-up collects every material a level will draw, draws each once behind the
## loading cover, and leaves the tree as it found it.

const WARMUP_SCENE_PATH := "res://core/shader_warmup.tscn"
const WARMUP_SCRIPT_PATH := "res://core/shader_warmup.gd"
const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const WeakpointScript := preload("res://enemies/base/enemy_weakpoint.gd")
const VFX_DIR := "res://shaders/vfx"
const ENEMY_PATH := "res://levels/arena/arena_standin_enemy.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A level with a material in every slot the warm-up has to look at. Returns {name: material}.
func _build_level(level: Node3D) -> Dictionary:
	var mats: Dictionary = {}
	for key: String in ["override", "surface", "mesh", "next", "next_next", "overlay", "multi", "particle"]:
		var mat := StandardMaterial3D.new()
		mat.resource_name = key
		mats[key] = mat
	(mats["mesh"] as Material).next_pass = mats["next"]
	(mats["next"] as Material).next_pass = mats["next_next"]

	var with_override := MeshInstance3D.new()
	with_override.mesh = BoxMesh.new()
	with_override.material_override = mats["override"]
	with_override.material_overlay = mats["overlay"]
	level.add_child(with_override)

	var with_surface := MeshInstance3D.new()
	with_surface.mesh = BoxMesh.new()
	with_surface.set_surface_override_material(0, mats["surface"])
	level.add_child(with_surface)

	var nested := Node3D.new()
	level.add_child(nested)
	var with_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = mats["mesh"]
	with_mesh.mesh = box
	nested.add_child(with_mesh)

	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.material = mats["multi"]
	mm.mesh = quad
	mmi.multimesh = mm
	level.add_child(mmi)

	var particles := CPUParticles3D.new()
	var spark := QuadMesh.new()
	spark.material = mats["particle"]
	particles.mesh = spark
	level.add_child(particles)
	return mats


func test_collects_every_material_of_a_level_including_next_pass() -> void:
	if not ResourceLoader.exists(WARMUP_SCRIPT_PATH):
		fail("%s does not exist" % WARMUP_SCRIPT_PATH)
		return
	var script: GDScript = load(WARMUP_SCRIPT_PATH)
	var level := Node3D.new()
	var mats: Dictionary = _build_level(level)
	var found: Dictionary = script.call(&"collect_materials", level)
	for key: String in mats:
		if not found.has(mats[key]):
			fail("material '%s' was not collected" % key)
	if found.size() != mats.size():
		fail("expected %d materials, got %d" % [mats.size(), found.size()])
	level.free()


func test_collects_each_enemy_the_waves_reference_once() -> void:
	if not ResourceLoader.exists(WARMUP_SCRIPT_PATH):
		fail("%s does not exist" % WARMUP_SCRIPT_PATH)
		return
	var script: GDScript = load(WARMUP_SCRIPT_PATH)
	var enemy: PackedScene = load(ENEMY_PATH)
	var level := Node3D.new()
	var arena: Node3D = ArenaScript.new()
	for _i: int in range(2):
		var spawn: Resource = ArenaWaveSpawnScript.new()
		spawn.set(&"enemy_scene", enemy)
		var wave: Resource = ArenaWaveScript.new()
		(wave.get(&"spawns") as Array).append(spawn)
		(arena.get(&"waves") as Array).append(wave)
	level.add_child(arena)
	var scenes: Array = script.call(&"enemy_scenes", level)
	if scenes.size() != 1 or scenes[0] != enemy:
		fail("expected the stand-in enemy once, got %s" % [scenes])
	level.free()


func test_warm_up_draws_everything_frees_its_helpers_and_leaves_the_tree_alone() -> void:
	if not ResourceLoader.exists(WARMUP_SCENE_PATH):
		fail("%s does not exist" % WARMUP_SCENE_PATH)
		return
	var tree: SceneTree = _tree()
	var level := Node3D.new()
	var mats: Dictionary = _build_level(level)
	tree.root.add_child(level)
	await tree.process_frame
	await tree.process_frame

	var cover: CanvasLayer = (load(WARMUP_SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(cover)
	var root_before: Array[Node] = tree.root.get_children()
	var level_nodes_before: int = _count(level)
	var cover_nodes_before: int = _count(cover)
	var was_paused: bool = tree.paused
	var master_muted: bool = AudioServer.is_bus_mute(0)

	await cover.call(&"warm_up", level)
	await tree.process_frame

	var drawn: Dictionary = cover.get(&"drawn")
	for key: String in mats:
		if not drawn.has(mats[key]):
			fail("material '%s' was not drawn" % key)

	var drawn_shaders: Array[String] = []
	for mat: Material in drawn:
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
			drawn_shaders.append((mat as ShaderMaterial).shader.resource_path)
	var shader_count: int = 0
	for file: String in ResourceLoader.list_directory(VFX_DIR):
		if not file.ends_with(".gdshader"):
			continue
		shader_count += 1
		if not drawn_shaders.has(VFX_DIR.path_join(file)):
			fail("%s was not warmed up" % file)
	if shader_count < 12:
		fail("expected at least 12 VFX shaders, listed %d" % shader_count)

	if _count(level) != level_nodes_before:
		fail("level has %d nodes, had %d" % [_count(level), level_nodes_before])
	if _count(cover) != cover_nodes_before:
		fail("helper nodes left on the cover: %d, had %d" % [_count(cover), cover_nodes_before])
	if tree.root.get_children() != root_before:
		fail("root children changed: %s" % [tree.root.get_children()])
	if tree.paused != was_paused:
		fail("pause state changed")
	if AudioServer.is_bus_mute(0) != master_muted:
		fail("Master bus mute changed")
	var combat_fx: Node = tree.root.get_node_or_null(^"CombatFx")
	if combat_fx != null:
		for child: Node in combat_fx.get_children():
			if child is ExplosionVfx and child.get_active_explosion_count() != 0:
				fail("explosion left running")
			if child is GoreVfx and child.get_active_gib_count() + child.get_active_splat_count() != 0:
				fail("gore left on screen")
			if child is GunfireVfx and (child.get_active_tracer_count() != 0 or child.is_muzzle_flash_active()):
				fail("gunfire left on screen")

	cover.free()
	level.free()


func test_headless_runner_never_shows_the_cover() -> void:
	if not ResourceLoader.exists(WARMUP_SCRIPT_PATH):
		fail("%s does not exist" % WARMUP_SCRIPT_PATH)
		return
	if (load(WARMUP_SCRIPT_PATH) as GDScript).call(&"should_run"):
		fail("warm-up must be a no-op on the headless runner")


func test_weakpoint_amber_is_one_shared_material_and_a_flash_stays_on_its_enemy() -> void:
	var tree: SceneTree = _tree()
	var weakpoints: Array[Area3D] = []
	var meshes: Array[MeshInstance3D] = []
	for _i: int in range(2):
		var wp: Area3D = WeakpointScript.new()
		var mesh := MeshInstance3D.new()
		mesh.mesh = SphereMesh.new()
		wp.add_child(mesh)
		tree.root.add_child(wp)
		weakpoints.append(wp)
		meshes.append(mesh)
	await tree.process_frame

	var shared: Material = meshes[0].material_override
	if shared == null or meshes[1].material_override != shared:
		fail("two enemies' weakpoints do not share one amber material")
	var rest_energy: float = (shared as StandardMaterial3D).emission_energy_multiplier if shared != null else 0.0

	weakpoints[0].call(&"set_highlight_locked", true)
	var lit := meshes[0].material_override as StandardMaterial3D
	if lit == null or lit.emission_energy_multiplier <= rest_energy:
		fail("the hit weakpoint did not light up")
	if meshes[1].material_override != shared:
		fail("the other weakpoint changed material")
	if shared != null and not is_equal_approx((shared as StandardMaterial3D).emission_energy_multiplier, rest_energy):
		fail("the flash leaked into the shared material")

	weakpoints[0].call(&"set_highlight_locked", false)
	if meshes[0].material_override != shared:
		fail("the weakpoint did not return to the shared material")

	for wp: Area3D in weakpoints:
		wp.free()


func _count(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children(true):
		total += _count(child)
	return total
