class_name BossTitleCard
extends Control
## Comic title card for the final boss (D-004: "a 2 s title card, no cutscene"). Slams in on
## `Events.boss_started`, holds, and is gone `Tune.data.boss_title_card_s` after the event.
## Takes no input, never pauses, and shows once per fight (a phase-checkpoint restart does not
## re-emit `boss_started`; a second one without `boss_defeated` in between is ignored).
## Sits in the upper third below the phase pips, never over the crosshair or the centre third.

## Placeholder until NEFER sets the story text.
const BOSS_NAME := "THE HEART OF THE WRECK"
const SLAM_SECONDS := 0.14
const SLAM_SCALE := 1.6

var _time_left: float = 0.0
var _elapsed: float = 0.0
var _shown_this_fight: bool = false

@onready var _panel: Control = %Panel
@onready var _title: Label = %TitleLabel


func _ready() -> void:
	HudPlate.behind($Panel, &"rust", Vector4(48, 14, 48, 18), false, 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.text = BOSS_NAME
	visible = false
	set_process(false)
	if Events.has_signal(&"boss_started"):
		Events.connect(&"boss_started", _on_boss_started)
	if Events.has_signal(&"boss_defeated"):
		Events.connect(&"boss_defeated", _on_boss_defeated)


func _process(delta: float) -> void:
	step(delta)


## Advances the card; `_process` calls it, tests call it directly.
func step(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= delta
	_elapsed += delta
	if _time_left <= 0.0:
		visible = false
		set_process(false)
		return
	_apply_slam()


func is_showing() -> bool:
	return visible


func title_text() -> String:
	return _title.text


## Global rect of the lettering panel (valid while shown).
func panel_rect() -> Rect2:
	return _panel.get_global_rect()


func _apply_slam() -> void:
	var t: float = clampf(_elapsed / SLAM_SECONDS, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - t, 3.0)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * lerpf(SLAM_SCALE, 1.0, eased)
	_panel.modulate.a = eased


func _on_boss_started(_weakpoints_per_phase: Array) -> void:
	if _shown_this_fight:
		return
	_shown_this_fight = true
	_time_left = maxf(Tune.data.boss_title_card_s, 0.1)
	_elapsed = 0.0
	visible = true
	_apply_slam()
	set_process(true)


func _on_boss_defeated() -> void:
	_shown_this_fight = false
