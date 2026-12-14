class_name WastelandBackdrop
extends Node3D
## The title's live 3D picture (#2029): the DEADPUMP sign at dusk on the left, the enemy cast and the wreck
## on the right. Everything is placed against the window's edges, so any aspect ratio keeps the layout; the
## camera drifts slightly and one letter of the sign flickers now and then. The sign is the only thing that glows.

const SIGN_SCENE := preload("res://art/props/title_sign/title_sign.tscn")
const WRECK_SCENE := preload("res://art/props/wreck_backdrop/wreck_backdrop.glb")
const WRECK_SCRIPT := preload("res://art/props/wreck_backdrop/wreck_backdrop.gd")

const CAM_POS := Vector3(0.0, 2.4, 12.0)
const LOOK_Y := 3.1
const DRIFT_SPEED := 0.22
const DRIFT_AMPLITUDE := Vector3(0.14, 0.06, 0.1)
## Where the middle of the sign sits, in the 1280x720 design (x, and its distance from the camera in metres).
const SIGN_DESIGN_X := 300.0
const SIGN_DEPTH := 14.0
const SIGN_WIDTH_PX := 520.0
## Height of the letters' lower edge in the design; the scaffold is stretched to reach it.
const SIGN_LETTERS_DESIGN_Y := 190.0
## Enemy models, each from its real scene: [scene, right-edge offset in design px, depth, yaw in degrees, scale].
const CAST: Array[Array] = [
	["res://enemies/jackal_pouncer/jackal_pouncer.tscn", 150.0, 7.4, 205.0, 1.0],
	["res://enemies/brute/brute.tscn", 330.0, 12.5, 195.0, 1.0],
	["res://enemies/jackal_claw/jackal_claw.tscn", 460.0, 9.8, 180.0, 1.0],
	["res://enemies/herald/herald.tscn", 580.0, 13.0, 190.0, 1.0],
]
## Kites in the sky: [design x from the right, design y, depth].
const KITES: Array[Array] = [[330.0, 120.0, 19.0], [520.0, 170.0, 26.0]]
const KITE_SCENE := "res://enemies/scrap_kite/scrap_kite.tscn"
const FLICKER_LETTER := 5
const DUNE_DEPTH := 60.0
const DUNE_WIDTH := 400.0
const DUNE_POINTS := 80
const DUNE_FILL_TOP := 4.0
const DamageableScript := preload("res://combat/damageable.gd")

var _elapsed := 0.0
var _sign: Node3D
var _sign_width := 1.0
var _sign_low := 0.0
var _cast: Array[Node3D] = []
var _kites: Array[Node3D] = []
var _wreck: Node3D
var _flicker_at := 3.0
var _flicker_left := 0.0
var _rng := RandomNumberGenerator.new()

@onready var _camera: Camera3D = %BackdropCamera
@onready var _props_root: Node3D = %PropsRoot


func _ready() -> void:
	_rng.seed = 2029
	_build_world()
	get_viewport().size_changed.connect(_layout)
	_update_camera(0.0)
	_layout()


func _process(delta: float) -> void:
	_elapsed += delta
	_update_camera(_elapsed)
	_update_flicker(delta)
	for cast_member: Node3D in _cast + _kites:
		if cast_member.has_method(&"update_pose"):
			cast_member.call(&"update_pose", delta, 0.0)
	for i: int in _kites.size():
		_kites[i].position.y = float(_kites[i].get_meta(&"base_y")) + sin(_elapsed * 1.1 + i * 2.0) * 0.18


## The two points under the sign the menu's chains hang from, in viewport pixels.
func chain_anchors() -> PackedVector2Array:
	var out := PackedVector2Array()
	if _sign == null or _camera == null:
		return out
	for side: float in [-0.27, 0.27]:
		var at: Vector3 = _sign.position + Vector3(side * _sign_width, _sign_low, 0.0)
		out.append(_camera.unproject_position(at))
	return out


## The eight letters' outline on screen, in viewport pixels.
func letters_rect() -> Rect2:
	var out := Rect2()
	for i: int in 8:
		var letter := _sign.call(&"letter", i) as MeshInstance3D
		var box: AABB = letter.get_aabb()
		for corner: int in 8:
			var at: Vector2 = _camera.unproject_position(letter.global_transform * box.get_endpoint(corner))
			out = Rect2(at, Vector2.ZERO) if i == 0 and corner == 0 else out.expand(at)
	return out


