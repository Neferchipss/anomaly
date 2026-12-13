extends RefCounted
## #861: BlastShutter and SpawnChute use modelled glbs (steel shutter in a bolted frame, grated chute hood).
## Budgets: shutter <= 2,500 tris, chute hood <= 2,000 tris. Collision and behaviour are covered by test_arena_props.gd;
## here we check the model is wired in and the contract numbers did not move.

const SHUTTER_GLB := "res://art/props/arena/blast_shutter.glb"
const HOOD_GLB := "res://art/props/arena/spawn_chute_hood.glb"
const KIT_FRAME_GLB := "res://art/env/kit_base08/b08_gate_arch_frame.glb"
const SHUTTER_SCENE := preload("res://levels/props/blast_shutter.tscn")
const CHUTE_SCENE := preload("res://levels/props/spawn_chute.tscn")
const SHUTTER_TRI_BUDGET := 2500
const HOOD_TRI_BUDGET := 2000

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tris(node: Node) -> int:
	var total: int = 0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			total += mesh.surface_get_array_index_len(s) / 3
	for c: Node in node.get_children():
		total += _tris(c)
	return total


func test_glbs_load_within_tri_budgets() -> void:
	for spec: Array in [[SHUTTER_GLB, SHUTTER_TRI_BUDGET], [HOOD_GLB, HOOD_TRI_BUDGET]]:
		var path: String = spec[0]
		var packed := ResourceLoader.load(path) as PackedScene
		if packed == null:
			fail("%s did not load as a PackedScene" % path)
			continue
		var root: Node = packed.instantiate()
		var tris: int = _tris(root)
		if tris <= 0:
			fail("%s has no triangles" % path)
		if tris > int(spec[1]):
			fail("%s has %d tris, budget %d" % [path, tris, int(spec[1])])
		root.free()


func test_shutter_model_is_in_the_scene() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var shutter: Node3D = SHUTTER_SCENE.instantiate() as Node3D
	tree.root.add_child(shutter)
	await tree.physics_frame
	var slab_part: Node = shutter.get_node_or_null("Slab/shutter_slab")
	if slab_part == null:
		fail("the modelled slab (shutter_slab) must ride on the Slab body")
	elif slab_part.get_node_or_null("shutter_slab_body") == null or slab_part.get_node_or_null("shutter_chevron_main") == null:
		fail("shutter_slab must hold the ribbed body and the chevron bands")
	var frame_part := shutter.get_node_or_null("Model/shutter_frame") as MeshInstance3D
	if frame_part == null or not frame_part.visible:
		fail("the modelled frame must be visible by default")
	elif frame_part.get_surface_override_material(0) == null:
		fail("the modelled frame must have the comic material override on surface 0")
	var chevron := shutter.get_node_or_null("Slab/shutter_slab/shutter_chevron_main") as MeshInstance3D
	if chevron != null and not (chevron.get_surface_override_material(0) is ShaderMaterial):
		fail("the chevron band must use the chevron ShaderMaterial")
	if shutter.get_node_or_null("KitFrame") != null:
		fail("the kit frame must not load unless frame_kit is set")
	tree.root.remove_child(shutter)
	shutter.free()


func test_shutter_blocks_doorway_closed_and_opens_fully() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var shutter: Node3D = SHUTTER_SCENE.instantiate() as Node3D
	tree.root.add_child(shutter)
	await tree.physics_frame
	await tree.physics_frame
	var space: PhysicsDirectSpaceState3D = shutter.get_world_3d().direct_space_state
	# Closed: rays through the whole 2.4 m x 2.8 m opening hit the slab.
	for x: float in [-1.1, 0.0, 1.1]:
		for y: float in [0.15, 1.4, 2.7]:
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, 3.0), Vector3(x, y, -3.0)))
			if hit.is_empty() or not shutter.is_ancestor_of(hit["collider"] as Node):
				fail("closed shutter must block the doorway at x=%.1f y=%.1f" % [x, y])
	# Open: the slab is out of the doorway, nothing is hit at any height.
	shutter.call(&"unlock", true)
	await tree.physics_frame
	await tree.physics_frame
	if not shutter.call("is_fully_open"):
		fail("shutter must report fully open after unlock(true)")
	space = shutter.get_world_3d().direct_space_state
	for x: float in [-1.1, 0.0, 1.1]:
		for y: float in [0.15, 1.4, 2.7]:
			var hit2: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, 3.0), Vector3(x, y, -3.0)))
			if not hit2.is_empty():
				fail("open shutter must leave the doorway clear at x=%.1f y=%.1f" % [x, y])
	# The modelled slab moved with the body: its lowest point is above the 2.8 m opening.
	var body := shutter.get_node_or_null("Slab/shutter_slab/shutter_slab_body") as MeshInstance3D
	if body != null:
		var low_y: float = body.global_transform.origin.y + body.get_aabb().position.y
		if low_y < 2.7:
			fail("open slab model must clear the opening, lowest point y=%.2f" % low_y)
	tree.root.remove_child(shutter)
	shutter.free()


func test_chute_spawn_point_is_unchanged() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var chute: Node3D = CHUTE_SCENE.instantiate() as Node3D
	chute.position = Vector3(2.0, 0.5, -3.0)
	tree.root.add_child(chute)
	await tree.physics_frame
	var origin := chute.get_node_or_null("SpawnOrigin") as Marker3D
	if origin == null or not origin.position.is_zero_approx():
		fail("SpawnOrigin must stay at the chute origin")
	var xf: Transform3D = chute.call("get_spawn_transform")
	# 0.6 m in front of the gate and 0.1 m up, clear of its wall and floor (SpawnChute.upright)
	if not xf.origin.is_equal_approx(Vector3(2.0, 0.6, -3.6)):
		fail("enemies must come out just in front of the chute, got %s" % str(xf.origin))
	if chute.get_node_or_null("Model/chute_hood") == null:
		fail("the chute hood model must be in the scene")
	if chute.get_node_or_null("FlapPivot") == null:
		fail("FlapPivot must still exist")
	var casing: Node = chute.get_node_or_null("Casing")
	if casing == null or casing.get_child_count() != 4:
		fail("the casing must keep its four collision shapes")
	tree.root.remove_child(chute)
	chute.free()


func test_frame_kit_loads_the_base08_gate_arch() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var shutter: Node3D = SHUTTER_SCENE.instantiate() as Node3D
	shutter.set("frame_kit", true)
	tree.root.add_child(shutter)
	await tree.physics_frame
	var kit := shutter.get_node_or_null("KitFrame") as Node3D
	if kit == null:
		fail("frame_kit must add a KitFrame node")
	else:
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(kit, meshes)
		if meshes.is_empty() or meshes[0].name != &"b08_gate_arch_frame":
			fail("KitFrame must hold the b08_gate_arch_frame mesh")
	if shutter.get_node_or_null("KitHall") == null:
		fail("frame_kit must add the b08_gate_arch_hall housing")
	var model_frame := shutter.get_node_or_null("Model/shutter_frame") as Node3D
	if model_frame != null and model_frame.visible:
		fail("the modelled frame must be hidden when the kit frame is used")
	# Behaviour is the same with either frame: the slab still blocks, the collision is the same.
	var space: PhysicsDirectSpaceState3D = shutter.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.4, 3.0), Vector3(0.0, 1.4, -3.0)))
	if hit.is_empty():
		fail("kit-frame shutter must still block the doorway")
	if not ResourceLoader.exists(KIT_FRAME_GLB):
		fail("kit glb missing")
	tree.root.remove_child(shutter)
	shutter.free()


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		_collect_meshes(c, out)
