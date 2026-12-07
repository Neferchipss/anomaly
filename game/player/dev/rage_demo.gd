extends Node3D
## Dev only: interactive Rage meter showcase. Play by hand (H: weakpoint hit +6, K: weakpoint kill +15,
## Q: activate Rage at 100, LMB: shoot dummy for x5 Rage shot), or run via `screenshot_rig` / `--autoplay`
## to drive a full build -> activate -> x5 Rage shot proof frame.

var _scripted: bool = false
var _frame: int = 0
var _meter: float = 0.0
var _active: bool = false
var _last_hit_text: String = "Press H (+6 WP hit), K (+15 WP kill), Q (Rage at 100), LMB (fire)"

@onready var _player: Node3D = $Player
@onready var _rage: Node = $Player/Rage
@onready var _dummy: Node3D = $TargetDummy
@onready var _fill: ColorRect = %BarFill
@onready var _status_label: Label = %StatusLabel
@onready var _hit_label: Label = %HitLabel
@onready var _timer_label: Label = %TimerLabel


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--autoplay" or arg.begins_with("--spec="):
			_scripted = true
			break
	Events.rage_changed.connect(_on_rage_changed)
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.hit_landed.connect(_on_hit_landed)
	_refresh_hud()


func _exit_tree() -> void:
	Input.action_release(&"rage")
	Input.action_release(&"fire")
	if Events.rage_changed.is_connected(_on_rage_changed):
		Events.rage_changed.disconnect(_on_rage_changed)
	if Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.disconnect(_on_rage_activated)
	if Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.disconnect(_on_rage_ended)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)


func _unhandled_input(event: InputEvent) -> void:
	if _scripted or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_H:
		Events.weapon_fired.emit(&"pistol", _player.global_position, Vector3.FORWARD)
		Events.hit_landed.emit(_dummy, _dummy.global_position, Vector3.BACK, 75.0, true, false)
	elif key.physical_keycode == KEY_K:
		Events.enemy_killed.emit(_dummy, true)


func _physics_process(_delta: float) -> void:
	if _scripted:
		_frame += 1
		match _frame:
			5:
				Events.weapon_fired.emit(&"pistol", _player.global_position, Vector3.FORWARD)
				for i: int in 10:
					Events.hit_landed.emit(_dummy, _dummy.global_position, Vector3.BACK, 75.0, true, false)
				for i: int in 3:
					Events.enemy_killed.emit(_dummy, true)
			15:
				Input.action_press(&"rage")
			16:
				Input.action_release(&"rage")
			22:
				Input.action_press(&"fire")
			23:
				Input.action_release(&"fire")
	_refresh_hud()


func _refresh_hud() -> void:
	var max_val: float = maxf(1.0, Tune.data.rage_max)
	var ratio: float = clampf(_meter / max_val, 0.0, 1.0)
	_fill.anchor_right = ratio
	_fill.color = Color(0.96, 0.24, 0.16, 1.0) if _active else Color(0.95, 0.62, 0.12, 1.0)
	var floor_tag: String = "  |  50 FLOOR SAFE" if bool(_rage.get("has_passed_floor")) else ""
	if _active:
		_status_label.text = "RAGE ACTIVE  %d / %d" % [roundi(_meter), roundi(max_val)]
		_timer_label.text = "%.1f s left" % float(_rage.get("active_time_left"))
	else:
		_status_label.text = "RAGE  %d / %d%s" % [roundi(_meter), roundi(max_val), floor_tag]
		_timer_label.text = "READY (Q)" if _meter >= max_val - 0.01 else "Build on weakpoints"
	_hit_label.text = _last_hit_text


func _on_rage_changed(value: float) -> void:
	_meter = value


func _on_rage_activated() -> void:
	_active = true


func _on_rage_ended() -> void:
	_active = false


func _on_hit_landed(
	_target: Node,
	_point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	if is_rage_shot:
		_last_hit_text = "x5 RAGE SHOT LANDED: %d DMG (is_rage_shot = true)" % roundi(damage)
	elif is_weakpoint:
		_last_hit_text = "Weakpoint hit (+%d Rage)" % roundi(Tune.data.rage_gain_weakpoint_hit)
	elif damage > 0.0:
		_last_hit_text = "Body hit: %d DMG (+0 Rage)" % roundi(damage)