func _update_camera(t: float) -> void:
	if _camera == null:
		return
	_camera.position = CAM_POS + Vector3(
		sin(t * DRIFT_SPEED) * DRIFT_AMPLITUDE.x,
		cos(t * DRIFT_SPEED * 0.7) * DRIFT_AMPLITUDE.y,
		sin(t * DRIFT_SPEED * 0.5) * DRIFT_AMPLITUDE.z,
	)
	_camera.look_at(Vector3(0.0, LOOK_Y, CAM_POS.z - SIGN_DEPTH), Vector3.UP)


func _update_flicker(delta: float) -> void:
	if _sign == null:
		return
	if _flicker_left > 0.0:
		_flicker_left -= delta
		var on: bool = fmod(_flicker_left, 0.16) < 0.08
		_sign.call(&"set_letter_glow", FLICKER_LETTER, 1.0 if on or _flicker_left <= 0.0 else 0.15)
		return
	_flicker_at -= delta
	if _flicker_at <= 0.0:
		_flicker_left = 0.55
		_flicker_at = _rng.randf_range(3.5, 7.0)


## Metres across one design pixel at `depth` metres from the camera.
func _metres_per_px(depth: float) -> float:
	var view_h: float = maxf(get_viewport().get_visible_rect().size.y, 1.0)
	return 2.0 * depth * tan(deg_to_rad(_camera.fov * 0.5)) / view_h * _factor()


func _factor() -> float:
	var view: Vector2 = get_viewport().get_visible_rect().size
	return maxf(minf(view.x / 1280.0, view.y / 720.0), 0.01)


## World x at `depth` of a point `px` design pixels from the left (or, when negative, from the right) edge.
func _edge_x(px: float, depth: float) -> float:
	var view_w: float = get_viewport().get_visible_rect().size.x / _factor()
	var from_left: float = px if px >= 0.0 else view_w + px
	return (from_left - view_w * 0.5) * _metres_per_px(depth)


func _layout() -> void:
	if _camera == null or _sign == null:
		return
	var scale_to: float = SIGN_WIDTH_PX * _metres_per_px(SIGN_DEPTH) / _sign_width_raw()
	_sign.scale = Vector3.ONE * scale_to
	_sign.position = Vector3(_edge_x(SIGN_DESIGN_X, SIGN_DEPTH), 0.0, CAM_POS.z - SIGN_DEPTH)
	_sign_width = _sign_width_raw() * scale_to
	_sign_low = _raise_letters(scale_to)
	for i: int in _cast.size():
		var depth: float = CAST[i][2]
		_cast[i].position = Vector3(_edge_x(-float(CAST[i][1]), depth), 0.0, CAM_POS.z - depth)
	for i: int in _kites.size():
		var depth: float = KITES[i][2]
		var m: float = _metres_per_px(depth)
		var y: float = CAM_POS.y + (LOOK_Y - CAM_POS.y) * depth / SIGN_DEPTH + (360.0 - float(KITES[i][1])) * m
		_kites[i].position = Vector3(_edge_x(-float(KITES[i][0]), depth), y, CAM_POS.z - depth)
		_kites[i].set_meta(&"base_y", y)
	if _wreck != null:
		_wreck.position = Vector3(_edge_x(-250.0, 92.0), -0.6, CAM_POS.z - 92.0)


## Puts the letters' lower edge at `SIGN_LETTERS_DESIGN_Y` by lifting them and stretching the scaffold under
## them, so its feet stay on the ground. Returns that height in metres.
func _raise_letters(scale_to: float) -> float:
	var pitch: float = atan((LOOK_Y - CAM_POS.y) / SIGN_DEPTH)
	var above: float = atan((360.0 - SIGN_LETTERS_DESIGN_Y) / 360.0 * tan(deg_to_rad(_camera.fov * 0.5)))
	var want: float = CAM_POS.y + SIGN_DEPTH * tan(pitch + above)
	var low: float = float(_sign.get_meta(&"letters_low"))
	var lift: float = want / scale_to - low
	for i: int in 8:
		var letter := _sign.call(&"letter", i) as MeshInstance3D
		if not letter.has_meta(&"rest_y"):
			letter.set_meta(&"rest_y", letter.position.y)
		letter.position.y = float(letter.get_meta(&"rest_y")) + lift
	(_sign.get_node(^"Model/Scaffold") as Node3D).scale.y = (low + lift) / low
	return want


func _sign_width_raw() -> float:
	return float(_sign.get_meta(&"letters_width"))


