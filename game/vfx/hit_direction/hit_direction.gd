class_name HitDirection
extends Control
## Comic hit-direction indicator: a slanted ink-and-cream wedge on the screen edge pointing at
## whoever hurt the player (#722). Listens only to `Events.player_damaged`.
## Bearing is relative to the active camera yaw: 0 = ahead (top), 90 = right, 180 = behind (bottom).
## Wedges live in the outer 12 percent of the screen so the center third and crosshair stay clear.

const INK := Color("141012")
## Cream fill with an ink outline: the Rage border is signal red, so the wedge must not be.
const CREAM := Color("f4ecd8")
const LIFETIME_S := 0.6
const MAX_WEDGES := 3
const EDGE_INSET := 0.02  ## fraction of the screen side between the wedge base and the border
const WEDGE_DEPTH := 0.09  ## fraction of the screen side the wedge reaches inward (inset + depth < 12 %)
const WEDGE_HALF_WIDTH := 0.045  ## fraction of the shorter screen side
const WEDGE_SKEW := 0.35  ## tip slant along the border, in wedge-depths
const INK_GROW_PX := 5.0
const REDUCED_ALPHA := 0.4
const MIN_DAMAGE_STRENGTH := 0.45  ## a tiny hit stays readable
const FULL_DAMAGE := 30.0  ## damage at which the wedge is at full strength

var _bearings: Array[float] = []
var _lives: Array[float] = []
var _powers: Array[float] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	Events.player_damaged.connect(_on_player_damaged)


func _process(delta: float) -> void:
	var i: int = _lives.size() - 1
	while i >= 0:
		_lives[i] -= delta
		if _lives[i] <= 0.0:
			_lives.remove_at(i)
			_bearings.remove_at(i)
			_powers.remove_at(i)
		i -= 1
	queue_redraw()
	if _lives.is_empty():
		set_process(false)


## Bearing in degrees [0, 360) of `target_pos` seen from `cam_xform`, flattened to the ground plane.
## NAN when the target is straight above or below the camera.
static func bearing_deg(cam_xform: Transform3D, target_pos: Vector3) -> float:
	var fwd := Vector3(-cam_xform.basis.z.x, 0.0, -cam_xform.basis.z.z)
	if fwd.length_squared() < 0.0001:  # looking straight up or down: use the camera up axis
		fwd = Vector3(cam_xform.basis.y.x, 0.0, cam_xform.basis.y.z)
	if fwd.length_squared() < 0.0001:
		return NAN
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var to_target: Vector3 = target_pos - cam_xform.origin
	to_target.y = 0.0
	if to_target.length_squared() < 0.0001:
		return NAN
	return fposmod(rad_to_deg(atan2(to_target.dot(right), to_target.dot(fwd))), 360.0)


func wedge_count() -> int:
	return _lives.size()


func wedge_bearing(index: int) -> float:
	return _bearings[index]


## Opacity multiplier: dimmed to 40 percent when the impact-feel accessibility scale is 0.
func strength() -> float:
	return REDUCED_ALPHA if Tune.data.impact_feel_intensity <= 0.0 else 1.0


## Opacity multiplier for a hit of `amount` damage: small hit faint, big hit strong, never invisible.
static func damage_strength(amount: float) -> float:
	return lerpf(MIN_DAMAGE_STRENGTH, 1.0, clampf(amount / FULL_DAMAGE, 0.0, 1.0))


func wedge_power(index: int) -> float:
	return _powers[index]


func _on_player_damaged(amount: float, _health_left: float, source: Node) -> void:
	show_hit_from(source, amount)


func show_hit_from(source: Node, amount: float = FULL_DAMAGE) -> void:
	if source == null or not is_instance_valid(source) or not (source is Node3D):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or source.is_in_group(&"player") or source.is_ancestor_of(cam):
		return
	var bearing: float = bearing_deg(cam.global_transform, (source as Node3D).global_position)
	if is_nan(bearing):
		return
	add_wedge(bearing, amount)


func add_wedge(bearing: float, amount: float = FULL_DAMAGE) -> void:
	_bearings.append(bearing)
	_lives.append(LIFETIME_S)
	_powers.append(damage_strength(amount))
	while _lives.size() > MAX_WEDGES:
		_bearings.remove_at(0)
		_lives.remove_at(0)
		_powers.remove_at(0)
	set_process(true)
	queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	for i in _lives.size():
		var fade: float = clampf(_lives[i] / LIFETIME_S, 0.0, 1.0)
		_draw_wedge(_bearings[i], fade * strength() * _powers[i])


## Triangle for `bearing`: base near the screen border, tip slanted inward.
func wedge_points(bearing: float) -> PackedVector2Array:
	var w: float = size.x
	var h: float = size.y
	var dir := Vector2(sin(deg_to_rad(bearing)), -cos(deg_to_rad(bearing)))
	var half_w: float = WEDGE_HALF_WIDTH * minf(w, h)
	var scale_x: float = INF if absf(dir.x) < 0.0001 else (w * 0.5) / absf(dir.x)
	var scale_y: float = INF if absf(dir.y) < 0.0001 else (h * 0.5) / absf(dir.y)
	var hits_side: bool = scale_x < scale_y
	var edge: Vector2 = size * 0.5 + dir * minf(scale_x, scale_y)
	var normal: Vector2
	var tangent: Vector2
	var depth: float
	var inset: float
	var span: float
	if hits_side:
		normal = Vector2(-signf(dir.x), 0.0)
		tangent = Vector2(0.0, 1.0)
		depth = WEDGE_DEPTH * w
		inset = EDGE_INSET * w
		span = h
	else:
		normal = Vector2(0.0, -signf(dir.y))
		tangent = Vector2(1.0, 0.0)
		depth = WEDGE_DEPTH * h
		inset = EDGE_INSET * h
		span = w
	var base: Vector2 = edge + normal * inset
	var slant: float = depth * WEDGE_SKEW * (1.0 if dir.dot(tangent) >= 0.0 else -1.0)
	var lo: float = half_w + maxf(0.0, -slant)
	var hi: float = span - half_w - maxf(0.0, slant)
	var along: float = base.dot(tangent)
	base += tangent * (clampf(along, lo, hi) - along)
	var tip: Vector2 = base + normal * depth + tangent * slant
	return PackedVector2Array([base - tangent * half_w, tip, base + tangent * half_w])


func _draw_wedge(bearing: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var pts: PackedVector2Array = wedge_points(bearing)
	var center: Vector2 = (pts[0] + pts[1] + pts[2]) / 3.0
	var grown := PackedVector2Array()
	for p: Vector2 in pts:
		grown.append(p + (p - center).normalized() * INK_GROW_PX)
	draw_colored_polygon(grown, Color(INK.r, INK.g, INK.b, 0.95 * alpha))
	draw_colored_polygon(pts, Color(CREAM.r, CREAM.g, CREAM.b, 0.95 * alpha))
