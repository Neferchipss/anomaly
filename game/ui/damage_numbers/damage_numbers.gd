class_name DamageNumbers
extends CanvasLayer
## World-projected floating comic damage numbers driven strictly by `Events.hit_landed`.
## Merges rapid hits per target within `merge_window_s` (Fortnite-style cumulative popups),
## scales cleanly across 720p/1440p, and honours `Tune.data.damage_numbers_enabled` / `_scale`.

const DamageNumberScript := preload("res://ui/damage_numbers/damage_number.gd")

## Authored viewport baseline (matches `hud.gd`).
const DESIGN_SIZE := Vector2(1280.0, 720.0)
## Default OFL bold condensed comic font path (loaded automatically once present in `ui/theme/`).
const DEFAULT_FONT_PATH := "res://ui/theme/bangers_regular.ttf"
const MAX_POOL_SIZE := 32

## Optional explicit font override; when null, loads `DEFAULT_FONT_PATH` or builds a bold comic fallback.
@export var comic_font: Font
## Rapid-hit merge window per target in seconds (assault rifle, volley pellets).
@export_range(0.05, 1.5, 0.05) var merge_window_s: float = 0.40

var _active: Array[DamageNumberScript] = []
var _pool: Array[DamageNumberScript] = []
var _by_target: Dictionary[int, DamageNumberScript] = {}
var _resolved_font: Font
var _viewport_scale: float = 1.0
var _scatter_flip: float = 1.0

@onready var _root: Control = %Root


func _ready() -> void:
	_resolved_font = _build_font()
	Events.hit_landed.connect(_on_hit_landed)
	get_viewport().size_changed.connect(_update_viewport_scale)
	_update_viewport_scale()
	set_process(false)


func _exit_tree() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	clear_all()


func _process(delta: float) -> void:
	advance(delta)


## Advances active popups by `delta` seconds and updates their projected screen positions.
func advance(delta: float) -> void:
	if _active.is_empty():
		set_process(false)
		return

	var camera: Camera3D = get_viewport().get_camera_3d()
	var fallback_pos: Vector2 = _fallback_screen_pos()

	var i: int = _active.size() - 1
	while i >= 0:
		var popup: DamageNumberScript = _active[i]
		if popup.step(delta, _viewport_scale):
			_retire(i)
		else:
			popup.update_screen_position(camera, fallback_pos)
		i -= 1

	if _active.is_empty():
		set_process(false)


## Returns currently active damage number popups (useful for tests and inspection).
func get_active_numbers() -> Array[DamageNumberScript]:
	return _active.duplicate()


## Immediately hides and recycles all active damage numbers.
func clear_all() -> void:
	for i: int in range(_active.size() - 1, -1, -1):
		_retire(i)
	_by_target.clear()
	set_process(false)


func _acquire() -> DamageNumberScript:
	if not _pool.is_empty():
		return _pool.pop_back()
	var popup: DamageNumberScript = DamageNumberScript.new()
	_root.add_child(popup)
	return popup


func _retire(active_index: int) -> void:
	var popup: DamageNumberScript = _active[active_index]
	_active.remove_at(active_index)
	if popup.target_id != 0 and _by_target.get(popup.target_id) == popup:
		_by_target.erase(popup.target_id)
	popup.visible = false
	if _pool.size() < MAX_POOL_SIZE:
		_pool.append(popup)
	else:
		popup.queue_free()


func _update_viewport_scale() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		_viewport_scale = 1.0
		return
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	_viewport_scale = factor if factor > 0.0 else 1.0


func _fallback_screen_pos() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.x > 0.0 and view.y > 0.0:
		return view * 0.5
	return DESIGN_SIZE * 0.5


func _is_enabled() -> bool:
	if Tune.data == null:
		return true
	return Tune.data.damage_numbers_enabled


func _user_scale() -> float:
	if Tune.data == null:
		return 1.0
	return Tune.data.damage_numbers_scale


func _build_font() -> Font:
	if comic_font != null:
		return comic_font
	if ResourceLoader.exists(DEFAULT_FONT_PATH):
		var loaded: Resource = load(DEFAULT_FONT_PATH)
		if loaded is Font:
			return loaded as Font
	if FileAccess.file_exists(DEFAULT_FONT_PATH):
		var dynamic_font := FontFile.new()
		if dynamic_font.load_dynamic_font(DEFAULT_FONT_PATH) == OK:
			return dynamic_font
	# Bold condensed comic-slanted fallback until the OFL display font is bundled in `ui/theme/`.
	var variation := FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.variation_embolden = 0.65
	variation.variation_transform = Transform2D(Vector2(0.88, 0.0), Vector2(-0.14, 1.0), Vector2.ZERO)
	variation.spacing_glyph = -1
	return variation


func _on_hit_landed(
	target: Node,
	point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	if damage <= 0.0 or not _is_enabled():
		return

	var target_id: int = target.get_instance_id() if target != null else 0
	var user_scale: float = _user_scale()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var fallback_pos: Vector2 = _fallback_screen_pos()

	if target_id != 0 and _by_target.has(target_id):
		var existing: DamageNumberScript = _by_target[target_id]
		if is_instance_valid(existing) and existing.can_merge(merge_window_s):
			existing.merge_hit(point, damage, is_weakpoint, is_rage_shot, _viewport_scale, user_scale, _resolved_font)
			existing.update_screen_position(camera, fallback_pos)
			set_process(true)
			return
		_by_target.erase(target_id)

	var popup: DamageNumberScript = _acquire()
	_scatter_flip = -_scatter_flip
	popup.start_hit(
		target_id,
		point,
		damage,
		is_weakpoint,
		is_rage_shot,
		_scatter_flip,
		_viewport_scale,
		user_scale,
		_resolved_font,
	)
	popup.update_screen_position(camera, fallback_pos)
	_active.append(popup)
	if target_id != 0:
		_by_target[target_id] = popup
	set_process(true)
