class_name SpringScreen
extends Control
## The root of a screen that springs open and shut. Put the screen's content under it and call
## `open()` / `close()`. It animates its own scale and alpha, so fit-to-window scaling belongs on a
## child. Runs while the tree is paused.

signal opened
signal closed

const OPEN_S := 0.16
const CLOSE_S := 0.12

var _open: bool = false
var _tween: Tween


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func is_open() -> bool:
	return _open


func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	if not is_inside_tree():
		opened.emit()
		return
	scale = Vector2(0.92, 0.92)
	modulate.a = 0.0
	_start(Vector2.ONE, 1.0, OPEN_S, Tween.TRANS_BACK, Tween.EASE_OUT)
	_tween.chain().tween_callback(opened.emit)


func close() -> void:
	if not _open:
		return
	_open = false
	if not is_inside_tree():
		_finish_close()
		return
	_start(Vector2(0.95, 0.95), 0.0, CLOSE_S, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tween.chain().tween_callback(_finish_close)


func _start(to_scale: Vector2, alpha: float, seconds: float, trans: Tween.TransitionType,
		easing: Tween.EaseType) -> void:
	if _tween != null:
		_tween.kill()
	pivot_offset = size * 0.5
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	_tween.set_ignore_time_scale()
	_tween.tween_property(self, "scale", to_scale, seconds).set_trans(trans).set_ease(easing)
	_tween.tween_property(self, "modulate:a", alpha, seconds)


func _finish_close() -> void:
	visible = false
	closed.emit()
