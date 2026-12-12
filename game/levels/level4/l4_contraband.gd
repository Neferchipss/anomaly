class_name L4Contraband
extends Area3D
## Level 4's Contraband (D-006 proposal C): a bone-white satchel with an ink-black strap that sits in
## the Tool Secret pocket. Walk into it and it reports to the `Ledger`, once. Stand-in art until the
## Contraband kit lands (the Ledger only needs the id).

const BONE := Color(0.92, 0.89, 0.81)
const INK := Color(0.08, 0.07, 0.08)

@export var level_id: StringName = &"level_4"
@export var contraband_id: StringName = &"l4_contraband"

## Injected by tests; the `Ledger` autoload when null.
var ledger: Node = null
var taken: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0xFFFFFFFF
	monitoring = true
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	shape.shape = sphere
	shape.position.y = 0.5
	add_child(shape)
	var case := MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = Vector3(0.5, 0.34, 0.3)
	case.mesh = body
	case.position.y = 0.3
	case.material_override = _material(BONE)
	add_child(case)
	var strap := MeshInstance3D.new()
	var band := BoxMesh.new()
	band.size = Vector3(0.1, 0.36, 0.32)
	strap.mesh = band
	strap.position.y = 0.3
	strap.material_override = _material(INK)
	add_child(strap)
	body_entered.connect(_on_body_entered)
	var book: Node = ledger if ledger != null else get_node_or_null(^"/root/Ledger")
	if book != null and (book.call(&"get_level", level_id)["items"]["contraband"] as Array).has(String(contraband_id)):
		# Already in the Ledger: nothing left to take on a replay.
		taken = true
		visible = false
		monitoring = false


func _on_body_entered(body: Node3D) -> void:
	if taken or not (body is CharacterBody3D and body.has_method(&"launch")):
		return
	taken = true
	var book: Node = ledger if ledger != null else get_node_or_null(^"/root/Ledger")
	if book != null:
		book.call(&"report_contraband", level_id, contraband_id)
	visible = false
	set_deferred(&"monitoring", false)


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
