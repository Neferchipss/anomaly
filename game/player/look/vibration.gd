extends Node
## Gamepad vibration (child `Player/Look/Vibration`): short on a hit landed, strong on being hit,
## on a parry and on Rage activation. Silent unless the last device used was a gamepad.

## A preset was sent to the gamepad: `&"short"` or `&"strong"`.
signal rumbled(preset: StringName)

## Added to the bus by the parry task (#148); connected as soon as it exists.
const PARRY_SIGNAL := &"parry_succeeded"

const ControllerLookScript := preload("res://player/look/controller_look.gd")

var _strong_until_ms: int = 0

@onready var _look: ControllerLookScript = get_parent()


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)
	Events.player_damaged.connect(_on_player_damaged)
	Events.rage_activated.connect(_on_rage_activated)
	if Events.has_signal(PARRY_SIGNAL):
		Events.connect(PARRY_SIGNAL, _on_parry_succeeded)


func rumble(preset: StringName) -> void:
	var tune := Tune.data
	if not _look.using_gamepad or tune.vibration_strength <= 0.0:
		return
	var strong: bool = preset == &"strong"
	var now: int = Time.get_ticks_msec()
	# a hit must not cut a running strong rumble short
	if not strong and now < _strong_until_ms:
		return
	var seconds: float = tune.vibration_strong_s if strong else tune.vibration_short_s
	if strong:
		_strong_until_ms = now + roundi(seconds * 1000.0)
	var amount: float = clampf(tune.vibration_strength, 0.0, 1.0)
	# Godot's order: the light (high-frequency) motor first, then the heavy one
	Input.start_joy_vibration(_look.gamepad_id,
			(tune.vibration_strong_high if strong else tune.vibration_short_high) * amount,
			(tune.vibration_strong_low if strong else tune.vibration_short_low) * amount,
			seconds)
	rumbled.emit(preset)


func _on_hit_landed(_target: Node, _point: Vector3, _normal: Vector3, damage: float,
		_is_weakpoint: bool, _is_rage_shot: bool) -> void:
	# walls and floors report 0 damage
	if damage > 0.0:
		rumble(&"short")


func _on_player_damaged(_amount: float, _health_left: float, _source: Node) -> void:
	rumble(&"strong")


func _on_rage_activated() -> void:
	rumble(&"strong")


func _on_parry_succeeded(_attacker: Node) -> void:
	rumble(&"strong")
