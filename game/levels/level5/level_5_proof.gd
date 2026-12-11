extends Node3D
## Proof scene for Level 5 (#603). Not shipped. Run through the screenshot rig (`game/tools/shots/task-603.json`):
## the assembled level with its roofs and ceilings hidden (collision stays), the HUD and Player out of frame, and
## the walking route drawn as a dotted line so the top-down overview shows how the four pieces join.

const LEVEL := preload("res://levels/level5/level_5.tscn")
const ROUTE: Array[Vector3] = [
	Vector3(0, 0.5, -2), Vector3(0, -9.5, -120), Vector3(0, -15.5, -222), Vector3(0, -15.5, -236),
	Vector3(0, -15.5, -250), Vector3(0, -15.5, -258), Vector3(-15, -15.5, -272), Vector3(-15, -21.5, -282),
	Vector3(-15, -21.5, -296), Vector3(-15, -19, -350), Vector3(-15, -16, -396), Vector3(-15, -12, -444),
	Vector3(-15, -7.5, -500),
]


func _ready() -> void:
	var level: Node3D = LEVEL.instantiate() as Node3D
	add_child(level)
	for n: String in ["HUD", "DeathScreen", "LevelClearScreen"]:
		var node: Node = level.get_node_or_null(NodePath(n))
		if node is CanvasLayer:
			(node as CanvasLayer).visible = false
	var player := level.get_node_or_null(^"Player") as Node3D
	if player != null:
		player.visible = false
	var boss := level.get_node_or_null(^"BossHall") as Node3D
	for c: Node in level.find_children("*", "CSGShape3D", true, false):
		var csg := c as CSGShape3D
		var is_lid: bool = c.name in [&"Roof", &"YardLid", &"Ceiling"]
		if not is_lid and boss != null and boss.is_ancestor_of(c) and csg.global_position.y - boss.global_position.y > 20.0:
			is_lid = true
		if is_lid:
			csg.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.1, 0.8)
	for i: int in range(ROUTE.size() - 1):
		var a: Vector3 = ROUTE[i]
		var b: Vector3 = ROUTE[i + 1]
		var steps: int = maxi(int(a.distance_to(b) / 4.0), 1)
		for s: int in range(steps):
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(3.0, 1.0, 3.0)
			mi.mesh = bm
			mi.material_override = mat
			mi.position = a.lerp(b, float(s) / float(steps))
			add_child(mi)
