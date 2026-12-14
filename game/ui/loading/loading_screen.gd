class_name LoadingScreen
extends ShaderWarmup
## The loading cover (#2034): a picture of the level and its enemies, its number and name on plates, one
## tip, and the progress drawn as a weld with a spark at its tip. `SceneLoader` instances it; it keeps
## every node and method `ShaderWarmup` needs (`%Progress` is the hidden number the weld follows).
##
## The pictures are rendered from the levels themselves: `node game/ui/loading/render_pictures.mjs`.

const SCENE_PATH_LOADING := "res://ui/loading/loading_screen.tscn"
const PICTURE_DIR := "res://ui/loading/pictures"
## The weld never sits still on a long step (a scene swap blocks a frame): it creeps ahead of the real
## progress by at most this much, and only forward.
const CREEP_MAX := 0.04
const CREEP_PER_SEC := 0.02
const CREEP_AFTER_SEC := 0.25

var _weld_value: float = 0.0
var _still_sec: float = 0.0
var _last_bar: float = -1.0

@onready var _weld: WeldBar = %Weld
@onready var _picture: TextureRect = %Picture


## `res://ui/loading/pictures/level_<n>.jpg`, or "" when there is no picture for that level.
static func picture_path(number: int) -> String:
	var path: String = "%s/level_%d.jpg" % [PICTURE_DIR, number]
	return path if ResourceLoader.exists(path) else ""


func _ready() -> void:
	super()
	_weld.value = 0.0
	_bar.value_changed.connect(_on_bar_changed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


## The project has no stretch mode: the cover is laid out at 1280x720 and scaled up (#2236).
func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var k: float = minf(view.x / 1280.0, view.y / 720.0)
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.scale = Vector2(k, k)
	_panel.size = view / k


func _process(delta: float) -> void:
	var target: float = _bar.value / 100.0
	if target >= 1.0:
		_weld_value = 1.0
	elif is_equal_approx(target, _last_bar):
		_still_sec += delta
		if _still_sec > CREEP_AFTER_SEC:
			_weld_value = minf(_weld_value + CREEP_PER_SEC * delta, minf(target + CREEP_MAX, 0.99))
	_weld_value = maxf(_weld_value, target)
	_last_bar = target
	if _weld.value != _weld_value:
		_weld.value = _weld_value


func _on_bar_changed(_value: float) -> void:
	_still_sec = 0.0
	_weld_value = maxf(_weld_value, _bar.value / 100.0)
	_weld.value = _weld_value


## Number plate, name plate and the picture of that level. `info` is {number, name} or empty.
func show_level(info: Dictionary) -> void:
	super(info)
	_level_label.visible = info.has("number")
	_name_label.visible = not String(info.get("name", "")).is_empty()
	var path: String = picture_path(int(info["number"])) if info.has("number") else ""
	_picture.texture = load(path) as Texture2D if path != "" else null