func _build_world() -> void:
	var ground := MeshInstance3D.new()
	ground.name = "DesertFloor"
	var plane := PlaneMesh.new()
	# Out to just short of the camera's far plane and wider than any window sees there: a nearer edge leaves a
	# strip of the sky's ground colour under the horizon (#2191).
	plane.size = Vector2(12000.0, 3950.0)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.25, 0.13, 0.13)
	sand.roughness = 1.0
	sand.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	plane.material = sand
	ground.mesh = plane
	ground.position = Vector3(0.0, 0.0, -1925.0)
	_props_root.add_child(ground)

	_wreck = Node3D.new()
	_wreck.name = "ColossalWreck"
	_wreck.set_script(WRECK_SCRIPT)
	_wreck.set(&"scale_factor", 0.66)
	_wreck.set(&"view_distance_m", 92.0)
	_wreck.set(&"view_fov_deg", 68.0)
	var model: Node = WRECK_SCENE.instantiate()
	_wreck.add_child(model)
	_props_root.add_child(_wreck)
	_hide_cables(_wreck)
	_build_dune()

	_sign = SIGN_SCENE.instantiate() as Node3D
	_sign.name = "TitleSign"
	_sign.rotation.y = PI
	_props_root.add_child(_sign)
	_measure_sign()

	for spec: Array in CAST:
		var figure: Node3D = _model_of(spec[0])
		if figure != null:
			figure.rotation_degrees.y = spec[3]
			figure.scale = Vector3.ONE * float(spec[4])
			_cast.append(figure)
	for spec: Array in KITES:
		var kite: Node3D = _model_of(KITE_SCENE)
		if kite != null:
			kite.rotation_degrees.y = 200.0
			_kites.append(kite)


## The wreck's cables run towards a player; from the title's camera they are one black fan, so they are cut here.
func _hide_cables(node: Node) -> void:
	var mesh_node := node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		for i: int in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			var material := mesh_node.get_surface_override_material(i) as ShaderMaterial
			if source != null and source.resource_name == "wreck_cable" and material != null:
				material.set_shader_parameter(&"clip_front", -100000.0)
	for child: Node in node.get_children():
		_hide_cables(child)


## A low line of dunes between the cast and the wreck: the wreck's feet stand behind it.
func _build_dune() -> void:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in DUNE_POINTS + 1:
		var x: float = (float(i) / DUNE_POINTS - 0.5) * DUNE_WIDTH
		strip.add_vertex(Vector3(x, 4.0 + 1.1 * sin(x * 0.07) + 0.7 * sin(x * 0.19 + 1.3), 0.0))
		strip.add_vertex(Vector3(x, -1.0, 0.0))
	var rock := StandardMaterial3D.new()
	rock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rock.cull_mode = BaseMaterial3D.CULL_DISABLED
	rock.albedo_color = Color("3d181f")
	var dune := MeshInstance3D.new()
	dune.name = "Dune"
	dune.mesh = strip.commit()
	dune.material_override = rock
	dune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dune.position.z = CAM_POS.z - DUNE_DEPTH
	_props_root.add_child(dune)
	# The painted sky has a pale band just over the horizon that showed through the dune's dips (#2241): a low
	# level ridge right behind the dune closes them.
	var fill := QuadMesh.new()
	fill.size = Vector2(DUNE_WIDTH, DUNE_FILL_TOP + 1.0)
	var back := MeshInstance3D.new()
	back.name = "DuneFill"
	back.mesh = fill
	back.material_override = rock
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back.position = Vector3(0.0, (DUNE_FILL_TOP - 1.0) * 0.5, dune.position.z - 0.5)
	_props_root.add_child(back)


## The width of the eight letters and the height of their lower edge, in the sign's own space.
func _measure_sign() -> void:
	var box := AABB()
	for i: int in 8:
		var letter := _sign.call(&"letter", i) as MeshInstance3D
		var bounds: AABB = (_sign.global_transform.affine_inverse() * letter.global_transform) * letter.get_aabb()
		box = bounds if i == 0 else box.merge(bounds)
	_sign.set_meta(&"letters_width", box.size.x)
	_sign.set_meta(&"letters_low", box.position.y)


## Only the visual node of an enemy scene: no AI, no groups, no damage (as the Codex shows them).
func _model_of(path: String) -> Node3D:
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var root: Node3D = packed.instantiate() as Node3D
	var visual: Node3D = root.get_node_or_null(^"VisualRoot") as Node3D
	if visual == null:
		_props_root.add_child(root)
		root.process_mode = Node.PROCESS_MODE_DISABLED
		return root
	visual.owner = null
	root.remove_child(visual)
	root.free()
	# The model builds its own hitboxes; give them a health pool to point at, or each one warns.
	visual.add_child(DamageableScript.new())
	_props_root.add_child(visual)
	if visual.has_method(&"update_pose"):
		visual.call(&"update_pose", 0.0, 0.0)
	return visual
