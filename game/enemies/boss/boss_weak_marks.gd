extends Node3D
## Shows where to shoot the Heart (#2296): an amber ring round every live weak point, and an amber
## chevron over the nearest one, drawn through geometry. Nothing when nothing is live. Child of the
## `BossController`, named `WeakMarks`.

const AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f, weakpoint only
const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
const RING_PX := 128
const CHEVRON_PX := 64
## Ring radius in metres round each kind of weak point.
const RADIUS_M := {&"arm": 2.3, &"valve": 1.15, &"anchor": 1.25, &"iris": 1.5}
## Screen-constant size of the chevron (Sprite3D `fixed_size`).
const CHEVRON_PIXEL_SIZE := 0.001
const BOB_M := 0.25

static var _ring_tex: ImageTexture
static var _chevron_tex: ImageTexture

var _boss: BossController
var _rings: Dictionary = {} # id -> Sprite3D
var _positions: Dictionary = {} # id -> Vector3
var _chevron: Sprite3D
var _nearest: StringName = &""
var _time: float = 0.0


func _ready() -> void:
	_boss = get_parent() as BossController
	top_level = true


func _process(delta: float) -> void:
	_time += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	var player: Node3D = _boss.target_player()
	var from: Vector3 = global_position
	if camera != null:
		from = camera.global_position
	elif player != null:
		from = player.global_position
	refresh(from)


## Rebuilds the marks for what is live now; the chevron goes on the live one nearest `from`.
func refresh(from: Vector3) -> void:
	_positions = _live_targets()
	for id: StringName in _rings.keys():
		if not _positions.has(id):
			(_rings[id] as Node).free()
			_rings.erase(id)
	var best: float = INF
	_nearest = &""
	for id: StringName in _positions:
		var at: Vector3 = _positions[id]
		if not _rings.has(id):
			_rings[id] = _make_ring(float(RADIUS_M[StringName(String(id).get_slice("_", 0))]))
		(_rings[id] as Sprite3D).global_position = at
		var d: float = from.distance_squared_to(at)
		if d < best:
			best = d
			_nearest = id
	_place_chevron()


func marked_ids() -> Array:
	return _positions.keys()


func nearest_id() -> StringName:
	return _nearest


func position_of(id: StringName) -> Vector3:
	return _positions[id]


func _live_targets() -> Dictionary:
	var out: Dictionary = {}
	if _boss == null or _boss.current_phase() < 1 or _boss.current_phase() > 3:
		return out
	for arm: BossArm in _boss.arms:
		if not arm.is_destroyed() and arm.joint_hurtbox.collision_layer != 0:
			out[arm.part_id] = arm.joint_hurtbox.global_position
	for i: int in BossCore.VALVE_COUNT:
		var box: Node3D = _boss.core.get_valve_hitbox(i)
		if _boss.core.is_valve_lit(i) and int(box.get(&"collision_layer")) != 0:
			# the ring goes round the middle of the drawn valve, below the funnel the box node sits on
			out[StringName("valve_%d" % i)] = box.global_position + Vector3.DOWN * BossCore.VALVE_HITBOX_DROP_M
	for cable: BossCable in _boss.cables:
		if cable.is_weakpoint_lit() and cable.anchor.collision_layer != 0:
			out[cable.part_id] = cable.anchor.global_position
	if _boss.core.is_iris_open():
		out[&"iris"] = _boss.core.get_iris_hitbox().global_position
	return out


func _place_chevron() -> void:
	if _nearest == &"":
		if _chevron != null:
			_chevron.free()
			_chevron = null
		return
	if _chevron == null:
		_chevron = Sprite3D.new()
		_chevron.name = "Chevron"
		_chevron.texture = _chevron_texture()
		_chevron.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_chevron.shaded = false
		_chevron.no_depth_test = true
		_chevron.fixed_size = true
		_chevron.pixel_size = CHEVRON_PIXEL_SIZE
		_chevron.render_priority = 2
		add_child(_chevron)
	var radius: float = float(RADIUS_M[StringName(String(_nearest).get_slice("_", 0))])
	_chevron.global_position = (_positions[_nearest] as Vector3) \
			+ Vector3.UP * (radius + 0.6 + BOB_M * sin(_time * 5.0))


func _make_ring(radius: float) -> Sprite3D:
	var ring := Sprite3D.new()
	ring.texture = _ring_texture()
	ring.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ring.shaded = false
	ring.pixel_size = radius * 2.0 / float(RING_PX)
	add_child(ring)
	return ring


## A ring with four gaps (a target), amber with an ink edge.
static func _ring_texture() -> ImageTexture:
	if _ring_tex != null:
		return _ring_tex
	var image := Image.create(RING_PX, RING_PX, false, Image.FORMAT_RGBA8)
	var mid := Vector2(RING_PX, RING_PX) * 0.5
	for y: int in RING_PX:
		for x: int in RING_PX:
			var v := Vector2(x + 0.5, y + 0.5) - mid
			var r: float = v.length() / mid.x
			var gap: bool = minf(absf(v.x), absf(v.y)) < float(RING_PX) * 0.05
			if gap or r > 1.0 or r < 0.78:
				continue
			image.set_pixel(x, y, INK if r > 0.95 or r < 0.83 else AMBER)
	_ring_tex = ImageTexture.create_from_image(image)
	return _ring_tex


## A downward chevron, amber with an ink edge.
static func _chevron_texture() -> ImageTexture:
	if _chevron_tex != null:
		return _chevron_tex
	var image := Image.create(CHEVRON_PX, CHEVRON_PX, false, Image.FORMAT_RGBA8)
	var half: float = float(CHEVRON_PX) * 0.5
	var outline := PackedVector2Array([Vector2(2, 8), Vector2(half, 30), Vector2(CHEVRON_PX - 2, 8),
			Vector2(half, CHEVRON_PX - 2)])
	var inner: Array[PackedVector2Array] = Geometry2D.offset_polygon(outline, -4.0)
	for y: int in CHEVRON_PX:
		for x: int in CHEVRON_PX:
			var p := Vector2(x + 0.5, y + 0.5)
			if not Geometry2D.is_point_in_polygon(p, outline):
				continue
			var amber: bool = not inner.is_empty() and Geometry2D.is_point_in_polygon(p, inner[0])
			image.set_pixel(x, y, AMBER if amber else INK)
	_chevron_tex = ImageTexture.create_from_image(image)
	return _chevron_tex
