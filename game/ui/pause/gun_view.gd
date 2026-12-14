extends SubViewportContainer
## The player's gun in real 3D for the pause screen: its own small world, side on with the muzzle to
## the left, framed from the model's bounds. Renders only while shown.

const GunDisplay := preload("res://weapons/gun_display.tscn")
const YAW_DEG := -14.0

var _viewport: SubViewport
var _camera: Camera3D
var _gun: Node3D


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	add_child(_viewport)

	var pivot := Node3D.new()
	pivot.rotation_degrees = Vector3(0.0, YAW_DEG, 0.0)
	_viewport.add_child(pivot)
	_gun = GunDisplay.instantiate()
	pivot.add_child(_gun)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_viewport.add_child(_camera)
	_light_gun()
	_frame()
	resized.connect(_frame)
	visibility_changed.connect(_refresh_update_mode)
	_refresh_update_mode()


## The lights are omnis and the environment sits on the camera: a second sun or `WorldEnvironment`
## would count as the level's own.
func _light_gun() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.62, 0.68)
	env.ambient_light_energy = 0.7
	_camera.environment = env
	for spot: Array in [[Vector3(-1.2, 0.9, -0.8), Color(1.0, 0.95, 0.9), 2.0],
			[Vector3(-0.8, 0.2, 1.1), Color(0.9, 0.55, 0.68), 1.0]]:
		var lamp := OmniLight3D.new()
		lamp.position = spot[0]
		lamp.light_color = spot[1]
		lamp.light_energy = spot[2]
		lamp.omni_range = 6.0
		_viewport.add_child(lamp)


## The model under `_gun`, or null when the file failed to load.
func gun_model() -> Node3D:
	var holder: Node = _gun.get_node_or_null(^"Model") if _gun != null else null
	return holder.get_child(0) as Node3D if holder != null and holder.get_child_count() > 0 else null


## Puts on the pieces of `mode` (pistol, rifle or volley) and reframes.
func set_mode(mode: StringName) -> void:
	_gun.set(&"mode", String(mode))
	_frame()


func _refresh_update_mode() -> void:
	_viewport.render_target_update_mode = (SubViewport.UPDATE_ALWAYS if is_visible_in_tree()
			else SubViewport.UPDATE_DISABLED)


func _frame() -> void:
	var box := AABB()
	var found: bool = false
	for node: Node in _gun.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.visible:
			continue # another mode's piece
		var local: AABB = mesh.global_transform * mesh.get_aabb()
		box = box.merge(local) if found else local
		found = true
	if not found or size.y <= 0.0:
		return
	var centre: Vector3 = box.get_center()
	# Side on from -X: the muzzle (-Z) is on the left of the screen.
	_camera.look_at_from_position(centre + Vector3(-box.size.length() * 2.0, 0.0, 0.0), centre, Vector3.UP)
	var aspect: float = size.x / size.y
	var wide: float = maxf(box.size.z, box.size.x)
	# Orthogonal `size` is the view's height.
	_camera.size = maxf(box.size.y, wide / aspect) * 1.12
