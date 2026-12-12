extends Node3D
## Dev only (#1073): a stand-in for Level 1 (the root is named `level_1`) with the real Player and HUD.
## Early frames are the Dry Cistern (Rage dark, no bar); at UNLOCK_FRAME the Windmill Basin locks and
## pistol headshots fill the bar. The screenshot rig's `--spec=` starts it; by hand, use `-- --autoplay`.

const UNLOCK_FRAME := 60
const FIRST_SHOT := 70
const SHOTS := 4
const FRAMES_BETWEEN := 15

var _scripted: bool = false
var _frame: int = 0


func _enter_tree() -> void:
	# the rig adds this scene under itself and stays the current scene; Rage reads that scene's name when
	# the Player is ready, so stand in for Level 1 by naming it
	var current: Node = get_tree().current_scene
	if current != self:
		current.name = &"level_1"
	# a first run: forget (in memory only, nothing is saved) that this machine finished Level 1
	Progress.shared()._best.erase(&"level_1")


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--autoplay" or arg.begins_with("--spec="):
			_scripted = true


func _physics_process(_delta: float) -> void:
	if not _scripted:
		return
	_frame += 1
	if _frame == 10:
		Events.arena_started.emit(&"l1_a1_dry_cistern")
	if _frame == UNLOCK_FRAME:
		Events.arena_started.emit(&"l1_a2_windmill_basin")
	var since: int = _frame - FIRST_SHOT
	if since < 0 or since >= SHOTS * FRAMES_BETWEEN:
		return
	match since % FRAMES_BETWEEN:
		0:
			Input.action_press(&"fire")
		1:
			Input.action_release(&"fire")
