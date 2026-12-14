extends RefCounted
## The first-launch choice (#2140), with no engine calls: feed it one rendered frame time per frame and the
## time since it started, render `preset`, stop when `done`. `choice` is the highest preset that holds 60 fps
## with a 25 % margin, "low" when neither does, or "" when no frame could be timed.

const LIMIT_MS := 1000.0 / 60.0 * 0.75
## Highest first.
const PRESETS: Array[String] = ["high", "low"]
## The probe never adds more than this.
const BUDGET_MS := 1500.0
## Frames ignored after a preset change: shader compiles and the change itself.
const WARMUP_FRAMES := 6
const WARMUP_MS := 150.0
const SAMPLES := 24
## Enough to judge a preset when time runs out.
const MIN_SAMPLES := 3

var preset: String = PRESETS[0]
var choice: String = ""
var done: bool = false
## preset -> median frame ms of the presets judged.
var medians: Dictionary = {}

var _samples := PackedFloat64Array()
var _frames: int = 0
var _since_ms: float = 0.0


func feed(frame_ms: float, now_ms: float) -> void:
	if done:
		return
	_frames += 1
	var warm: bool = _frames > WARMUP_FRAMES or now_ms - _since_ms >= WARMUP_MS
	if warm and frame_ms > 0.0:
		_samples.append(frame_ms)
	var out_of_time: bool = now_ms >= BUDGET_MS
	if _samples.size() >= SAMPLES or (out_of_time and _samples.size() >= MIN_SAMPLES):
		_judge(now_ms, out_of_time)
	elif out_of_time:
		# A preset below one already too slow is the safe answer even untimed.
		_finish(PRESETS[-1] if not medians.is_empty() else "")


func _judge(now_ms: float, out_of_time: bool) -> void:
	_samples.sort()
	var median: float = _samples[_samples.size() / 2]
	medians[preset] = median
	var next: int = PRESETS.find(preset) + 1
	if median <= LIMIT_MS:
		_finish(preset)
	elif next >= PRESETS.size() or out_of_time:
		_finish(PRESETS[-1])
	else:
		preset = PRESETS[next]
		_samples.clear()
		_frames = 0
		_since_ms = now_ms


func _finish(result: String) -> void:
	choice = result
	done = true
