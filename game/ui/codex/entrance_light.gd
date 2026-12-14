class_name EntranceLight
extends Node
## #2116: the entrance cards light the enemy, not the picture. The enemy's meshes also sit on a lit visual
## layer; a second camera (same pose and lens as the shot's) renders only that layer into a transparent
## `SubViewport`, and `EnemyIntro` draws that texture over the dimmed, dotted world. Two hard lights reach
## only that layer: a white key from the camera side and a warm rim from behind. The mask is a pass of
## the enemy alone, not a brighter screen, so everything else stays as dark as the dim makes it.

## Visual layer 20, the lit enemy.
const LIT_LAYER := 1 << 19
const KEY_COLOUR := Color("#fff1da")
const RIM_COLOUR := Color("#ff9a3c")
## No enemy mesh is longer than this (metres).
const BODY_MAX_M := 9.0
## Names under a shot root that are never the enemy.
const NOT_ENEMY: Array[StringName] = [&"Props", &"Shot", &"Sfx"]

var texture: Texture2D:
	get:
		return _viewport.get_texture() if _viewport != null else null

var _viewport: SubViewport
var _camera: Camera3D
var _source: Camera3D
var _key: DirectionalLight3D
var _rim: DirectionalLight3D
## [[VisualInstance3D, layers before]], so a live enemy gets its own layers back.
var _marked: Array = []


## The nodes of `shot` that are the enemy: meta `lit_nodes` (paths from the root) or, without it, the
## first Node3D child that is not the camera, a light, particles or props and has meshes below it.
static func enemy_nodes(shot: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var named: Variant = shot.get_meta(&"lit_nodes") if shot.has_meta(&"lit_nodes") else null
	if named is Array:
		for path: Variant in named:
			var node := shot.get_node_or_null(NodePath(String(path))) as Node3D
			if node != null:
				out.append(node)
		return out
	for child: Node in shot.get_children():
		if not child is Node3D or child is Camera3D or child is Light3D or child is CPUParticles3D \
				or child is GPUParticles3D or NOT_ENEMY.has(child.name):
			continue
		if not (child as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty() \
				or child is MeshInstance3D:
			out.append(child as Node3D)
			break
	return out


## Builds the mask for `shot` (in the tree, in the world it plays in). False = no enemy meshes found.
## `roots` names the enemy's own nodes (a live enemy); empty = `enemy_nodes(shot)`.
func setup(shot: Node3D, source: Camera3D, size: Vector2i, roots: Array[Node3D] = []) -> bool:
	_source = source
	var count := 0
	for root: Node3D in (roots if not roots.is_empty() else enemy_nodes(shot)):
		var meshes: Array[Node] = root.find_children("*", "VisualInstance3D", true, false)
		if root is VisualInstance3D:
			meshes.append(root)
		for node: Node in meshes:
			# A live enemy also carries effects (an aim beam): anything longer than a body is not one.
			if node is Light3D or _longest(node as VisualInstance3D) > BODY_MAX_M:
				continue
			_marked.append([node, (node as VisualInstance3D).layers])
			(node as VisualInstance3D).layers |= LIT_LAYER
			count += 1
	if count == 0:
		return false
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.size = size
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	shot.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.cull_mask = LIT_LAYER
	_camera.environment = _mask_environment(source)
	_camera.compositor = source.compositor if source.compositor != null else _world_compositor(source)
	_viewport.add_child(_camera)
	_camera.current = true
	_key = _light(KEY_COLOUR, 1.15)
	_rim = _light(RIM_COLOUR, 1.8)
	for light: DirectionalLight3D in [_key, _rim]:
		shot.add_child(light)
	shot.add_child(self)
	sync()
	return true


func _light(colour: Color, energy: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.light_cull_mask = LIT_LAYER
	light.layers = LIT_LAYER # a camera culls lights by the light's own layers too
	light.shadow_enabled = false
	light.light_specular = 0.0
	return light


## The level's look (ambient, tonemap) on a clear background, so the enemy matches the dark pass under it.
func _mask_environment(source: Camera3D) -> Environment:
	var base: Environment = source.environment
	if base == null:
		var world: World3D = source.get_world_3d()
		base = world.environment if world.environment != null else world.fallback_environment
	var env: Environment = base.duplicate() if base != null else Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.fog_enabled = false
	return env


func _world_compositor(source: Camera3D) -> Compositor:
	for node: Node in source.get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var world := node as WorldEnvironment
		if world.compositor != null:
			return world.compositor
	return null


static func _longest(node: VisualInstance3D) -> float:
	return (node.global_transform * node.get_aabb()).get_longest_axis_size()


## Takes the pass away again and gives the meshes their old layers back.
func remove() -> void:
	for pair: Array in _marked:
		if is_instance_valid(pair[0]):
			(pair[0] as VisualInstance3D).layers = pair[1]
	_marked.clear()
	for node: Node in [_viewport, _key, _rim]:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_viewport = null
	if is_inside_tree():
		get_parent().remove_child(self)
	queue_free()


## Copies the shot camera (after any shift) and aims the two lights from it.
func sync() -> void:
	if _source == null or not is_instance_valid(_source) or _camera == null:
		return
	_camera.global_transform = _source.global_transform
	_camera.fov = _source.fov
	_camera.near = _source.near
	_camera.far = _source.far
	_camera.projection = _source.projection
	_camera.size = _source.size
	_camera.h_offset = _source.h_offset
	_camera.v_offset = _source.v_offset
	_camera.keep_aspect = _source.keep_aspect
	var basis: Basis = _source.global_transform.basis
	# Key: along the lens, a little from above-left. Rim: against the lens, from behind on the right.
	_key.global_transform = Transform3D(basis * Basis.from_euler(Vector3(deg_to_rad(-22.0), deg_to_rad(18.0), 0.0)),
			_source.global_position)
	_rim.global_transform = Transform3D(basis * Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(180.0 - 38.0), 0.0)),
			_source.global_position)
