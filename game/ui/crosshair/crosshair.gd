class_name Crosshair
extends CanvasLayer
## Comic-ink reticle and hit-marker overlay (`res://ui/crosshair/crosshair.tscn`).
## Listens only to the `Events` bus (contract `event-bus`, #5):
## `weapon_mode_changed`, `weapon_fired`, `hit_landed`, and `enemy_killed`.
## All timings and sizes live in `Tune.data` (contract `tuning`, #5).

enum HitMarkerKind {
	NONE,
	BODY,
	WEAKPOINT,
	RAGE,
	KILL,
}

## Design resolution for 1:1 scaling; matched to `hud.gd` (`_fit_to_viewport`).
const DESIGN_SIZE := Vector2(1280.0, 720.0)
## Art-bible colours (`kb/art-bible.md`).
const COLOR_INK := Color("141012")
const COLOR_RETICLE := Color("f4ecdf")
const COLOR_BODY_HIT := Color("f4ecdf")
const COLOR_WEAKPOINT_HIT := Color("ffb21f")
## Red is reserved for Rage-shot hits; normal kills are bone-white (weakpoint kills add an amber core).
const COLOR_RAGE_KILL_HIT := Color("ff2d3a")
const COLOR_KILL_HIT := Color("f4ecdf")

const MODE_PISTOL := &"pistol"
const MODE_RIFLE := &"rifle"
const MODE_VOLLEY := &"volley"
const VALID_MODES: Array[StringName] = [MODE_PISTOL, MODE_RIFLE, MODE_VOLLEY]

const CARDINAL_DIRS: Array[Vector2] = [
	Vector2.UP,
	Vector2.DOWN,
	Vector2.LEFT,
	Vector2.RIGHT,
]
const DIAGONAL_DIRS: Array[Vector2] = [
	Vector2(1.0, -1.0),
	Vector2(1.0, 1.0),
	Vector2(-1.0, 1.0),
	Vector2(-1.0, -1.0),
]

## Current active weapon mode silhouette (`&"pistol"`, `&"rifle"`, or `&"volley"`).
var current_mode: StringName = MODE_PISTOL
## Current fire-bloom offset in 720p design pixels.
var bloom_px: float = 0.0
## Active hit-marker tier (`HitMarkerKind.NONE` when hidden).
var hit_marker_kind: HitMarkerKind = HitMarkerKind.NONE
## Seconds remaining on the active hit-marker flash.
var hit_marker_remaining_s: float = 0.0
## Total duration of the active hit-marker flash.
var hit_marker_duration_s: float = 0.0
## True when the current kill marker came from a weakpoint kill.
var hit_marker_by_weakpoint: bool = false
## Count of accepted hit/kill marker triggers (ignores zero-damage wall hits).
var hit_marker_count: int = 0

## Grapple-target brackets (#725): ink corners that snap in around the dot while a hook is held.
const BRACKET_HALF_PX := 14.0
const BRACKET_START_PX := 22.0
const BRACKET_ARM_PX := 6.0
const BRACKET_IN_S := 0.06
const BRACKET_OUT_S := 0.1

var _has_target: bool = false
var _bracket_alpha: float = 0.0
var _bracket_half: float = BRACKET_START_PX
var _mode_pop_remaining_s: float = 0.0
var _last_marker_frame: int = -1

@onready var _root: Control = %Root
@onready var _reticle: Control = %Reticle


func _ready() -> void:
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.hit_landed.connect(_on_hit_landed)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.grapple_target_changed.connect(set_grapple_target)
	_reticle.draw.connect(_on_reticle_draw)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	set_process(false)
	_reticle.queue_redraw()


func _exit_tree() -> void:
	if Events.grapple_target_changed.is_connected(set_grapple_target):
		Events.grapple_target_changed.disconnect(set_grapple_target)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)


func _process(delta: float) -> void:
	var dirty: bool = advance_brackets(delta)

	if bloom_px > 0.0:
		var decay_s: float = maxf(Tune.data.crosshair_bloom_decay_s, 0.001)
		bloom_px *= exp(-delta * 5.0 / decay_s)
		if bloom_px < 0.05:
			bloom_px = 0.0
		dirty = true

	if _mode_pop_remaining_s > 0.0:
		_mode_pop_remaining_s = maxf(0.0, _mode_pop_remaining_s - delta)
		dirty = true

	if hit_marker_remaining_s > 0.0:
		hit_marker_remaining_s = maxf(0.0, hit_marker_remaining_s - delta)
		if hit_marker_remaining_s <= 0.0:
			hit_marker_kind = HitMarkerKind.NONE
			hit_marker_duration_s = 0.0
			hit_marker_by_weakpoint = false
		dirty = true

	var brackets_busy: bool = _has_target or _bracket_alpha > 0.0
	if dirty:
		_reticle.queue_redraw()
	elif not brackets_busy:
		set_process(false)


