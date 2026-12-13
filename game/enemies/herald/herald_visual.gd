class_name HeraldVisual
extends Node3D
## Herald rig: `herald.glb` (#521, optimised #849) under the comic shader with an ink hull. Parts:
## `body`, `stilt_l`, `stilt_r`, `horn_crown` (amber, the only amber on the enemy) and
## `horn_crown_broken` (hidden until the crown breaks). Colours follow kb/references/herald.md.

const AMBER := Color(1.0, 0.698, 0.1216, 1.0) # #ffb21f
const CROWN_Y := 3.15
const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const GLB_PATH := "res://art/enemies/herald/herald.glb"
const PART_NAMES: Array[String] = ["body", "stilt_l", "stilt_r", "horn_crown", "horn_crown_broken"]
const HORN_MATERIAL_NAME := "herald_horn"
const OUTLINE_GROW_M := 0.012
const BLAST_LEAN_RAD := 0.44 # ~25 degrees

var body: Node3D
var stilt_l: Node3D
var stilt_r: Node3D
var horn_crown: Node3D
var horn_crown_broken: Node3D

var _lean: float = 0.0
var _lean_target: float = 0.0
var _model: Node3D
var _body_rest_y: float = 0.0
var _body_meshes: Array[MeshInstance3D] = []
var _flash_left: float = 0.0
var _dying: bool = false
var _death_nodes: Array[Node] = []

## Farthest-LOD triangle ceiling for the model (#1323, `EnemyLod`).
const FAR_LOD_TRIS := 6000
const DEATH_PIECE_LIFE_S := 3.0
const TOPPLE_BUCKLE_S := 0.3
const TOPPLE_FALL_S := 0.7
const CROWN_BURST_S := 0.25
const INK := Color(0.078, 0.063, 0.071, 1.0) # #141012
const SPARK := Color(1.0, 0.93, 0.7, 1.0)


func _ready() -> void:
	if body == null:
		build()


func build() -> void:
	if body != null:
		return
	_model = GLB_LOADER.new()
	_model.name = "Model"
	_model.set("glb_path", GLB_PATH)
	_model.set("disable_shadows", false)
	add_child(_model)
	var parts: Dictionary = {}
	for part_name: String in PART_NAMES:
		var part := _model.find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			push_error("HeraldVisual: %s has no part %s" % [GLB_PATH, part_name])
			_model.queue_free()
			_model = null
			return
		parts[part_name] = part
	EnemyLod.apply(_model, "herald", FAR_LOD_TRIS)
	_apply_materials(parts)
	body = parts["body"]
	stilt_l = parts["stilt_l"]
	stilt_r = parts["stilt_r"]
	horn_crown = parts["horn_crown"]
	horn_crown_broken = parts["horn_crown_broken"]
	horn_crown_broken.visible = false
	_body_rest_y = body.position.y
	for part_name: String in ["body", "stilt_l", "stilt_r"]:
		_body_meshes.append(parts[part_name])
	_sync_hitbox()


## The glb's materials under the shared comic shader with an ink hull. The horn material
## (`herald_horn`, the only amber on the enemy) gets a faint amber emission.
func _apply_materials(parts: Dictionary) -> void:
	var shared: Dictionary = {} # source Material -> ShaderMaterial
	for part_name: String in PART_NAMES:
		var part: MeshInstance3D = parts[part_name]
		for i: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			if not shared.has(source):
				shared[source] = _make_model_mat(source)
			part.set_surface_override_material(i, shared[source])


