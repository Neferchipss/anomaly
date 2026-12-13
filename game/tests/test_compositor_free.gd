extends RefCounted
## Dropping the last reference to a comic compositor effect must not raise a script error (#1822).

const OutlineEffectScript := preload("res://shaders/comic/compositor_comic_outline.gd")
const GrainEffectScript := preload("res://shaders/comic/compositor_comic_grain.gd")

var _failed: Array[String] = []


class ErrorRecorder extends Logger:
	var errors: PackedStringArray = PackedStringArray()

	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			errors.append("%s (%s:%d)" % [rationale if not rationale.is_empty() else code, file, line])


func test_freeing_outline_effect_raises_no_script_error() -> void:
	_create_and_drop(OutlineEffectScript)


func test_freeing_grain_effect_raises_no_script_error() -> void:
	_create_and_drop(GrainEffectScript)


func _create_and_drop(script: GDScript) -> void:
	var recorder := ErrorRecorder.new()
	OS.add_logger(recorder)
	var effect: CompositorEffect = script.new()
	var ref: WeakRef = weakref(effect)
	effect = null
	OS.remove_logger(recorder)
	if ref.get_ref() != null:
		_failed.append("effect was not freed")
	for message: String in recorder.errors:
		_failed.append("script error: %s" % message)
