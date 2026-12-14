class_name BossPips
extends Control
## Final-boss progress (D-004): no health bar, just the boss plate with three phase pips and, under the current
## pip, one dot per weakpoint still alive in that phase. Hidden until `boss_started`.
## Hears only the `boss_*` events (contract `boss`, #5). The `on_*` handlers are public so a
## test can drive a whole fight by hand, and the signals are connected only when the bus has
## them, so the HUD still loads before the boss controller task adds them.

const COL_INK := Color("141012")
const COL_FILL := Color("f4ecdf")
const COL_HIGHLIGHT := Color("f4ecdf")
const COL_EMPTY := Color("281819")
const COL_BORDER := Color("141012")
const PHASES := 3
const SKEW := 0.18
const PIP_SIZE := Vector2(96.0, 14.0)
const PIP_GAP := 14.0
const DOT_RADIUS := 6.0
const DOT_GAP := 9.0
const DOT_ROW_TOP := 55.0
const PIP_TOP := 30.0
const TITLE := "THE DEADPUMP"
const FADE_SECONDS := 0.6
## The one line said at the start of each stage (#2296), by phase; index 3 is the iris stage.
const GOALS: Array[String] = ["Break the arm joints", "Get off the floor. Crack the valves",
		"Cut the cables", "Shoot the eye"]
const GOAL_BASELINE_Y := 92.0
const GOAL_FONT_SIZE := 24

var _per_phase: Array[int] = []
## Weakpoints still alive in each phase. A hit during a damage window can break the NEXT phase's
## part, so the count is kept per phase (picked from the part id) and shown when that phase comes.
var _remaining: Array[int] = []
var _current: int = 0 ## 1..3 while fighting, 4 once defeated, 0 before the fight
var _alive: int = 0
var _tween: Tween
var _goal: String = ""
var _goal_left: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	HudPlate.behind(self, &"rust", Vector4.ZERO, false, 8)
	_connect_if_present(&"boss_started", on_boss_started)
	_connect_if_present(&"boss_phase_changed", on_boss_phase_changed)
	_connect_if_present(&"boss_weakpoint_destroyed", on_boss_weakpoint_destroyed)
	_connect_if_present(&"boss_defeated", on_boss_defeated)


func _connect_if_present(signal_name: StringName, handler: Callable) -> void:
	if Events.has_signal(signal_name):
		Events.connect(signal_name, handler)


func _process(delta: float) -> void:
	_goal_left -= delta
	if _goal_left <= 0.0:
		set_process(false)
	queue_redraw()


## The goal line now showing, "" once it has had its time.
func goal_text() -> String:
	return _goal if _goal_left > 0.0 else ""


func _say(goal: String) -> void:
	_goal = goal
	_goal_left = Tune.data.boss_goal_line_s
	set_process(true)
	queue_redraw()


func on_boss_started(weakpoints_per_phase: Array) -> void:
	_per_phase.clear()
	for n: Variant in weakpoints_per_phase:
		_per_phase.append(int(n))
	_remaining = _per_phase.duplicate()
	if _tween:
		_tween.kill()
	modulate.a = 1.0
	_current = 1
	_alive = _remaining_for(1)
	visible = true
	_say(GOALS[0])


func on_boss_phase_changed(phase: int) -> void:
	if _current == 0:
		return
	var entered: int = clampi(phase, 1, PHASES + 1)
	# The same phase again is a retry: its weakpoints and every later phase's are back.
	if entered == _current:
		for i: int in range(entered - 1, _remaining.size()):
			_remaining[i] = _per_phase[i]
	_current = entered
	_alive = _remaining_for(_current)
	if entered <= PHASES:
		_say(GOALS[entered - 1])
	else:
		_goal_left = 0.0
	queue_redraw()


func on_boss_weakpoint_destroyed(part_id: StringName, remaining_in_phase: int) -> void:
	if _current == 0:
		return
	var phase: int = phase_for_part(part_id, _current)
	if phase < 1 or phase > _remaining.size():
		return
	_remaining[phase - 1] = clampi(remaining_in_phase, 0, _count_for(phase))
	if phase == PHASES and _current == PHASES and _remaining[phase - 1] == 0 \
			and String(part_id).begins_with("anchor_"):
		_say(GOALS[PHASES])
	if phase == _current:
		_alive = _remaining[phase - 1]
		queue_redraw()


