extends NavigationRegion3D
## An arena's navmesh (#800), on the navigation map only while the player is inside that arena.
## An assembled level is one navigation map: without this, enemies in a part with no navmesh of its own
## (the Hanging Derrick, the connectors) would path toward a neighbour's mesh instead of walking at the player.
## With no player to be found (bake, headless checks) the region stays on.

## How far outside the navmesh's footprint the player still counts as inside (ledges, wall tops).
const MARGIN_M := 2.0

var _footprint: Rect2
var _player: Node3D


func _ready() -> void:
	# `level_streaming.gd` disables whole pieces; the region must still hear that the player left.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var vertices: PackedVector3Array = navigation_mesh.get_vertices()
	_footprint = Rect2(Vector2(vertices[0].x, vertices[0].z), Vector2.ZERO)
	for v: Vector3 in vertices:
		_footprint = _footprint.expand(Vector2(v.x, v.z))
	_footprint = _footprint.grow(MARGIN_M)


func _physics_process(_delta: float) -> void:
	var player: Node3D = _find_player()
	var on: bool = player == null
	if not on:
		var local: Vector3 = to_local(player.global_position)
		on = _footprint.has_point(Vector2(local.x, local.z))
	# Straight to the server: `set_navigation_map(RID())` is a no-op on a region that uses the world's map.
	var map: RID = get_world_3d().navigation_map if on else RID()
	if NavigationServer3D.region_get_map(get_rid()) != map:
		NavigationServer3D.region_set_map(get_rid(), map)


## The level's own player (a sibling of the arena pieces), else whatever the enemies would chase.
func _find_player() -> Node3D:
	if is_instance_valid(_player) and _player.is_inside_tree():
		return _player
	var node: Node = get_parent()
	while node != null:
		_player = node.get_node_or_null(^"Player") as Node3D
		if _player != null:
			return _player
		node = node.get_parent()
	return EnemyBase.find_player_cached(get_tree())
