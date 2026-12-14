class_name SpeedrunTimer
extends Control
## Optional run clock in the HUD's top-right corner (Options > Gameplay > Speedrun timer).
## Counts from the moment the HUD enters the tree, like `LevelExit`, and stops on
## `Events.level_completed`, adopting that event's `time_sec` so it always equals the LEVEL CLEAR card.
## A paused tree does not advance it (default process mode). Each `arena_cleared` records a split
## and shows it under the clock for `SPLIT_SHOW_S`. Hidden while the setting is off.
## While the level has a clock (its level exit or the boss stage, which a CONTINUE sets back from the save),
## the timer shows that clock, so a resumed run carries on from its saved time (#2343). Arenas that a resume
## restores are counted, so later splits keep their numbers, but show no split.

const SETTING_KEY := &"speedrun_timer_enabled"
const SPLIT_SHOW_S := 2.0
## How often to look again for the level's clock while there is none (a bare HUD, or before the level loads).
const CLOCK_LOOK_S := 1.0

var elapsed_s: float = 0.0
## Each: {"label": "A1", "arena_id": StringName, "time_s": float}
var splits: Array[Dictionary] = []

var _running: bool = true
var _split_left: float = 0.0
var _settings: Settings
var _level_clock: Node
var _look_left: float = 0.0

@onready var _clock: Label = %ClockLabel
@onready var _split: Label = %SplitLabel


func _ready() -> void:
	add_to_group(&"speedrun_timer")
	_settings = Settings.shared()
	_settings.settings_changed.connect(_on_settings_changed)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.level_completed.connect(_on_level_completed)
	_split.visible = false
	_refresh()


func _exit_tree() -> void:
	if _settings != null and _settings.settings_changed.is_connected(_on_settings_changed):
		_settings.settings_changed.disconnect(_on_settings_changed)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if Events.level_completed.is_connected(_on_level_completed):
		Events.level_completed.disconnect(_on_level_completed)


func _process(delta: float) -> void:
	if _running:
		var clock: Node = _find_level_clock(delta)
		if clock != null:
			elapsed_s = float(clock.get(&"elapsed_s"))
		else:
			elapsed_s += delta
		_clock.text = format_time(elapsed_s)
	if _split_left > 0.0:
		_split_left -= delta
		if _split_left <= 0.0:
			_split.visible = false


func is_running() -> bool:
	return _running


## `mm:ss.cc`
static func format_time(seconds: float) -> String:
	var centis: int = int(maxf(seconds, 0.0) * 100.0)
	return "%02d:%02d.%02d" % [centis / 6000, (centis / 100) % 60, centis % 100]


## The current level's clock, or null. The lookup walks the level, so a miss waits `CLOCK_LOOK_S` to look again.
func _find_level_clock(delta: float) -> Node:
	if _level_clock != null and is_instance_valid(_level_clock) and _level_clock.is_inside_tree():
		return _level_clock
	_level_clock = null
	_look_left -= delta
	if _look_left > 0.0:
		return null
	_look_left = CLOCK_LOOK_S
	_level_clock = SaveSlots._level_clock(get_tree().current_scene)
	return _level_clock


func _refresh() -> void:
	visible = bool(_settings.get_value(SETTING_KEY))
	_clock.text = format_time(elapsed_s)


func _on_settings_changed(key: StringName) -> void:
	if key == SETTING_KEY:
		_refresh()


func _on_arena_cleared(arena_id: StringName) -> void:
	if not _running:
		return
	var label := "A%d" % (splits.size() + 1)
	splits.append({"label": label, "arena_id": arena_id, "time_s": elapsed_s})
	# Restored by CONTINUE, not cleared now: counted, not shown.
	if bool(SaveSlots.get(&"_resuming")):
		return
	_split.text = "%s %s" % [label, format_time(elapsed_s)]
	_split.visible = true
	_split_left = SPLIT_SHOW_S


func _on_level_completed(_level_id: StringName, time_sec: float) -> void:
	_running = false
	elapsed_s = time_sec
	_clock.text = format_time(elapsed_s)
