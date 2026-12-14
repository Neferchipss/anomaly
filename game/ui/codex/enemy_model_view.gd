class_name EnemyModelView
extends TextureRect
## #1953: an enemy's real model on a turntable, idling, with its weakpoints ringed. Only the visual
## node of the enemy scene is shown, never the enemy itself (no AI, no groups, no damage).
## `locked` shows a flat black silhouette and no weakpoints.

## The Codex page's slot for it, at twice its size on the 720 px design screen.
const VIEW_SIZE := Vector2i(1040, 1168)
const START_YAW := PI + 0.6
const SPIN_RAD_S := 0.7
const DRAG_RAD_PER_PX := 0.01
const STICK_RAD_S := 2.6
const PITCH_MIN := -0.3
const PITCH_MAX := 0.9
const ZOOM_MIN := 0.6
const ZOOM_MAX := 2.0
const ZOOM_STEP := 1.12
const AMBER := Color("ffb21f")
## An unmet enemy: a shape on the dark page, one step lighter than it.
const UNMET := Color("4a2a33")
const INK := Color("141012")

## Turns by itself (the introduction card); otherwise the player turns it.
var spin: bool = false
var yaw: float = START_YAW
var pitch: float = 0.15
var zoom: float = 1.0
var viewport: SubViewport
var model: Node3D
## Weakpoint ids read from the enemy scene.
var weakpoint_ids: Array[StringName] = []
var locked: bool = false
## False hides the 3D weakpoint rings: the Codex draws its own callouts (#2033).
var show_rings: bool = true
## The node the cyan parry tell sits on, from the entry's `parry`; null = not parryable.
var parry_node: Node3D
var _parry_offset := Vector3.ZERO

var _camera: Camera3D
var _stage: Node3D
var _centre := Vector3.ZERO
var _radius := 1.0
var _dragging := false
## [{ "marker": Label3D, "node": Node3D or null }]: `node` is followed as the model moves.
var _markers: Array[Dictionary] = []


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	focus_mode = Control.FOCUS_NONE
	viewport = SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	_camera = Camera3D.new()
	_camera.fov = 35.0
	viewport.add_child(_camera)


func _ready() -> void:
	texture = viewport.get_texture()


## The turntable's light and sky, there only while an enemy is shown: the view waits inside every level's HUD and pause
## menu, and a level has one sun and one environment.
func _light_stage() -> void:
	_stage = Node3D.new()
	viewport.add_child(_stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, 150.0, 0.0)
	_stage.add_child(sun)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d2bb8d")
	env.ambient_light_energy = 0.7
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_stage.add_child(world_env)


## Shows the enemy of a `CodexEntries` entry; an empty entry clears the view.
func show_entry(entry: Dictionary, as_locked: bool = false) -> void:
	clear()
	locked = as_locked
	if entry.is_empty():
		return
	var packed := load(entry["scene"]) as PackedScene
	if packed == null:
		return
	var root: Node3D = packed.instantiate() as Node3D
	var static_points: Dictionary = {} # id -> position in the enemy's space
	var visual: Node3D = root.get_node_or_null(^"VisualRoot") as Node3D
	if visual != null:
		for node: Node in root.find_children("*", "Node3D", true, false):
			if _is_weakpoint(node):
				static_points[node.get(&"weakpoint_id")] = _offset_in(node as Node3D, root)
		visual.owner = null
		root.remove_child(visual)
		root.free()
		model = visual
	else:
		model = root
	_light_stage()
	viewport.add_child(model)
	if model.has_method(&"update_pose"):
		model.call(&"update_pose", 0.0, 0.0)
	_frame()
	_add_weakpoints(static_points)
	_find_parry(entry.get("parry", {}))
	yaw = START_YAW + float(entry.get("turn", 0.0))
	if locked:
		_blacken()
	_place_camera()


func clear() -> void:
	for entry: Dictionary in _markers:
		(entry["marker"] as Node).free()
	_markers.clear()
	weakpoint_ids.clear()
	parry_node = null
	_parry_offset = Vector3.ZERO
	if model != null:
		model.free()
		model = null
	if _stage != null:
		_stage.free()
		_stage = null
	yaw = START_YAW
	pitch = 0.15
	zoom = 1.0


func marker_count() -> int:
	return _markers.size()


## Where the weakpoint rings sit now, in world space (they follow the model as it moves).
func weak_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for entry: Dictionary in _markers:
		out.append((entry["marker"] as Node3D).global_position)
	return out


## Where the cyan parry tell sits now, in world space; only valid while `parry_node` is set.
func parry_point() -> Vector3:
	if parry_node == null or not is_instance_valid(parry_node) or not parry_node.is_inside_tree():
		return Vector3.ZERO
	return parry_node.to_global(_parry_offset)


func has_parry() -> bool:
	return parry_node != null and is_instance_valid(parry_node) and parry_node.is_inside_tree()


## `world` as a point in this control's own rectangle, through the turntable camera and the
## keep-aspect-centred stretch.
func project(world: Vector3) -> Vector2:
	var pixel: Vector2 = _camera.unproject_position(world)
	var source := Vector2(VIEW_SIZE)
	var factor: float = minf(size.x / source.x, size.y / source.y)
	if factor <= 0.0:
		return Vector2.ZERO
	return (size - source * factor) * 0.5 + pixel * factor