func set_grapple_target(point: Node3D) -> void:
	_has_target = point != null
	set_process(true)


func bracket_alpha() -> float:
	return _bracket_alpha


func bracket_half_px() -> float:
	return _bracket_half


## Moves the brackets `delta` s toward shown (snapping inward) or hidden (fading).
## Returns true when they changed and the reticle needs a redraw.
func advance_brackets(delta: float) -> bool:
	var alpha: float = move_toward(_bracket_alpha, 1.0 if _has_target else 0.0,
			delta / (BRACKET_IN_S if _has_target else BRACKET_OUT_S))
	var half: float = _bracket_half
	if _has_target:
		half = move_toward(half, BRACKET_HALF_PX,
				(BRACKET_START_PX - BRACKET_HALF_PX) * delta / BRACKET_IN_S)
	elif is_zero_approx(alpha):
		half = BRACKET_START_PX
	var changed: bool = alpha != _bracket_alpha or half != _bracket_half
	_bracket_alpha = alpha
	_bracket_half = half
	return changed


func _draw_grapple_brackets() -> void:
	if _bracket_alpha <= 0.0:
		return
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at: Vector2 = corner * _bracket_half
		var arms := PackedVector2Array([
			at - Vector2(corner.x * BRACKET_ARM_PX, 0.0),
			at,
			at - Vector2(0.0, corner.y * BRACKET_ARM_PX),
		])
		# thin chalk rim so the ink still reads on dark walls; no reserved colours
		_reticle.draw_polyline(arms, Color(COLOR_RETICLE, _bracket_alpha), 4.5, true)
		_reticle.draw_polyline(arms, Color(COLOR_INK, _bracket_alpha), 2.5, true)


## Returns true while a hit or kill marker is visibly active.
func is_hit_marker_active() -> bool:
	return hit_marker_kind != HitMarkerKind.NONE and hit_marker_remaining_s > 0.0


## Returns the flat fill colour for the current hit-marker tier.
func get_hit_marker_color() -> Color:
	match hit_marker_kind:
		HitMarkerKind.BODY:
			return COLOR_BODY_HIT
		HitMarkerKind.WEAKPOINT:
			return COLOR_WEAKPOINT_HIT
		HitMarkerKind.RAGE:
			return COLOR_RAGE_KILL_HIT
		HitMarkerKind.KILL:
			return COLOR_KILL_HIT
		_:
			return Color.TRANSPARENT


## Returns the resting inner gap (design px) for the active weapon mode.
func get_resting_gap_px() -> float:
	match current_mode:
		MODE_RIFLE:
			return Tune.data.crosshair_rifle_gap_px
		MODE_VOLLEY:
			return Tune.data.crosshair_volley_gap_px
		_:
			return Tune.data.crosshair_pistol_gap_px


## Returns the live inner gap including current weapon-fire bloom.
func get_effective_gap_px() -> float:
	return get_resting_gap_px() + bloom_px


## Returns the active hit-marker scale multiplier including its frame-0 punch.
func get_hit_marker_scale() -> float:
	if not is_hit_marker_active():
		return 0.0
	var base_scale: float = 1.0
	var punch: float = Tune.data.crosshair_hit_punch_scale
	match hit_marker_kind:
		HitMarkerKind.WEAKPOINT:
			base_scale = Tune.data.crosshair_weakpoint_scale
		HitMarkerKind.RAGE, HitMarkerKind.KILL:
			base_scale = Tune.data.crosshair_kill_scale
			punch = Tune.data.crosshair_kill_punch_scale
	var progress: float = _hit_progress()
	# Fast ease-out punch during the first 40% of the marker's life.
	var punch_t: float = clampf(progress / 0.4, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - punch_t, 3.0)
	return base_scale * lerpf(punch, 1.0, ease_out)


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
	_reticle.queue_redraw()


func _mode_pop_factor() -> float:
	if _mode_pop_remaining_s <= 0.0:
		return 1.0
	var total: float = maxf(Tune.data.crosshair_mode_pop_s, 0.001)
	var t: float = clampf(_mode_pop_remaining_s / total, 0.0, 1.0)
	return lerpf(1.0, Tune.data.crosshair_mode_pop_scale, t * t)