## The phase a weakpoint belongs to, from its id: `arm_*` 1, `valve_*` 2, `anchor_*` 3; any other id
## (the `iris` included) counts for `current`.
static func phase_for_part(part_id: StringName, current: int) -> int:
	var id: String = String(part_id)
	if id.begins_with("arm_"):
		return 1
	if id.begins_with("valve_"):
		return 2
	if id.begins_with("anchor_"):
		return 3
	return current


func on_boss_defeated() -> void:
	if _current == 0:
		return
	_current = PHASES + 1
	_alive = 0
	_goal_left = 0.0
	queue_redraw()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(func() -> void: visible = false)


func pip_count() -> int:
	return PHASES


## Pips already completed (filled).
func filled_pips() -> int:
	return clampi(_current - 1, 0, PHASES) if _current > 0 else 0


## 1..3 for the highlighted pip, 0 when none.
func current_pip() -> int:
	return _current if _current >= 1 and _current <= PHASES else 0


func dots_alive() -> int:
	return _alive


func dots_total() -> int:
	return _count_for(_current)


func _remaining_for(phase: int) -> int:
	if phase < 1 or phase > _remaining.size():
		return 0
	return _remaining[phase - 1]


func _count_for(phase: int) -> int:
	if phase < 1 or phase > _per_phase.size():
		return 0
	return _per_phase[phase - 1]


func _pip_x(i: int) -> float:
	var total: float = PIP_SIZE.x * PHASES + PIP_GAP * (PHASES - 1)
	return (size.x - total) * 0.5 + float(i) * (PIP_SIZE.x + PIP_GAP)


func _draw() -> void:
	if _current == 0:
		return
	draw_string(PlateArt.STENCIL, Vector2(0.0, 22.0), TITLE, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, COL_INK)
	var lean: float = PIP_SIZE.y * SKEW
	for i: int in range(PHASES):
		var x: float = _pip_x(i)
		var pts := PackedVector2Array([
			Vector2(x + lean, PIP_TOP), Vector2(x + PIP_SIZE.x, PIP_TOP),
			Vector2(x + PIP_SIZE.x - lean, PIP_TOP + PIP_SIZE.y), Vector2(x, PIP_TOP + PIP_SIZE.y),
		])
		var phase: int = i + 1
		var done: bool = phase < _current
		var is_current: bool = phase == _current
		draw_colored_polygon(pts, COL_FILL if done else (COL_HIGHLIGHT if is_current else COL_EMPTY))
		pts.append(pts[0])
		draw_polyline(pts, COL_BORDER, 4.0 if is_current else 2.0)
	_draw_goal()
	if current_pip() == 0:
		return
	var n: int = _count_for(_current)
	var cx: float = _pip_x(_current - 1) + PIP_SIZE.x * 0.5
	var row_w: float = float(n) * DOT_RADIUS * 2.0 + float(maxi(n - 1, 0)) * DOT_GAP
	for d: int in range(n):
		var c := Vector2(cx - row_w * 0.5 + DOT_RADIUS + float(d) * (DOT_RADIUS * 2.0 + DOT_GAP), DOT_ROW_TOP)
		if d < _alive:
			draw_circle(c, DOT_RADIUS, COL_HIGHLIGHT)
			draw_arc(c, DOT_RADIUS, 0.0, TAU, 20, COL_INK, 2.5)
		else:
			draw_circle(c, DOT_RADIUS - 1.5, COL_EMPTY)
			draw_arc(c, DOT_RADIUS - 1.5, 0.0, TAU, 20, COL_INK, 2.0)


func _draw_goal() -> void:
	var text: String = goal_text()
	if text.is_empty():
		return
	var width: float = PlateArt.STENCIL.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, GOAL_FONT_SIZE).x
	var at := Vector2((size.x - width) * 0.5, GOAL_BASELINE_Y)
	var fade := Color(1.0, 1.0, 1.0, clampf(_goal_left / FADE_SECONDS, 0.0, 1.0))
	draw_string_outline(PlateArt.STENCIL, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, GOAL_FONT_SIZE, 8, COL_INK * fade)
	draw_string(PlateArt.STENCIL, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, GOAL_FONT_SIZE, COL_FILL * fade)