## True when `world` is in front of the camera (a callout behind it would flip across the view).
func faces_camera(world: Vector3) -> bool:
	return not _camera.is_position_behind(world)


func turn(delta_yaw: float, delta_pitch: float) -> void:
	yaw = wrapf(yaw + delta_yaw, -TAU, TAU)
	pitch = clampf(pitch + delta_pitch, PITCH_MIN, PITCH_MAX)
	_place_camera()


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	_place_camera()


func _process(delta: float) -> void:
	if model == null or not is_visible_in_tree():
		return
	if model.has_method(&"update_pose"):
		model.call(&"update_pose", delta, 0.0)
	for entry: Dictionary in _markers:
		if is_instance_valid(entry["node"]):
			(entry["marker"] as Node3D).global_position = (entry["node"] as Node3D).global_position
	if spin:
		turn(SPIN_RAD_S * delta, 0.0)
		return
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick != Vector2.ZERO:
		turn(-stick.x * STICK_RAD_S * delta, stick.y * STICK_RAD_S * delta)
	for device: int in Input.get_connected_joypads():
		var trigger: float = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) \
				- Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT)
		if absf(trigger) > 0.2:
			zoom_by(1.0 + trigger * delta)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(ZOOM_STEP)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / ZOOM_STEP)
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		turn(-motion.relative.x * DRAG_RAD_PER_PX, motion.relative.y * DRAG_RAD_PER_PX)
		accept_event()


func _is_weakpoint(node: Node) -> bool:
	return node.get(&"weakpoint_id") != null and bool(node.get(&"is_weakpoint"))


func _offset_in(node: Node3D, root: Node) -> Vector3:
	var at := Transform3D.IDENTITY
	var walk: Node = node
	while walk != root and walk is Node3D:
		at = (walk as Node3D).transform * at
		walk = walk.get_parent()
	return at.origin


func _add_weakpoints(static_points: Dictionary) -> void:
	for id: StringName in static_points:
		var at: Vector3 = model.transform.affine_inverse() * (static_points[id] as Vector3)
		# The Brute's hitboxes are only fitted to drum and tank under a live host: ask the model.
		if id == &"feed_drum" and model.has_method(&"get_drum_center"):
			at = model.call(&"get_drum_center")
		elif id == &"rear_tank" and model.has_method(&"get_tank_center"):
			at = model.call(&"get_tank_center")
		_add_marker(id, model.to_global(at), null)
	# Kite core and Pouncer bottles are built by the visual itself.
	for node: Node in model.find_children("*", "Node3D", true, false):
		if _is_weakpoint(node):
			_add_marker(node.get(&"weakpoint_id"), (node as Node3D).global_position, node as Node3D)
	# The boss model has no hitboxes of its own: ring its valve meshes.
	for node: Node in model.find_children("valve_*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if String(part.name).contains("broken"):
			part.visible = false
		# `valve_0` itself, not its cap or the vents.
		elif String(part.name).trim_prefix("valve_").trim_suffix("_mesh").is_valid_int():
			_add_marker(&"valve", part.to_global(part.get_aabb().get_center()), null)


func _add_marker(id: StringName, at: Vector3, follow: Node3D) -> void:
	if not weakpoint_ids.has(id):
		weakpoint_ids.append(id)
	var marker := Label3D.new()
	marker.text = "◎"
	marker.font_size = 96
	marker.outline_size = 24
	marker.modulate = AMBER
	marker.outline_modulate = INK
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.pixel_size = _radius * 0.0028
	viewport.add_child(marker)
	marker.global_position = at
	marker.visible = not locked and show_rings
	_markers.append({"marker": marker, "node": follow})


## `spec` is the entry's `parry`: a getter on the visual (`method`) or a node name inside it (`node`).
func _find_parry(spec: Dictionary) -> void:
	var found: Node3D = null
	if spec.has("method") and model.has_method(spec["method"]):
		found = model.call(spec["method"]) as Node3D
	elif spec.has("node"):
		found = model.find_child(String(spec["node"]), true, false) as Node3D
	if found == null:
		return
	parry_node = found
	_parry_offset = spec.get("offset", Vector3.ZERO)


func _frame() -> void:
	var box := AABB()
	var first := true
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
	if first:
		box = AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 2.0, 1.0))
	_centre = box.get_center()
	_radius = maxf(box.size.length() * 0.5, 0.3)


func _blacken() -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = UNMET
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		if node is MeshInstance3D:
			(node as MeshInstance3D).material_override = ink
			(node as MeshInstance3D).material_overlay = null
		else:
			(node as GeometryInstance3D).visible = false
	for node: Node in model.find_children("*", "Light3D", true, false):
		(node as Light3D).visible = false


func _place_camera() -> void:
	var distance: float = _radius / sin(deg_to_rad(_camera.fov * 0.5)) / zoom
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.transform = Transform3D(Basis.looking_at(-dir), _centre + dir * distance)
