class_name DamageNumber
extends Control
## Single floating comic-style damage number popup.
## Managed and pooled by `DamageNumbers` (`res://ui/damage_numbers/damage_numbers.gd`).

enum HitStyle {
	NORMAL,
	WEAKPOINT,
	RAGE,
	RESISTED,
}

## Art-bible colours (`kb/art-bible.md`): ink outline, off-white body, hot amber weakpoint, Rage red edge.
const COLOR_INK := Color("141012")
const COLOR_BODY := Color("f4ecdf")
const COLOR_WEAKPOINT := Color("ffb21f")
const COLOR_RAGE_CORE := Color("fff4d6")
const COLOR_RAGE_EDGE := Color("ff2d3a")
## Resisted body hit on a cabled enemy: desaturated neutral grey (art-bible neutrals).
const COLOR_RESISTED := Color("8c8c8c")
const RESISTED_SIZE_FACTOR := 0.7
const RESISTED_TAG := "RESISTED"
const OVERKILL_TAG := "OVERKILL"
## Raw damage at least this many times the health left reads OVERKILL.
const OVERKILL_RATIO := 2.0

## Base typography authored for 1280x720 (`kb/references/damage-numbers.md`).
const BODY_FONT_SIZE := 38
const WEAKPOINT_FONT_SIZE := 52
const RAGE_FONT_SIZE := 72

const BODY_OUTLINE_SIZE := 13
const WEAKPOINT_OUTLINE_SIZE := 16
const RAGE_OUTLINE_SIZE := 20

## Timing in seconds (~42 frames @ 60 fps total).
const LIFETIME_S := 0.70
const POP_PEAK_S := 0.065
const POP_SETTLE_S := 0.165
const FADE_START_S := 0.48

## Motion authored in 720p pixels (scaled by viewport factor at runtime).
const BODY_RISE_PX := 58.0
const WEAKPOINT_RISE_PX := 68.0
const RAGE_RISE_PX := 78.0
const SCATTER_MIN_PX := 34.0
const SCATTER_MAX_PX := 48.0
const DRIFT_X_PX := 10.0

var target_id: int = 0
var world_point: Vector3 = Vector3.ZERO
var total_damage: float = 0.0
var hit_count: int = 0
var is_weakpoint: bool = false
var is_rage_shot: bool = false
var is_resisted: bool = false
## Extra damage shown above the clamped total (raw minus dealt, summed over Rage hits and killing blows).
var overkill_extra: float = 0.0
var is_overkill: bool = false
var style: HitStyle = HitStyle.NORMAL
var elapsed_s: float = 0.0
## Clock for the rise and the sideways drift. Unlike `elapsed_s` (lifetime and fade), a merged hit
## does not reset it, so a number fed by steady fire keeps rising instead of snapping back.
var rise_elapsed_s: float = 0.0
var time_since_last_hit_s: float = 0.0
var label: Label
var tag_label: Label

var _bang: bool = false
var _last_hit_rage: bool = false
var _label_settings: LabelSettings
var _tag_settings: LabelSettings
var _scatter_x: float = 0.0
var _drift_dir: float = 1.0
var _tilt_rad: float = 0.0
var _pop_elapsed_s: float = 0.0
var _viewport_scale: float = 1.0
var _user_scale: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ZERO

	_label_settings = LabelSettings.new()
	_label_settings.font = ComicWord.comic_font()
	label = ComicWord.new()
	label.name = "Label"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.label_settings = _label_settings
	add_child(label)

	_tag_settings = LabelSettings.new()
	_tag_settings.font = ComicWord.comic_font()
	tag_label = ComicWord.new()
	tag_label.name = "Tag"
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.label_settings = _tag_settings
	tag_label.text = RESISTED_TAG
	tag_label.visible = false
	add_child(tag_label)


