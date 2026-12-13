extends Node3D
## #1953 proof capture only: test arena + HUD + a real Jackal Claw, then the Codex.
## The shot camera's x picks the state: under 5 the introduction, 5..15 the Codex on a met enemy,
## 15 and over the Codex on a locked one.

const CodexScreenScene := preload("res://ui/codex/codex_screen.tscn")
const SAVE := "user://codex_proof.cfg"

var _screen: CodexScreen


func _ready() -> void:
	# ScreenshotRig is pausable by default; keep it ticking while the card pauses the tree.
	get_parent().process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Never the player's own save.
	DirAccess.remove_absolute(SAVE)
	EnemyCodex.save_path = SAVE
	EnemyCodex.load_from_disk()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.global_position.x < 5.0:
		return
	if _screen == null:
		var intro: EnemyIntro = $Hud/EnemyIntro as EnemyIntro
		intro.close()
		intro.process_mode = Node.PROCESS_MODE_DISABLED
		($Hud as CanvasLayer).visible = false
		_screen = CodexScreenScene.instantiate() as CodexScreen
		add_child(_screen)
		_screen.open()
	_screen.select(&"jackal_claw" if camera.global_position.x < 15.0 else &"brute")
