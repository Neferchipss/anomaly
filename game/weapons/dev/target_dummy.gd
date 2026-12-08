extends StaticBody3D
## Dev only: a standing target that records and prints the damage it takes.

const DamageableScript := preload("res://combat/damageable.gd")
const FLASH_S := 0.06
const BASE_COLOR := Color(0.55, 0.16, 0.12)
const WEAKPOINT_COLOR := Color(1.0, 0.698, 0.122)

var damage_taken: float = 0.0
var hit_count: int = 0
var last_source: Node

@onready var _mesh: MeshInstance3D = %Mesh
@onready var _label: Label3D = %Label


func _ready() -> void:
	var head_health: DamageableScript = $Damageable
	# a practice target never dies
	head_health.max_health = INF
	head_health.damaged.connect(_on_head_damaged)


func apply_damage(amount: float, source: Node) -> void:
	_record_hit(amount, source, false)


func _on_head_damaged(amount: float, source: Node, is_weakpoint: bool) -> void:
	_record_hit(amount, source, is_weakpoint)


func _record_hit(amount: float, source: Node, is_weakpoint: bool) -> void:
	damage_taken += amount
	hit_count += 1
	last_source = source
	var tag: String = " WEAKPOINT!" if is_weakpoint else ""
	_label.text = "-%d%s\ntotal %d (%d hits)" % [roundi(amount), tag, roundi(damage_taken), hit_count]
	_label.modulate = WEAKPOINT_COLOR if is_weakpoint else Color.WHITE
	print("[target_dummy] took %s from %s, total %s" % [amount, source.name, damage_taken])
	var material := _mesh.get_surface_override_material(0) as StandardMaterial3D
	material.albedo_color = Color.WHITE
	create_tween().tween_property(material, "albedo_color", BASE_COLOR, FLASH_S).set_delay(FLASH_S)
