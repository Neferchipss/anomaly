extends RefCounted
## The full run's book-keeping (#2119): one row per stage (name, seconds, worst frame, errors pushed),
## the engine's errors counted through an `OS.add_logger` hook, and the "no progress for 60 s" clock.

const STUCK_AFTER_S := 60.0


## Every error the engine pushed since `hook()`: script errors and `push_error`. Warnings are kept apart.
class ErrorCounter extends Logger:
	var errors: PackedStringArray = []
	var warnings: PackedStringArray = []
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var text: String = "%s (%s:%d %s)" % [code if rationale.is_empty() else rationale, file, line, function]
		_lock.lock()
		if error_type == ERROR_TYPE_WARNING:
			warnings.append(text)
		else:
			errors.append(text)
		_lock.unlock()

	func error_count() -> int:
		_lock.lock()
		var count: int = errors.size()
		_lock.unlock()
		return count


var counter := ErrorCounter.new()
## Rows: {name, seconds, worst_ms, errors, note, picture}.
var rows: Array[Dictionary] = []
## Set when a stage gave up; empty while the run is healthy.
var failure: String = ""

var _hooked: bool = false
var _row: Dictionary = {}
var _start_ms: int = 0
var _errors_before: int = 0
var _progress: Variant = null
var _progress_ms: int = 0


func hook() -> void:
	if not _hooked:
		_hooked = true
		OS.add_logger(counter)


func unhook() -> void:
	if _hooked:
		_hooked = false
		OS.remove_logger(counter)


func begin(stage_name: String, now_ms: int = Time.get_ticks_msec()) -> void:
	_row = {"name": stage_name, "seconds": 0.0, "worst_ms": 0.0, "errors": 0, "note": "", "picture": ""}
	_start_ms = now_ms
	_errors_before = counter.error_count()
	_progress = null
	_progress_ms = now_ms


func stage_name() -> String:
	return String(_row.get("name", ""))


func stage_seconds(now_ms: int = Time.get_ticks_msec()) -> float:
	return float(now_ms - _start_ms) * 0.001


func frame(ms: float) -> void:
	if not _row.is_empty():
		_row["worst_ms"] = maxf(float(_row["worst_ms"]), ms)


func note(text: String) -> void:
	if not _row.is_empty():
		_row["note"] = text if String(_row["note"]).is_empty() else "%s; %s" % [_row["note"], text]


func set_picture(file: String) -> void:
	if not _row.is_empty():
		_row["picture"] = file


func has_picture() -> bool:
	return not String(_row.get("picture", "")).is_empty()


## Feed the stage's progress value each tick. True once it has not changed for `STUCK_AFTER_S`.
func stuck(progress: Variant, now_ms: int = Time.get_ticks_msec()) -> bool:
	if typeof(progress) != typeof(_progress) or progress != _progress:
		_progress = progress
		_progress_ms = now_ms
	return float(now_ms - _progress_ms) * 0.001 >= STUCK_AFTER_S


## Closes the running stage. `gave_up` is the reason it stopped, if it did not finish.
func end(gave_up: String = "", now_ms: int = Time.get_ticks_msec()) -> Dictionary:
	if _row.is_empty():
		return {}
	_row["seconds"] = stage_seconds(now_ms)
	_row["errors"] = counter.error_count() - _errors_before
	if not gave_up.is_empty():
		failure = "STUCK at stage \"%s\" after %.0f s: %s" % [_row["name"], _row["seconds"], gave_up]
		note("STUCK")
	rows.append(_row)
	var done: Dictionary = _row
	_row = {}
	return done


func total_errors() -> int:
	return counter.error_count()


func table() -> String:
	var lines: PackedStringArray = ["| stage | seconds | worst frame ms | errors | note |", "|---|---|---|---|---|"]
	var seconds: float = 0.0
	for row: Dictionary in rows:
		seconds += float(row["seconds"])
		lines.append("| %s | %.1f | %.0f | %d | %s |" % [row["name"], row["seconds"], row["worst_ms"],
				row["errors"], row["note"]])
	lines.append("| **total** | %.1f |  | %d |  |" % [seconds, total_errors()])
	return "\n".join(lines)
