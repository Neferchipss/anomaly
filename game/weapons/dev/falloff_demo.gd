extends Node3D
## Dev only: fires the real gun at a damageable wall at several distances per mode, then at a
## near and a far target, and shows the damage each `hit_landed` reported.

const PLAYER := preload("res://player/player.tscn")
const DUMMY := preload("res://weapons/dev/target_dummy.tscn")
const DISTANCES: Dictionary[StringName, Array] = {
	&"pistol": [5.0, 30.0],
	&"rifle": [5.0, 15.0, 22.5, 30.0],
	&"volley": [5.0, 8.0, 11.5, 15.0],
}
## Target position for the two visible rifle shots.
const NEAR := Vector3(-2.0, 0.0, -6.0)
const FAR := Vector3(3.0, 0.0, -28.0)

var _hits: Array[float] = []
var _lines: PackedStringArray = ["damage per hit, measured from hit_landed"]
var _player: Node3D
var _gun: Node3D
var _log: Label


class Wall extends StaticBody3D:
	func apply_damage(_amount: float, _source: Node) -> void:
		pass


func _ready() -> void:
	_build_world()
	Events.hit_landed.connect(_on_hit)
	await _ticks(10)
	await _measure_table()
	await _shoot_near_and_far()
	_log.text = "\n".join(_lines)
	print(_log.text)


func _measure_table() -> void:
	var wall := Wall.new()
	_add_box(wall, Vector3(12, 8, 1), Color(0.45, 0.46, 0.48))
	wall.position = Vector3(0, 4, -40) # added on top of the player, it would push them back
	add_child(wall)
	var eye: Vector3 = (_gun.get_parent() as Node3D).global_position
	for mode: StringName in DISTANCES:
		_gun.call("set_mode", mode)
		var row: PackedStringArray = []
		for distance: float in DISTANCES[mode]:
			wall.position = Vector3(0.0, eye.y, eye.z - distance - 0.5)
			await _ticks(60)
			_hits.clear()
			await _fire()
			var total: float = 0.0
			for damage: float in _hits:
				total += damage
			row.append("%s m: %.1f" % [distance, total / maxi(_hits.size(), 1)])
		_lines.append("%s   %s" % [String(mode).to_upper(), "   ".join(row)])
	wall.free()


func _shoot_near_and_far() -> void:
	_gun.call("set_mode", &"rifle")
	var spread: float = Tune.data.rifle_spread_deg
	Tune.data.rifle_spread_deg = 0.0 # both shots must land on their target
	for at: Vector3 in [NEAR, FAR]:
		var dummy: Node3D = DUMMY.instantiate()
		dummy.position = at
		add_child(dummy)
		(dummy.get_node("%Label") as Label3D).visible = false # the tag below replaces it
		_player.rotation.y = atan2(-at.x, -at.z)
		await _ticks(30)
		_hits.clear()
		await _fire()
		var tag := Label3D.new()
		tag.text = "%d m\n-%.1f" % [roundi(Vector2(at.x, at.z).length()), _hits[0] if not _hits.is_empty() else 0.0]
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.fixed_size = true
		tag.no_depth_test = true
		tag.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		tag.pixel_size = 0.0012
		tag.font_size = 40
		tag.outline_size = 12
		tag.position = at + Vector3(0, 2.75, 0)
		add_child(tag)
	Tune.data.rifle_spread_deg = spread


func _fire() -> void:
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(1)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _on_hit(_target: Node, _point: Vector3, _normal: Vector3, damage: float, _weak: bool, _rage: bool) -> void:
	_hits.append(damage)


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.85, 0.4, 0.26)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.74, 0.68)
	environment.ambient_light_energy = 0.55
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	add_child(sun)
	var ground := StaticBody3D.new()
	_add_box(ground, Vector3(80, 1, 80), Color(0.757, 0.675, 0.569))
	ground.position.y = -0.5
	add_child(ground)
	_player = PLAYER.instantiate()
	add_child(_player)
	_gun = _player.find_children("MultiF", "", true, false)[0]
	var layer := CanvasLayer.new()
	add_child(layer)
	_log = Label.new()
	_log.position = Vector2(24, 20)
	_log.add_theme_font_size_override("font_size", 26)
	_log.add_theme_constant_override("outline_size", 8)
	_log.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_log)


func _add_box(body: StaticBody3D, size: Vector3, color: Color) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	body.add_child(instance)
