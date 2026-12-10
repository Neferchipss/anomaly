extends "res://systems/bad_ideas/look_effect.gd"
## Red Ink Everywhere: enemy deaths splash extra red ink particles and floor/wall decals.
## Does nothing when the gore option is off (`Tune.data.gore_enabled`, read at every kill).

const RED := Color(0.78, 0.07, 0.12, 1.0)

var decal_count: int = 0

static var _splat_tex: Texture2D


func _enabled() -> bool:
	return Tune.data.gore_enabled


func _burst(origin: Vector3, _by_weakpoint: bool) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 3
	_spawn_particles(origin, Tune.data.bad_idea_red_ink_particles, RED, mesh, Vector2(3.0, 9.0), 14.0, Vector2(0.08, 0.2))
	_stamp_decals(origin)


func _stamp_decals(origin: Vector3) -> void:
	var world_node: Node = _world()
	var viewport: Viewport = world_node.get_viewport()
	if viewport == null or viewport.find_world_3d() == null:
		return
	var space: PhysicsDirectSpaceState3D = viewport.find_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(origin)
	for i: int in Tune.data.bad_idea_red_ink_decals:
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 0.2), rng.randf_range(-1.0, 1.0)).normalized()
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 5.0)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			continue
		var decal := Decal.new()
		var size: float = rng.randf_range(0.8, 1.8)
		decal.size = Vector3(size, 0.6, size)
		decal.texture_albedo = _texture()
		decal.modulate = RED
		decal.add_to_group(&"bad_idea_look")
		world_node.add_child(decal)
		var up: Vector3 = hit["normal"]
		var ref: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
		var side: Vector3 = up.cross(ref).normalized()
		decal.global_transform = Transform3D(Basis(side, up, side.cross(up)), hit["position"])
		decal_count += 1
		get_tree().create_timer(Tune.data.bad_idea_look_life_s).timeout.connect(decal.queue_free)


func _texture() -> Texture2D:
	if _splat_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.set_offset(1, 0.9)
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_splat_tex = t
	return _splat_tex