func _hit_progress() -> float:
	if hit_marker_duration_s <= 0.0:
		return 1.0
	return clampf(1.0 - (hit_marker_remaining_s / hit_marker_duration_s), 0.0, 1.0)


func _hit_alpha() -> float:
	var progress: float = _hit_progress()
	# Stay flat 100% opaque for the first 55% so the comic ink flash reads crisply.
	if progress <= 0.55:
		return 1.0
	return clampf(1.0 - ((progress - 0.55) / 0.45), 0.0, 1.0)


func _bloom_kick_for_mode(mode: StringName) -> float:
	match mode:
		MODE_RIFLE:
			return Tune.data.crosshair_rifle_bloom_kick_px
		MODE_VOLLEY:
			return Tune.data.crosshair_volley_bloom_kick_px
		_:
			return Tune.data.crosshair_pistol_bloom_kick_px


func _duration_for_marker(kind: HitMarkerKind) -> float:
	match kind:
		HitMarkerKind.WEAKPOINT:
			return Tune.data.crosshair_weakpoint_duration_s
		HitMarkerKind.RAGE, HitMarkerKind.KILL:
			return Tune.data.crosshair_kill_duration_s
		_:
			return Tune.data.crosshair_hit_duration_s


func _trigger_hit_marker(kind: HitMarkerKind, by_weakpoint: bool = false) -> void:
	var frame: int = Engine.get_process_frames()
	# Within the same frame (multi-pellet volley shots, or hit_landed followed immediately
	# by enemy_killed), never let a lower-priority hit downgrade a higher-priority flash.
	if frame == _last_marker_frame and int(kind) < int(hit_marker_kind):
		return
	hit_marker_kind = kind
	hit_marker_duration_s = _duration_for_marker(kind)
	hit_marker_remaining_s = hit_marker_duration_s
	hit_marker_by_weakpoint = by_weakpoint
	hit_marker_count += 1
	_last_marker_frame = frame
	set_process(true)
	_reticle.queue_redraw()


func _draw_pistol(ink: float, pop: float) -> void:
	var dot_r: float = Tune.data.crosshair_pistol_dot_radius_px * pop
	var gap: float = (Tune.data.crosshair_pistol_gap_px + bloom_px) * pop
	var tick_len: float = Tune.data.crosshair_pistol_tick_length_px * pop
	var tick_t: float = Tune.data.crosshair_pistol_tick_thickness_px * pop

	# Ink outline pass first so all strokes fuse cleanly without overlapping fills.
	_reticle.draw_circle(Vector2.ZERO, dot_r + ink, COLOR_INK, true, -1.0, true)
	for dir: Vector2 in CARDINAL_DIRS:
		_draw_tapered_bar(
			dir,
			gap - ink,
			gap + tick_len + ink,
			(tick_t * 0.5) + ink,
			(tick_t * 0.55) + ink,
			COLOR_INK,
		)

	# Flat high-contrast fill pass.
	_reticle.draw_circle(Vector2.ZERO, dot_r, COLOR_RETICLE, true, -1.0, true)
	for dir: Vector2 in CARDINAL_DIRS:
		_draw_tapered_bar(
			dir,
			gap,
			gap + tick_len,
			tick_t * 0.5,
			tick_t * 0.55,
			COLOR_RETICLE,
		)


func _draw_rifle(ink: float, pop: float) -> void:
	var gap: float = (Tune.data.crosshair_rifle_gap_px + bloom_px) * pop
	var tick_len: float = Tune.data.crosshair_rifle_tick_length_px * pop
	var tick_t: float = Tune.data.crosshair_rifle_tick_thickness_px * pop
	var half_in: float = tick_t * 0.42
	var half_out: float = tick_t * 0.58

	for dir: Vector2 in CARDINAL_DIRS:
		_draw_tapered_bar(
			dir,
			gap - ink,
			gap + tick_len + ink,
			half_in + ink,
			half_out + ink,
			COLOR_INK,
		)
	for dir: Vector2 in CARDINAL_DIRS:
		_draw_tapered_bar(
			dir,
			gap,
			gap + tick_len,
			half_in,
			half_out,
			COLOR_RETICLE,
		)


