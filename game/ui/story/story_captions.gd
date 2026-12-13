class_name StoryCaptions
extends CanvasLayer
## Story captions: walk within `TRIGGER_RADIUS` of a node with meta `story_beat` and a short
## comic bubble fades in at the top left, like a comic's narrator box. Never pauses, never takes
## input, once per level run. Text comes from `story_lines.tres` (beat id = marker node name), falling back to
## the marker's own meta text. Hidden at once by Options > Gameplay > Story captions.

const LINES_PATH := "res://ui/story/story_lines.tres"
## Ledger toasts find the captions here and hold while one shows (#1550).
const GROUP := &"story_captions"
const META := &"story_beat"
const TRIGGER_RADIUS := 7.0
const SHOW_SECONDS := 4.0
const FADE_SECONDS := 0.3
const DESIGN_SIZE := Vector2(1280.0, 720.0)

var lines: StoryLines
## Instance id of marker -> true, so a marker fires once per level run.
var _shown: Dictionary = {}
var _markers: Array[Node3D] = []
var _queue: Array[String] = []
var _showing: bool = false
var _tween: Tween
var _settings: Settings

@onready var _root: Control = %Root
@onready var _bubble: PanelContainer = %Bubble
@onready var _label: Label = %CaptionLabel


func _ready() -> void:
	add_to_group(GROUP)
	lines = load(LINES_PATH) as StoryLines
	if lines == null:
		lines = StoryLines.new()
	_settings = Settings.shared()
	_settings.settings_changed.connect(_on_setting_changed)
	_bubble.modulate.a = 0.0
	_bubble.visible = false
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	# Markers added later (streamed chunks) are picked up too.
	get_tree().node_added.connect(_on_node_added)
	_scan.call_deferred()


func _exit_tree() -> void:
	if _tween != null:
		_tween.kill()
	if _settings != null and _settings.settings_changed.is_connected(_on_setting_changed):
		_settings.settings_changed.disconnect(_on_setting_changed)


func _process(_delta: float) -> void:
	check_proximity()


func enabled() -> bool:
	return bool(_settings.get_value(&"story_captions"))


## Finds every `story_beat` node once. Called after the level loads.
func _scan() -> void:
	_markers.clear()
	_collect(get_tree().root)


func _collect(node: Node) -> void:
	_register(node)
	for child: Node in node.get_children():
		_collect(child)


func _on_node_added(node: Node) -> void:
	_register(node)


func _register(node: Node) -> void:
	if node is Node3D and node.has_meta(META) and not _markers.has(node):
		_markers.append(node)


## Queues the caption of every unseen marker within range of the player's camera.
func check_proximity() -> void:
	if not enabled():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var here: Vector3 = camera.global_position
	for marker: Node3D in _markers:
		if not is_instance_valid(marker) or not marker.is_inside_tree():
			continue
		var id: int = marker.get_instance_id()
		if _shown.has(id):
			continue
		if marker.global_position.distance_to(here) <= TRIGGER_RADIUS:
			_shown[id] = true
			_enqueue(String(marker.name), str(marker.get_meta(META)))


func _enqueue(beat_id: String, fallback: String) -> void:
	var text: String = lines.text_for(beat_id, fallback)
	if text.is_empty():
		return
	_queue.append(text)
	if not _showing:
		_next()


func _next() -> void:
	if _queue.is_empty() or not enabled():
		_showing = false
		_queue.clear()
		return
	_showing = true
	_label.text = _queue.pop_front()
	_bubble.visible = true
	UiSfx.play(&"story_caption")
	_tween = create_tween()
	_tween.tween_property(_bubble, "modulate:a", 1.0, FADE_SECONDS)
	_tween.tween_interval(maxf(SHOW_SECONDS - 2.0 * FADE_SECONDS, 0.0))
	_tween.tween_property(_bubble, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(_on_caption_done)


func _on_caption_done() -> void:
	_bubble.visible = false
	_showing = false
	_next()


func _on_setting_changed(key: StringName) -> void:
	if key != &"story_captions" or enabled():
		return
	if _tween != null:
		_tween.kill()
	_queue.clear()
	_showing = false
	_bubble.modulate.a = 0.0
	_bubble.visible = false


## True while a caption is on screen (visible bubble).
func is_showing() -> bool:
	return _showing


func queued_count() -> int:
	return _queue.size()


func current_text() -> String:
	return _label.text


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
