extends Node3D
## Dev only: a small shooting range. Play it by hand (1 pistol, 2 rifle), or run with
## `-- --autoplay` to drive both modes for the proof clip. Gunfire flashes, tracers, and impacts
## are handled by the `GunfireVfx` scene; the ammo readout remains a lightweight stand-in.

## Autoplay timeline: [seconds, call, argument].
const SCRIPT_STEPS: Array = [
	[0.5, "tap", &"fire"], [0.9, "tap", &"fire"], [1.3, "tap", &"fire"], [1.7, "tap", &"fire"],
	[2.2, "tap", &"reload"], [3.5, "mode", &"rifle"],
	[4.0, "press", &"fire"], [5.6, "release", &"fire"],
	[6.0, "tap", &"reload"], [8.0, "press", &"fire"], [8.6, "release", &"fire"],
	[9.2, "quit", &""],
]

var _autoplay: bool = "--autoplay" in OS.get_cmdline_user_args()
var _time: float = 0.0
var _step: int = 0
var _tapped: StringName = &""
var _mode: StringName = &""

@onready var _gun: Node3D = $Player/Camera/MultiF
@onready var _readout: Label = %Readout


func _ready() -> void:
	Events.weapon_mode_changed.connect(_on_mode_changed)
	Events.ammo_changed.connect(_on_ammo_changed)


func _unhandled_input(event: InputEvent) -> void:
	# mode switching proper (delay, transform) is its own task
	if event.is_action_pressed(&"mode_pistol"):
		_gun.call(&"set_mode", &"pistol")
	elif event.is_action_pressed(&"mode_rifle"):
		_gun.call(&"set_mode", &"rifle")


func _physics_process(delta: float) -> void:
	if not _autoplay:
		return
	_time += delta
	if _tapped != &"":
		Input.action_release(_tapped)
		_tapped = &""
	if _step >= SCRIPT_STEPS.size() or _time < SCRIPT_STEPS[_step][0]:
		return
	var what: String = SCRIPT_STEPS[_step][1]
	var arg: StringName = SCRIPT_STEPS[_step][2]
	_step += 1
	match what:
		"tap":
			Input.action_press(arg)
			_tapped = arg
		"press":
			Input.action_press(arg)
		"release":
			Input.action_release(arg)
		"mode":
			_gun.call(&"set_mode", arg)
		"quit":
			get_tree().quit()


func _on_mode_changed(mode: StringName) -> void:
	_mode = mode


func _on_ammo_changed(mode: StringName, in_mag: int, reserve: int) -> void:
	_readout.text = "%s\n%d / %s" % [String(mode).to_upper(), in_mag,
			"INF" if reserve < 0 else str(reserve)]