func _draw_volley(ink: float, pop: float) -> void:
	var dot_r: float = Tune.data.crosshair_volley_dot_radius_px * pop
	var gap: float = (Tune.data.crosshair_volley_gap_px + bloom_px) * pop
	var half_h: float = Tune.data.crosshair_volley_bracket_height_px * 0.5 * pop
	var hook: float = Tune.data.crosshair_volley_bracket_hook_px * pop
	var thickness: float = Tune.data.crosshair_volley_bracket_thickness_px * pop

	# Ink outline pass: center dot + left/right chamfered spread brackets.
	_reticle.draw_circle(Vector2.ZERO, dot_r + ink, COLOR_INK, true, -1.0, true)
	_draw_bracket(-1.0, gap, half_h, hook, thickness, ink, COLOR_INK, true)
	_draw_bracket(1.0, gap, half_h, hook, thickness, ink, COLOR_INK, true)

	# Flat high-contrast fill pass.
	_reticle.draw_circle(Vector2.ZERO, dot_r, COLOR_RETICLE, true, -1.0, true)
	_draw_bracket(-1.0, gap, half_h, hook, thickness, 0.0, COLOR_RETICLE, false)
	_draw_bracket(1.0, gap, half_h, hook, thickness, 0.0, COLOR_RETICLE, false)


func _draw_bracket(
	side: float,
	gap: float,
	half_h: float,
	hook: float,
	thickness: float,
	ink: float,
	color: Color,
	is_ink_pass: bool,
) -> void:
	var pad: float = ink if is_ink_pass else 0.0
	var half_t: float = thickness * 0.5
	var x_out: float = gap + half_t + pad
	var x_in: float = gap - half_t - pad
	var y_out: float = half_h + pad
	var y_in: float = maxf(half_h - thickness - pad, 1.0)
	var x_tip: float = gap - hook - pad
	var chamfer: float = (thickness * 1.45) + (pad * 0.586)

	# Three strictly convex pieces: top hook, outer spine, bottom hook.
	var top_arm := PackedVector2Array([
		Vector2(side * x_tip, -y_out),
		Vector2(side * (x_out - chamfer), -y_out),
		Vector2(side * x_out, -y_out + chamfer),
		Vector2(side * x_in, -y_in),
		Vector2(side * x_tip, -y_in),
	])
	var spine := PackedVector2Array([
		Vector2(side * x_in, -y_in),
		Vector2(side * x_out, -y_out + chamfer),
		Vector2(side * x_out, y_out - chamfer),
		Vector2(side * x_in, y_in),
	])
	var bot_arm := PackedVector2Array([
		Vector2(side * x_tip, y_in),
		Vector2(side * x_in, y_in),
		Vector2(side * x_out, y_out - chamfer),
		Vector2(side * (x_out - chamfer), y_out),
		Vector2(side * x_tip, y_out),
	])

	if side < 0.0:
		top_arm.reverse()
		spine.reverse()
		bot_arm.reverse()

	_reticle.draw_colored_polygon(top_arm, color)
	_reticle.draw_colored_polygon(spine, color)
	_reticle.draw_colored_polygon(bot_arm, color)


func _draw_hit_marker(ink: float) -> void:
	if not is_hit_marker_active():
		return

	var scale_factor: float = get_hit_marker_scale()
	var alpha: float = _hit_alpha()
	var fill_color: Color = get_hit_marker_color()
	fill_color.a *= alpha
	var ink_color: Color = COLOR_INK
	ink_color.a *= alpha

	var r_in: float = Tune.data.crosshair_hit_gap_px * lerpf(1.0, scale_factor, 0.35)
	var arm_len: float = Tune.data.crosshair_hit_length_px * scale_factor
	var r_out: float = r_in + arm_len
	var thick_scale: float = lerpf(1.0, scale_factor, 0.45)
	var w_in: float = Tune.data.crosshair_hit_thickness_px * 0.38 * thick_scale
	var w_out: float = Tune.data.crosshair_hit_thickness_px * 0.72 * thick_scale

	var draw_spark: bool = hit_marker_kind == HitMarkerKind.WEAKPOINT
	var draw_kill_accent: bool = (
		hit_marker_kind == HitMarkerKind.RAGE or hit_marker_kind == HitMarkerKind.KILL
	)
	var spark_r: float = Tune.data.crosshair_hit_thickness_px * 1.15
	var spark_dist: float = r_out + (ink * 2.0) + spark_r

	# Pass 1: comic ink outline behind all 4 diagonal wedges and tier accents.
	for raw_dir: Vector2 in DIAGONAL_DIRS:
		var dir: Vector2 = raw_dir.normalized()
		_draw_tapered_bar(dir, r_in - ink, r_out + ink, w_in + ink, w_out + ink, ink_color)
		if draw_spark:
			_draw_diamond(dir * spark_dist, spark_r + ink, ink_color)
		elif draw_kill_accent:
			_draw_kill_barb(dir, r_out, w_out, ink, ink_color, true)

	# Pass 2: high-contrast flat fills.
	for raw_dir: Vector2 in DIAGONAL_DIRS:
		var dir: Vector2 = raw_dir.normalized()
		_draw_tapered_bar(dir, r_in, r_out, w_in, w_out, fill_color)
		if draw_spark:
			_draw_diamond(dir * spark_dist, spark_r, fill_color)
		elif draw_kill_accent:
			_draw_kill_barb(dir, r_out, w_out, 0.0, fill_color, false)
			# Weakpoint kills get a crisp inner hot-amber core inside the bone-white arms.
			if hit_marker_kind == HitMarkerKind.KILL and hit_marker_by_weakpoint:
				var core_color: Color = COLOR_WEAKPOINT_HIT
				core_color.a *= alpha
				_draw_tapered_bar(
					dir,
					r_in + (arm_len * 0.16),
					r_out - (arm_len * 0.24),
					w_in * 0.5,
					w_out * 0.45,
					core_color,
				)


