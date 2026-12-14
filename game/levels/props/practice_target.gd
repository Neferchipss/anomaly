extends StaticBody3D
## A standing scrap target with an amber weakpoint for Level 1's shooting lesson. It breaks apart: one hit
## on the amber plate, or two on the barrel. (`weapons/dev/target_dummy.tscn` is its dev twin with a damage
## read-out; dev content is left out of the exported game.)

## A shot landed; `weak` = on the amber plate.
signal struck(weak: bool)
signal broken()

const FLASH_S := 0.06
const BASE_COLOR := Color(0.75, 0.75, 0.75)
const BODY_HITS := 2
const FALL_S := 0.45
## Pieces thrown when it breaks: where each starts (local) and where it comes to rest.
const PIECES: Array[Array] = [
	[Vector3(-0.25, 1.2, 0.1), Vector3(-0.9, 0.07, 0.5)],
	[Vector3(0.25, 1.1, 0.1), Vector3(0.85, 0.07, 0.35)],
	[Vector3(0.0, 0.85, 0.3), Vector3(0.2, 0.07, 1.0)],
	[Vector3(-0.2, 0.55, 0.1), Vector3(-0.55, 0.07, -0.55)],
	[Vector3(0.22, 0.5, -0.1), Vector3(0.6, 0.07, -0.4)],
	[Vector3(0.0, 1.4, -0.2), Vector3(-0.15, 0.07, -0.95)],
	[Vector3(0.0, 2.4, 0.0), Vector3(0.35, 0.05, 0.7)],
]

var hit_count: int = 0
var is_broken: bool = false
var _last_frame: int = -1

@onready var _mesh: MeshInstance3D = %Mesh


func _ready() -> void:
	var head: Damageable = $Damageable
	head.max_health = INF
	head.damaged.connect(func(_amount: float, _source: Node, weak: bool) -> void: _hit(weak))


func apply_damage(_amount: float, _source: Node) -> void:
	_hit(false)


func _hit(weak: bool) -> void:
	# one shot counts once, however many shapes it crossed
	var frame: int = Engine.get_physics_frames()
	if is_broken or frame == _last_frame:
		return
	_last_frame = frame
	hit_count += 1
	var material := _mesh.get_surface_override_material(0) as StandardMaterial3D
	material.albedo_color = Color.WHITE
	create_tween().tween_property(material, "albedo_color", BASE_COLOR, FLASH_S).set_delay(FLASH_S)
	if weak or hit_count >= BODY_HITS:
		_break()
	else:
		rotation.z = deg_to_rad(5.0)
	struck.emit(weak)


func _break() -> void:
	is_broken = true
	rotation.z = 0.0
	set_deferred(&"collision_layer", 0)
	$Head.set_deferred(&"collision_layer", 0)
	for part: NodePath in [^"Mesh", ^"Patch", ^"Plate", ^"Ring", ^"Head/Mesh"]:
		(get_node(part) as Node3D).visible = false
	# a snapped-off stump of the post stays
	var post := $Post as MeshInstance3D
	post.scale.y = 0.35
	post.position.y = 0.33
	var skin: Material = _mesh.get_surface_override_material(0)
	var plate: Material = ($Plate as MeshInstance3D).get_surface_override_material(0)
	for i: int in PIECES.size():
		var box := BoxMesh.new()
		box.size = Vector3(0.34 - 0.02 * i, 0.1, 0.24 + 0.015 * i)
		box.material = plate if i == PIECES.size() - 1 else skin
		var piece := MeshInstance3D.new()
		piece.mesh = box
		piece.position = PIECES[i][0]
		add_child(piece)
		var tween: Tween = create_tween().set_parallel()
		tween.tween_property(piece, "position:x", (PIECES[i][1] as Vector3).x, FALL_S)
		tween.tween_property(piece, "position:z", (PIECES[i][1] as Vector3).z, FALL_S)
		tween.tween_property(piece, "position:y", (PIECES[i][1] as Vector3).y, FALL_S) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_property(piece, "rotation", Vector3(0.0, 1.3 * i, 0.12), FALL_S)
	broken.emit()