## Resets this pooled popup for a brand-new hit.
func start_hit(
	p_target_id: int,
	p_world_point: Vector3,
	p_damage: float,
	p_is_weakpoint: bool,
	p_is_rage_shot: bool,
	p_is_resisted: bool,
	p_scatter_sign: float,
	p_viewport_scale: float,
	p_user_scale: float,
) -> void:
	target_id = p_target_id
	world_point = p_world_point
	total_damage = p_damage
	hit_count = 1
	is_weakpoint = p_is_weakpoint
	is_rage_shot = p_is_rage_shot
	is_resisted = p_is_resisted
	overkill_extra = 0.0
	is_overkill = false
	_bang = false
	_last_hit_rage = p_is_rage_shot
	elapsed_s = 0.0
	rise_elapsed_s = 0.0
	time_since_last_hit_s = 0.0
	_pop_elapsed_s = 0.0
	_viewport_scale = maxf(p_viewport_scale, 0.25)
	_user_scale = maxf(p_user_scale, 0.25)

	(label as ComicWord).restart()
	_drift_dir = -1.0 if p_scatter_sign < 0.0 else 1.0
	_scatter_x = _drift_dir * randf_range(SCATTER_MIN_PX, SCATTER_MAX_PX)
	_refresh_style()
	_apply_animation()
	visible = true


## Merges a rapid follow-up hit on the same target: sums damage, escalates style, re-pops.
func merge_hit(
	p_world_point: Vector3,
	p_damage: float,
	p_is_weakpoint: bool,
	p_is_rage_shot: bool,
	_p_is_resisted: bool,
	p_viewport_scale: float,
	p_user_scale: float,
) -> void:
	total_damage += p_damage
	hit_count += 1
	is_weakpoint = is_weakpoint or p_is_weakpoint
	is_rage_shot = is_rage_shot or p_is_rage_shot
	_last_hit_rage = p_is_rage_shot
	world_point = world_point.lerp(p_world_point, 0.5)
	elapsed_s = 0.0
	time_since_last_hit_s = 0.0
	_pop_elapsed_s = 0.0
	_viewport_scale = maxf(p_viewport_scale, 0.25)
	_user_scale = maxf(p_user_scale, 0.25)

	_refresh_style()
	_apply_animation()


## Called with the pre-clamp numbers of the hit that was just announced. Rage-shot hits and killing
## blows show the raw damage with a "!"; raw damage of 2x the health left or more adds OVERKILL.
func apply_raw(raw_amount: float, dealt: float, health_before: float) -> void:
	var killed: bool = health_before - dealt <= 0.0001
	if not (_last_hit_rage or killed):
		return
	if raw_amount > dealt:
		overkill_extra += raw_amount - dealt
		_bang = true
		if raw_amount >= health_before * OVERKILL_RATIO:
			is_overkill = true
	_refresh_style()


## The number on screen: the clamped total plus the overkill part of Rage hits and killing blows.
func get_display_damage() -> float:
	return total_damage + overkill_extra


## Returns true if a follow-up hit on the same target is still inside the merge window.
func can_merge(merge_window_s: float) -> bool:
	return time_since_last_hit_s <= merge_window_s


## Advances animation timers; returns true once lifetime has expired.
func step(delta: float, p_viewport_scale: float) -> bool:
	_viewport_scale = maxf(p_viewport_scale, 0.25)
	elapsed_s += delta
	rise_elapsed_s += delta
	time_since_last_hit_s += delta
	_pop_elapsed_s += delta
	if elapsed_s >= LIFETIME_S:
		return true
	_apply_animation()
	return false


