extends StaticBody3D
## A standing scrap target with an amber weakpoint for Level 1's shooting lesson. It never dies: it flashes and
## counts its hits. (`weapons/dev/target_dummy.tscn` is its dev twin with a damage read-out; dev content is left
## out of the exported game.)

const FLASH_S := 0.06
const BASE_COLOR := Color(0.75, 0.75, 0.75)

var hit_count: int = 0

@onready var _mesh: MeshInstance3D = %Mesh


func _ready() -> void:
	var head: Damageable = $Damageable
	head.max_health = INF
	head.damaged.connect(func(_amount: float, _source: Node, _weak: bool) -> void: _hit())


func apply_damage(_amount: float, _source: Node) -> void:
	_hit()


func _hit() -> void:
	hit_count += 1
	var material := _mesh.get_surface_override_material(0) as StandardMaterial3D
	material.albedo_color = Color.WHITE
	create_tween().tween_property(material, "albedo_color", BASE_COLOR, FLASH_S).set_delay(FLASH_S)
