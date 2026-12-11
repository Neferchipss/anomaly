extends RefCounted
## #754: the stagger halo is bone-white, so the amber weakpoint is the only amber on a staggered enemy.

const SCENES: Array[String] = [
	"res://enemies/jackal_claw/jackal_claw.tscn",
	"res://enemies/jackal_pouncer/jackal_pouncer.tscn",
	"res://enemies/brute/brute.tscn",
	"res://enemies/herald/herald.tscn",
	"res://enemies/scrap_kite/scrap_kite.tscn",
]
const AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const BONE := Color(0.9373, 0.9020, 0.8235, 1.0) # #efe6d2
const TOLERANCE := 0.02

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_halo_is_bone_and_no_other_amber_while_staggered() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			fail("cannot load %s" % path)
			continue
		var world := Node3D.new()
		tree.root.add_child(world)
		var enemy := packed.instantiate() as EnemyBase
		if enemy == null:
			fail("%s root is not an EnemyBase" % path)
			world.free()
			continue
		world.add_child(enemy)
		await tree.physics_frame
		await tree.physics_frame
		enemy.apply_stagger(5.0)
		await tree.physics_frame
		await tree.physics_frame
		_check_enemy(path, enemy)
		world.queue_free()
		await tree.physics_frame


func test_stagger_emission_tuning_is_three() -> void:
	if not is_equal_approx(Tune.data.weakpoint_stagger_emission, 3.0):
		fail("weakpoint_stagger_emission should be 3.0, got %s" % Tune.data.weakpoint_stagger_emission)


func test_weakpoint_emission_peaks_at_three_while_staggered() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	# No shipped enemy registers an EnemyWeakpoint node (they use hurtboxes), so build a bare enemy with one.
	var enemy := EnemyBase.new()
	var wp := EnemyWeakpoint.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = SphereMesh.new()
	wp.add_child(mesh)
	enemy.add_child(wp)
	world.add_child(enemy)
	await tree.physics_frame
	enemy.apply_stagger(5.0)
	var peak: float = 0.0
	for i: int in 40:
		await tree.process_frame
		for reg in enemy.get_weakpoints():
			if reg._amber_material != null:
				peak = maxf(peak, reg._amber_material.emission_energy_multiplier)
	if enemy.get_weakpoints().is_empty():
		fail("test enemy has no registered weakpoints")
	if peak < 2.9 or peak > 3.05:
		fail("weakpoint stagger emission peak should be 3.0, got %f" % peak)
	world.queue_free()
	await tree.physics_frame


func _check_enemy(path: String, enemy: EnemyBase) -> void:
	var halo := enemy.get_node_or_null("StaggerIndicator") as Node3D
	if halo == null or not halo.visible:
		fail("%s: no visible StaggerIndicator while staggered" % path)
	else:
		var ring := halo.get_node_or_null("StaggerRing") as MeshInstance3D
		var ring_mat: StandardMaterial3D = null
		if ring != null:
			ring_mat = ring.material_override as StandardMaterial3D
		if ring_mat == null or not _close(ring_mat.albedo_color, BONE):
			fail("%s: halo ring is not #efe6d2" % path)
	for mesh: MeshInstance3D in _meshes(enemy):
		if _under_weakpoint(mesh, enemy):
			continue
		for mat: StandardMaterial3D in _materials(mesh):
			if _close(mat.albedo_color, AMBER):
				fail("%s: %s has amber albedo outside a weakpoint" % [path, enemy.get_path_to(mesh)])
			if mat.emission_enabled and _close(mat.emission, AMBER):
				fail("%s: %s has amber emission outside a weakpoint" % [path, enemy.get_path_to(mesh)])


func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < TOLERANCE and absf(a.g - b.g) < TOLERANCE and absf(a.b - b.b) < TOLERANCE


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		out.append(n as MeshInstance3D)
	return out


# Brute weakpoint visuals (amber by design) live in its VisualRoot, not under the weakpoint nodes.
const WEAKPOINT_VISUALS: Array[String] = ["RearTank", "FeedDrum"]


func _under_weakpoint(node: Node, root: Node) -> bool:
	var n: Node = node
	while n != null and n != root:
		if String(n.name) in WEAKPOINT_VISUALS:
			return true
		if n is EnemyWeakpoint or n is EnemyWeakpointHurtbox:
			return true
		n = n.get_parent()
	return false


func _materials(mesh: MeshInstance3D) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	var cands: Array = [mesh.material_override, mesh.material_overlay]
	if mesh.mesh != null:
		for i: int in mesh.mesh.get_surface_count():
			cands.append(mesh.get_active_material(i))
	for c in cands:
		if c is StandardMaterial3D:
			out.append(c)
	return out