func _draw_tapered_bar(
	dir: Vector2,
	r_in: float,
	r_out: float,
	half_w_in: float,
	half_w_out: float,
	color: Color,
) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var p0: Vector2 = (dir * r_in) + (perp * half_w_in)
	var p1: Vector2 = (dir * r_out) + (perp * half_w_out)
	var p2: Vector2 = (dir * r_out) - (perp * half_w_out)
	var p3: Vector2 = (dir * r_in) - (perp * half_w_in)
	_reticle.draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), color)


func _draw_diamond(center: Vector2, radius: float, color: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	_reticle.draw_colored_polygon(pts, color)


func _draw_kill_barb(
	dir: Vector2,
	r_out: float,
	w_out: float,
	ink: float,
	color: Color,
	is_ink_pass: bool,
) -> void:
	var pad: float = ink if is_ink_pass else 0.0
	var perp := Vector2(-dir.y, dir.x)
	var tip_dist: float = r_out + (w_out * 1.9) + pad
	var base_dist: float = r_out - (w_out * 0.2) - pad
	var back_dist: float = base_dist - (w_out * 0.6)
	var spread: float = (w_out * 1.65) + pad
	var barb := PackedVector2Array([
		dir * tip_dist,
		(dir * base_dist) + (perp * spread),
		(dir * back_dist) + (perp * (w_out * 0.35)),
		(dir * back_dist) - (perp * (w_out * 0.35)),
		(dir * base_dist) - (perp * spread),
	])
	_reticle.draw_colored_polygon(barb, color)


func _on_reticle_draw() -> void:
	var ink: float = Tune.data.crosshair_ink_width_px
	var pop: float = _mode_pop_factor()
	match current_mode:
		MODE_RIFLE:
			_draw_rifle(ink, pop)
		MODE_VOLLEY:
			_draw_volley(ink, pop)
		_:
			_draw_pistol(ink, pop)
	_draw_hit_marker(ink)
	_draw_grapple_brackets()


func _on_weapon_mode_changed(mode: StringName) -> void:
	if not VALID_MODES.has(mode):
		return
	var changed: bool = mode != current_mode
	current_mode = mode
	if changed:
		bloom_px = 0.0
		_mode_pop_remaining_s = Tune.data.crosshair_mode_pop_s
		set_process(true)
	_reticle.queue_redraw()


func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	var kick_mode: StringName = mode if VALID_MODES.has(mode) else current_mode
	var kick: float = _bloom_kick_for_mode(kick_mode)
	bloom_px = minf(bloom_px + kick, Tune.data.crosshair_bloom_max_px)
	set_process(true)
	_reticle.queue_redraw()


func _on_hit_landed(
	_target: Node,
	_point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	# Wall and floor hits emit damage == 0.0 and never flash a hit marker.
	if damage <= 0.0:
		return
	if is_rage_shot:
		_trigger_hit_marker(HitMarkerKind.RAGE, is_weakpoint)
	elif is_weakpoint:
		_trigger_hit_marker(HitMarkerKind.WEAKPOINT, true)
	else:
		_trigger_hit_marker(HitMarkerKind.BODY, false)


func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	_trigger_hit_marker(HitMarkerKind.KILL, by_weakpoint)
