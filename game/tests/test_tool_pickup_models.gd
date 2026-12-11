extends RefCounted
## #860: each tool pickup shows its own model, within budget, and still unlocks once.

const PLAYER := "res://player/player.tscn"
const TOOL_PICKUP := "res://pickups/tool_pickup.tscn"
const TOOLS: Array[StringName] = [&"grapple", &"volley", &"satchel"]
const MAX_TRIS := 3000

var _failed: Array[String] = []
var _events: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_each_tool_shows_its_own_model_within_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var seen: Array[PackedVector3Array] = []
	for tool_id: StringName in TOOLS:
		var pickup: Node3D = _make_pickup(tool_id)
		tree.root.add_child(pickup)
		var path: String = ToolPickup.MODELS[tool_id]
		if not path.ends_with("tool_%s.glb" % tool_id):
			fail("%s maps to the wrong file: %s" % [tool_id, path])
		var meshes: Array[Node] = pickup.get_node(^"Visual").find_children("*", "MeshInstance3D", true, false)
		if meshes.size() != 1:
			fail("%s: expected one mesh, got %d" % [tool_id, meshes.size()])
		else:
			var mesh: Mesh = (meshes[0] as MeshInstance3D).mesh
			if mesh.get_surface_count() != 1:
				fail("%s: expected one surface, got %d" % [tool_id, mesh.get_surface_count()])
			var tris: int = mesh.get_faces().size() / 3
			if tris < 100 or tris > MAX_TRIS:
				fail("%s: %d tris, budget is %d" % [tool_id, tris, MAX_TRIS])
			if mesh.get_faces() in seen:
				fail("%s shows the same mesh as another tool" % tool_id)
			seen.append(mesh.get_faces())
		tree.root.remove_child(pickup)
		pickup.free()


func test_unlock_fires_once_for_each_tool() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for tool_id: StringName in TOOLS:
		var world := Node3D.new()
		var player: Node3D = (load(PLAYER) as PackedScene).instantiate()
		world.add_child(player)
		tree.root.add_child(world)
		var unlocks: ToolUnlocks = player.get_node(^"ToolUnlocks") as ToolUnlocks
		unlocks.start_with([])
		_events.clear()
		Events.tool_unlocked.connect(_on_tool_unlocked)
		var pickup: Node3D = _make_pickup(tool_id)
		world.add_child(pickup)
		pickup.global_position = player.global_position
		for i: int in 10:
			await tree.physics_frame
		Events.tool_unlocked.disconnect(_on_tool_unlocked)
		if _events != [tool_id]:
			fail("expected one tool_unlocked(%s), got %s" % [tool_id, str(_events)])
		tree.root.remove_child(world)
		world.free()


func _make_pickup(tool_id: StringName) -> Node3D:
	var pickup: Node3D = (load(TOOL_PICKUP) as PackedScene).instantiate()
	pickup.set(&"tool", tool_id)
	return pickup


func _on_tool_unlocked(tool_id: StringName) -> void:
	_events.append(tool_id)