## Projects `world_point` through `camera` (or uses `fallback_pos` when no camera exists).
func update_screen_position(camera: Camera3D, fallback_pos: Vector2) -> void:
	var base_pos: Vector2 = fallback_pos
	if camera != null:
		if camera.is_position_behind(world_point):
			visible = false
			return
		visible = true
		base_pos = camera.unproject_position(world_point)
	else:
		visible = true

	var t: float = clampf(rise_elapsed_s / LIFETIME_S, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 2.2)
	var rise_px: float = _rise_distance_px() * _viewport_scale * ease_out
	var offset_x: float = (_scatter_x + _drift_dir * DRIFT_X_PX * ease_out) * _viewport_scale
	position = base_pos + Vector2(offset_x, -rise_px)
	_clear_crosshair(get_viewport_rect().size * 0.5 if is_inside_tree() else fallback_pos)


## Screen rect the label covers right now (pop scale and tilt included, as a bounding box).
func get_screen_rect() -> Rect2:
	var half: Vector2 = label.size * 0.5 * scale
	var c: float = absf(cos(rotation))
	var s: float = absf(sin(rotation))
	var ext := Vector2(half.x * c + half.y * s, half.x * s + half.y * c)
	return Rect2(position - ext, ext * 2.0)


## Slides the label sideways (along `_drift_dir`) out of the clear box around the screen centre.
func _clear_crosshair(centre: Vector2) -> void:
	var clear_px: float = 40.0
	if Tune.data != null:
		clear_px = Tune.data.damage_number_crosshair_clear_px
	var half: float = clear_px * _viewport_scale
	if half <= 0.0:
		return
	var rect: Rect2 = get_screen_rect()
	var box := Rect2(centre - Vector2(half, half), Vector2(half, half) * 2.0)
	if not rect.intersects(box):
		return
	if _drift_dir < 0.0:
		position.x += box.position.x - rect.end.x - 1.0
	else:
		position.x += box.end.x - rect.position.x + 1.0


## Returns the label's current fill colour (helper for inspection & tests).
func get_font_color() -> Color:
	return _label_settings.font_color


## Returns the label's current font size (helper for inspection & tests).
func get_font_size() -> int:
	return _label_settings.font_size


## Returns the label's current outline colour (helper for inspection & tests).
func get_outline_color() -> Color:
	return _label_settings.outline_color


func _refresh_style() -> void:
	if is_resisted and not is_weakpoint and not is_rage_shot:
		style = HitStyle.RESISTED
	elif is_rage_shot:
		style = HitStyle.RAGE
	elif is_weakpoint:
		style = HitStyle.WEAKPOINT
	else:
		style = HitStyle.NORMAL

	var base_size: int = BODY_FONT_SIZE
	var base_outline: int = BODY_OUTLINE_SIZE
	var shadow_px: float = 3.0
	var shadow_blur: int = 2
	var tilt_deg: float = 3.5

	match style:
		HitStyle.NORMAL:
			_label_settings.font_color = COLOR_BODY
			_label_settings.outline_color = COLOR_INK
			base_size = BODY_FONT_SIZE
			base_outline = BODY_OUTLINE_SIZE
			shadow_px = 3.0
			shadow_blur = 2
			tilt_deg = 3.5
		HitStyle.WEAKPOINT:
			_label_settings.font_color = COLOR_WEAKPOINT
			_label_settings.outline_color = COLOR_INK
			base_size = WEAKPOINT_FONT_SIZE
			base_outline = WEAKPOINT_OUTLINE_SIZE
			shadow_px = 4.0
			shadow_blur = 3
			tilt_deg = 5.5
		HitStyle.RESISTED:
			_label_settings.font_color = COLOR_RESISTED
			_label_settings.outline_color = COLOR_INK
			base_size = roundi(BODY_FONT_SIZE * RESISTED_SIZE_FACTOR)
			base_outline = roundi(BODY_OUTLINE_SIZE * RESISTED_SIZE_FACTOR)
			shadow_px = 2.0
			shadow_blur = 1
			tilt_deg = 2.5
		HitStyle.RAGE:
			_label_settings.font_color = COLOR_WEAKPOINT if is_weakpoint else COLOR_RAGE_CORE
			_label_settings.outline_color = COLOR_RAGE_EDGE
			base_size = RAGE_FONT_SIZE
			base_outline = RAGE_OUTLINE_SIZE
			shadow_px = 5.0
			shadow_blur = 5
			tilt_deg = 7.0

	var combined_scale: float = _viewport_scale * _user_scale
	_label_settings.font_size = maxi(10, roundi(float(base_size) * combined_scale))
	_label_settings.outline_size = maxi(3, roundi(float(base_outline) * combined_scale))
	_label_settings.shadow_color = COLOR_INK
	_label_settings.shadow_offset = Vector2(shadow_px, shadow_px) * combined_scale
	_label_settings.shadow_size = maxi(1, roundi(float(shadow_blur) * combined_scale))

	_tilt_rad = deg_to_rad(tilt_deg * _drift_dir)
	label.text = str(maxi(1, roundi(get_display_damage()))) + ("!" if (is_rage_shot or _bang) else "")
	label.reset_size()
	label.position = -label.size * 0.5

	tag_label.visible = is_overkill or style == HitStyle.RESISTED
	if tag_label.visible:
		tag_label.text = OVERKILL_TAG if is_overkill else RESISTED_TAG
		# amber means weakpoint, so a body hit's OVERKILL stays bone
		var overkill_color: Color = COLOR_WEAKPOINT if is_weakpoint else COLOR_BODY
		_tag_settings.font_color = overkill_color if is_overkill else COLOR_RESISTED
		_tag_settings.outline_color = COLOR_INK
		_tag_settings.font_size = maxi(8, roundi(16.0 * combined_scale))
		_tag_settings.outline_size = maxi(2, roundi(6.0 * combined_scale))
		tag_label.reset_size()
		tag_label.position = Vector2(-tag_label.size.x * 0.5, label.position.y + label.size.y - 4.0 * combined_scale)