func _make_model_mat(source: BaseMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", Color.WHITE if source.albedo_texture != null else source.albedo_color)
	if source.albedo_texture != null:
		mat.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	mat.set_shader_parameter(&"band_mid_brightness", 0.70)
	mat.set_shader_parameter(&"band_shadow_brightness", 0.48)
	mat.set_shader_parameter(&"shadow_tint_strength", 0.30)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	mat.set_shader_parameter(&"specular_exponent", 18.0)
	if source.resource_name == HORN_MATERIAL_NAME:
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", 0.06)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	ink.albedo_color = INK
	mat.next_pass = ink
	return mat


## The loaded glb root (`null` when it failed to load), for the model test.
func get_model() -> Node3D:
	return _model


## Centre of the real crown mesh in world space.
func _crown_centre() -> Vector3:
	var mi := horn_crown as MeshInstance3D
	if mi == null or mi.mesh == null:
		return horn_crown.global_position
	return mi.global_transform * mi.get_aabb().get_center()


## The scene's `CrownHitbox` (a sibling of the visual root) rides on the real crown mesh.
func _sync_hitbox() -> void:
	if horn_crown == null or not is_inside_tree():
		return
	var parent := get_parent()
	var hb := parent.get_node_or_null("CrownHitbox") as Node3D if parent != null else null
	if hb != null:
		hb.global_position = _crown_centre()


## World position the cables leave from (the horns).
func get_crown_world_position() -> Vector3:
	if horn_crown != null and horn_crown.is_inside_tree():
		return _crown_centre()
	return global_position + Vector3(0.0, CROWN_Y, 0.0)


func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


func break_crown() -> void:
	if horn_crown != null:
		horn_crown.visible = false
	if horn_crown_broken != null:
		horn_crown_broken.visible = true


## Leans back during the horn-blast tell, springs forward on the blast.
func set_blast_lean(active: bool) -> void:
	_lean_target = BLAST_LEAN_RAD if active else 0.0


func flash(_is_weakpoint: bool) -> void:
	_flash_left = 0.08


func update_pose(delta: float, moving: float) -> void:
	if body == null or stilt_l == null or _dying:
		return
	_lean = lerpf(_lean, _lean_target, clampf(delta * 12.0, 0.0, 1.0))
	body.rotation.x = -_lean
	# Two-beat stilt stride.
	var t: float = float(Time.get_ticks_msec()) * 0.004
	var swing: float = sin(t) * 0.25 * clampf(moving, 0.0, 1.0)
	stilt_l.rotation.x = swing
	stilt_r.rotation.x = -swing
	var spread: float = _lean * 0.6
	stilt_l.rotation.z = spread
	stilt_r.rotation.z = -spread
	_sync_hitbox()


func _flat_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


func _exit_tree() -> void:
	for n: Node in _death_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_death_nodes.clear()


func is_dying() -> bool:
	return _dying


## Death (#478): the stilts buckle and the Herald topples forward like a felled tower while the
## horns break off and bounce. A crown (weakpoint) kill bursts the horns first, in ink and sparks
## (ink only with gore on), then the body falls. Total ~1.2 s; every piece is freed within 4 s.
func play_death(by_weakpoint: bool) -> void:
	if _dying or body == null:
		return
	_dying = true
	_flash_left = 0.0
	var delay: float = 0.0
	if by_weakpoint:
		_burst_horns()
		delay = CROWN_BURST_S
	else:
		_drop_horns()
	var tw: Tween = create_tween()
	tw.tween_interval(delay)
	# Buckle: stilts fold, torso drops and tips a little.
	tw.set_parallel(true)
	tw.tween_property(stilt_l, "rotation:x", -0.5, TOPPLE_BUCKLE_S).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(stilt_r, "rotation:x", 0.35, TOPPLE_BUCKLE_S).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(body, "position:y", _body_rest_y - 0.45, TOPPLE_BUCKLE_S).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "rotation:x", -0.2, TOPPLE_BUCKLE_S).set_trans(Tween.TRANS_QUAD)
	tw.set_parallel(false)
	# Fall forward about the feet, accelerating, with a small rebound on impact.
	tw.tween_property(self, "rotation:x", -PI * 0.5, TOPPLE_FALL_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "rotation:x", -PI * 0.5 + 0.06, 0.08)
	tw.tween_property(self, "rotation:x", -PI * 0.5, 0.08)


func _horn_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if horn_crown is MeshInstance3D:
		out.append(horn_crown as MeshInstance3D)
	return out


func _world_root() -> Node:
	return get_tree().root if is_inside_tree() else null


## Each horn becomes a short-lived RigidBody3D that is freed after DEATH_PIECE_LIFE_S.
func _drop_horns() -> void:
	var root: Node = _world_root()
	if root == null or horn_crown == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for horn: MeshInstance3D in _horn_nodes():
		var rb := RigidBody3D.new()
		rb.top_level = false
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.3
		shape.shape = sphere
		rb.add_child(shape)
		var mesh := MeshInstance3D.new()
		mesh.mesh = horn.mesh
		mesh.material_override = horn.get_surface_override_material(0)
		rb.add_child(mesh)
		root.add_child(rb)
		rb.global_transform = horn.global_transform
		rb.linear_velocity = Vector3(rng.randf_range(-2.0, 2.0), rng.randf_range(2.0, 4.5), rng.randf_range(-2.0, 2.0))
		rb.angular_velocity = Vector3(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0))
		rb.physics_material_override = _bouncy()
		_death_nodes.append(rb)
		_free_later(rb, DEATH_PIECE_LIFE_S)
	horn_crown.visible = false


func _bouncy() -> PhysicsMaterial:
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.5
	pm.friction = 0.6
	return pm


## Crown kill: the horns fly off in a spray of sparks and (gore on) ink.
func _burst_horns() -> void:
	_drop_horns()
	var root: Node = _world_root()
	if root == null:
		return
	var at: Vector3 = get_crown_world_position()
	_death_particles(root, at, SPARK, 18, 0.06, &"herald_death_sparks", true)
	if Tune.data.gore_enabled:
		_death_particles(root, at, INK, 24, 0.1, &"herald_death_ink", false)


func _death_particles(root: Node, at: Vector3, color: Color, amount: int, size: float,
		group: StringName, emissive: bool) -> void:
	var p := CPUParticles3D.new()
	p.add_to_group(group)
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0.0, -12.0, 0.0)
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	p.mesh = m
	var mat := _flat_mat(color)
	if emissive:
		mat.emission_enabled = true
		mat.emission = color
	p.material_override = mat
	root.add_child(p)
	p.global_position = at
	_death_nodes.append(p)
	_free_later(p, DEATH_PIECE_LIFE_S)


func _free_later(node: Node, seconds: float) -> void:
	# the node's own method, so the connection goes away with a node that is freed first
	get_tree().create_timer(seconds).timeout.connect(node.queue_free)
