class_name L3CrackedBarricade
extends StaticBody3D
## A cracked sheet-metal barricade that only a satchel blast opens (#393, C3B).
## Listens to `Events.explosion` (the satchel's blast; rifle and volley fire never emit it), so bullets,
## melee and the grapple leave it standing. Opens when the blast sphere touches the barricade's box.

signal opened

var is_open: bool = false

@onready var _shape: CollisionShape3D = $Collision
@onready var _panels: Node3D = $Panels


func _ready() -> void:
	Events.explosion.connect(_on_explosion)


func _on_explosion(origin: Vector3, radius: float, _force: float, _source: Node) -> void:
	if is_open:
		return
	var half: Vector3 = (_shape.shape as BoxShape3D).size * 0.5
	var local: Vector3 = _shape.global_transform.affine_inverse() * origin
	var nearest := Vector3(clampf(local.x, -half.x, half.x), clampf(local.y, -half.y, half.y), clampf(local.z, -half.z, half.z))
	if local.distance_to(nearest) <= radius:
		open()


func open() -> void:
	if is_open:
		return
	is_open = true
	_shape.set_deferred(&"disabled", true)
	_panels.visible = false
	opened.emit()
