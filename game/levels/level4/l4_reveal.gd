extends RefCounted
## Picture-only fixes from the reveal walk (#2157), applied to the assembled level: the join walls and floors
## wear the Rampart's painted concrete, and the long trench and gallery walls get decals and buttresses.
## Nothing here has collision.

const WALL := "A1CheckpointRampart/Geometry/Walls/BakedMeshes/BakedMesh_0_m_wallLo"
const FLOOR := "A1CheckpointRampart/Geometry/Floors/BakedMeshes/BakedMesh_0_m_floor"
const DECAL := "res://art/env/level4/decals/l4_decal_%02d.png"

## Join boxes (paths in the level) that wear the floor; every other join box wears the wall.
const FLOORS: Array[String] = [
	"GalleryPatch/FloorMain", "GalleryPatch/FloorBesideChuteSouth", "GalleryPatch/FloorBesideChuteNorth",
	"ExitRun/Floor",
]
const PATCHES: Array[String] = ["TrenchPatch", "GalleryPatch", "YardOverlook", "ExitRun"]

## Trench side walls: their inner faces, their length, and the spacing of the marks and buttresses.
const TRENCH_FACE_X := 15.5
const TRENCH_END_Z := -232.0
const MARK_STEP_M := 12.0
const BUTTRESS_STEP_M := 24.0
## Sheet cells and widths, in the order they repeat: craters, bullet hits, cracks, scorch.
const MARKS: Array = [[3, 3.2], [15, 4.0], [0, 4.5], [5, 2.8], [2, 4.2], [4, 3.0], [1, 3.6]]


static func apply(level: Node3D) -> void:
	_paint(level)
	_dress_trench(level)


static func _paint(level: Node3D) -> void:
	var wall: Material = (level.get_node(WALL) as MeshInstance3D).get_active_material(0)
	var floor_material: Material = (level.get_node(FLOOR) as MeshInstance3D).get_active_material(0)
	for group: String in PATCHES:
		for n: Node in level.get_node(group).find_children("*", "CSGBox3D", false, false):
			var box := n as CSGBox3D
			# generated overlook bars stay dark steel; the exit frame is a light
			if String(box.name).begins_with("@") or String(box.name).begins_with("ExitFrame"):
				continue
			box.material = floor_material if FLOORS.has("%s/%s" % [group, box.name]) else wall


## Ground height along the trench walk (the rim at 3.84 m, the trench floor at 1.28 m).
static func ground_y(z: float) -> float:
	if z > -20.0:
		return 0.0
	if z < -108.0 and z > -184.0:
		return 1.28
	return 3.84


static func _dress_trench(level: Node3D) -> void:
	var group := Node3D.new()
	group.name = "RevealWalls"
	level.add_child(group)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.35, 18.0, 1.4)
	mesh.material = (level.get_node(WALL) as MeshInstance3D).get_active_material(0)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	var posts: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var i: int = 0 if side < 0.0 else 3
		var z: float = -6.0 if side < 0.0 else -12.0
		while z > TRENCH_END_Z:
			var row: Array = MARKS[i % MARKS.size()]
			var lift: float = 2.4 + float(i % 3) * 1.1
			group.add_child(_decal(int(row[0]), float(row[1]),
					Vector3(side * TRENCH_FACE_X, ground_y(z) + lift, z), Vector3(-side, 0.0, 0.0)))
			i += 1
			z -= MARK_STEP_M
		var at: float = -18.0 if side < 0.0 else -30.0
		while at > TRENCH_END_Z:
			posts.append(Vector3(side * (TRENCH_FACE_X - 0.17), 8.0, at))
			at -= BUTTRESS_STEP_M
	multi.instance_count = posts.size()
	for i: int in posts.size():
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, posts[i]))
	var instance := MultiMeshInstance3D.new()
	instance.name = "Buttresses"
	instance.multimesh = multi
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(instance)


## A decal projects along its local -Y, so +Y is the wall's normal and -Z is the top of the picture.
static func _decal(cell: int, width: float, at: Vector3, normal: Vector3) -> Decal:
	var d := Decal.new()
	d.texture_albedo = load(DECAL % cell) as Texture2D
	var aspect: float = float(d.texture_albedo.get_height()) / float(d.texture_albedo.get_width())
	d.size = Vector3(width, 0.6, width * aspect)
	d.basis = Basis(normal.cross(Vector3.DOWN), normal, Vector3.DOWN)
	d.position = at
	d.distance_fade_enabled = true
	d.distance_fade_begin = 50.0
	d.distance_fade_length = 15.0
	return d
