extends Node
## Dev only: real pistol headshots under the real HUD, so the Rage bar fills from the damage dealt.
## `-- --autoplay` (or the screenshot rig) fires the shots; by hand, just shoot the dummy's head.

const SHOTS := 8
const FIRST_FRAME := 5
const FRAMES_BETWEEN := 30

var _scripted: bool = false
var _frame: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--autoplay" or arg.begins_with("--spec="):
			_scripted = true


func _physics_process(_delta: float) -> void:
	if not _scripted:
		return
	var since: int = _frame - FIRST_FRAME
	_frame += 1
	if since < 0 or since >= SHOTS * FRAMES_BETWEEN:
		return
	match since % FRAMES_BETWEEN:
		0:
			Input.action_press(&"fire")
		1:
			Input.action_release(&"fire")
