extends Node
## Shared base of the kill-burst Looks: listens to `Events.enemy_killed`, spawns visuals into the current
## scene (never pickups, never drops) and counts bursts for tests.

var burst_count: int = 0


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)


func _exit_tree() -> void:
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	if not _enabled():
		return
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	if enemy is Node3D and is_instance_valid(enemy) and (enemy as Node3D).is_inside_tree():
		origin = (enemy as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
	burst_count += 1
	_burst(origin, by_weakpoint)


func _enabled() -> bool:
	return true


func _burst(_origin: Vector3, _by_weakpoint: bool) -> void:
	pass


func _world() -> Node:
	var scene: Node = get_tree().current_scene
	return scene if scene != null else get_tree().root


## One-shot CPU burst that frees itself.
func _spawn_particles(origin: Vector3, count: int, color: Color, mesh: Mesh, speed: Vector2, gravity: float, scale_range: Vector2) -> CPUParticles3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = minf(Tune.data.bad_idea_look_life_s, 3.0)
	p.mesh = mesh
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0.0, -gravity, 0.0)
	p.scale_amount_min = scale_range.x
	p.scale_amount_max = scale_range.y
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.add_to_group(&"bad_idea_look")
	_world().add_child(p)
	p.global_position = origin
	p.emitting = true
	get_tree().create_timer(Tune.data.bad_idea_look_life_s).timeout.connect(p.queue_free)
	return p
