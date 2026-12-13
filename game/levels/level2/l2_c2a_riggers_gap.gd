class_name L2C2ARiggersGap
extends Node3D
## Level 2 connector C2A (#376): the Rigger's Gap. The player takes the grapple from a fallen rigger's perch
## (`GrapplePickup`, a real `ToolPickup`, contract `tool-unlocks`), then swings a 34 m trench with two hooks
## (16 m + 18 m). The gap starts the player without the grapple.


func _ready() -> void:
	_close_sky()
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	var unlocks: ToolUnlocks = player.get_node_or_null(^"ToolUnlocks") as ToolUnlocks
	if unlocks != null:
		unlocks.start_with([])


## #1997: three satchels clear the 20 m walls. A one-sided lid at their tops stops what rises. It is sized from
## the west wall at run time, because Level 1 cuts the gap down before it enters the tree.
func _close_sky() -> void:
	var wall: CSGBox3D = get_node_or_null(^"Geometry/Walls/WallWest") as CSGBox3D
	if wall == null:
		return
	var half_x: float = absf(wall.position.x)
	var half_z: float = wall.size.z * 0.5
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(PackedVector3Array([
		Vector3(-half_x, 0, -half_z), Vector3(-half_x, 0, half_z), Vector3(half_x, 0, half_z),
		Vector3(-half_x, 0, -half_z), Vector3(half_x, 0, half_z), Vector3(half_x, 0, -half_z),
	]))
	var col := CollisionShape3D.new()
	col.shape = shape
	var lid := StaticBody3D.new()
	lid.name = "SkyLid"
	lid.position = Vector3(0.0, wall.position.y + wall.size.y * 0.5, wall.position.z)
	lid.add_child(col)
	add_child(lid)
