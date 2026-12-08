extends Node3D
## Dev only: the Rage meter and Rage shot on the dummy's head. By hand: H adds 75 weakpoint damage,
## Q activates at 100, LMB fires. `-- --autoplay` (or the screenshot rig) fills, activates and fires.

var _scripted: bool = false
var _frame: int = 0
var _last_hit_text: String = "H: +75 weakpoint damage   Q: Rage at 100   LMB: fire"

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
	Events.hit_landed.connect(_on_hit_landed)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_H:
		_fake_weakpoint_hit(75.0)


func _physics_process(_delta: float) -> void:
	if _scripted:
		_frame += 1
		match _frame:
			5:
				_fake_weakpoint_hit(1000.0)
			15:
				Input.action_press(&"rage")
			16:
				Input.action_release(&"rage")
			22:
				Input.action_press(&"fire")
			23:
				Input.action_release(&"fire")
	_refresh_hud()


func _fake_weakpoint_hit(damage: float) -> void:
	Events.hit_landed.emit(_dummy, _dummy.global_position, Vector3.BACK, damage, true, false)


func _refresh_hud() -> void:
	var meter: float = _rage.get("meter")
	var active: bool = _rage.get("is_active")
	_fill.anchor_right = clampf(meter / Tune.data.rage_max, 0.0, 1.0)
	_fill.color = Color(0.96, 0.24, 0.16) if active else Color(0.95, 0.62, 0.12)
	_status_label.text = "%s  %d / %d" % ["RAGE ACTIVE" if active else "RAGE", roundi(meter),
			roundi(Tune.data.rage_max)]
	if active:
		_timer_label.text = "%.1f s left" % float(_rage.get("active_time_left"))
	else:
		_timer_label.text = "READY (Q)" if meter >= Tune.data.rage_max else "Build on weakpoints"
	_hit_label.text = _last_hit_text


func _on_hit_landed(_target: Node, _point: Vector3, _normal: Vector3, damage: float,
		is_weakpoint: bool, is_rage_shot: bool) -> void:
	if is_rage_shot:
		_last_hit_text = "RAGE SHOT: %d damage%s" % [roundi(damage), " on the weakpoint" if is_weakpoint else ""]