func _apply_animation() -> void:
	var peak_scale: float = _pop_peak_scale()
	var start_scale: float = _pop_start_scale()
	var current_scale: float = 1.0

	if _pop_elapsed_s < POP_PEAK_S:
		var u: float = clampf(_pop_elapsed_s / POP_PEAK_S, 0.0, 1.0)
		current_scale = lerpf(start_scale, peak_scale, 1.0 - pow(1.0 - u, 2.0))
	elif _pop_elapsed_s < POP_SETTLE_S:
		var u: float = clampf((_pop_elapsed_s - POP_PEAK_S) / (POP_SETTLE_S - POP_PEAK_S), 0.0, 1.0)
		current_scale = lerpf(peak_scale, 1.0, 1.0 - pow(1.0 - u, 2.0))
	elif elapsed_s > FADE_START_S:
		var fade_u: float = clampf((elapsed_s - FADE_START_S) / (LIFETIME_S - FADE_START_S), 0.0, 1.0)
		current_scale = lerpf(1.0, 0.9, fade_u)

	var alpha: float = 1.0
	if elapsed_s > FADE_START_S:
		var fade_u: float = clampf((elapsed_s - FADE_START_S) / (LIFETIME_S - FADE_START_S), 0.0, 1.0)
		alpha = 1.0 - fade_u * fade_u

	scale = Vector2(current_scale, current_scale)
	rotation = _tilt_rad
	modulate = Color(1.0, 1.0, 1.0, alpha)


func _pop_start_scale() -> float:
	match style:
		HitStyle.WEAKPOINT:
			return 0.55
		HitStyle.RAGE:
			return 0.50
		_:
			return 0.65


func _pop_peak_scale() -> float:
	match style:
		HitStyle.WEAKPOINT:
			return 1.45
		HitStyle.RAGE:
			return 1.70
		_:
			return 1.25


func _rise_distance_px() -> float:
	match style:
		HitStyle.WEAKPOINT:
			return WEAKPOINT_RISE_PX
		HitStyle.RAGE:
			return RAGE_RISE_PX
		_:
			return BODY_RISE_PX
