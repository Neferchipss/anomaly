extends RefCounted
## #2140: frames over `SLOW_MS` for `HOLD_S` in a row lower the render scale one step, never below `FLOOR`,
## for this session only. `tick` takes the real length of each frame, so tests drive it with a fake clock.

const SLOW_MS := 20.0
const HOLD_S := 4.0
const STEP := 10
const FLOOR := 70
## One freeze counts as this much at most: a single hitch is not four slow seconds.
const MAX_FRAME_S := 0.5

var _slow_s: float = 0.0


## `blocked`: loading, paused and other times that say nothing about play. `settings` is a `Settings`.
func tick(frame_s: float, blocked: bool, settings: RefCounted) -> void:
	if blocked or frame_s * 1000.0 <= SLOW_MS + 0.001:
		_slow_s = 0.0
		return
	_slow_s += minf(frame_s, MAX_FRAME_S)
	if _slow_s < HOLD_S - 0.001:
		return
	_slow_s = 0.0
	var scale: int = int(settings.call(&"get_value", &"render_scale"))
	if scale > FLOOR:
		settings.call(&"lower_render_scale", maxi(scale - STEP, FLOOR))
