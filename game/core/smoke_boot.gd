extends Node
## Release-build smoke test, run by `node game/tools/smoke_windows.mjs`:
##   DEADPUMP.exe -- --smoke   (the Tune autoload switches to this scene)
## Step 1 loads the title (the project's main scene) and lets it run; step 2 starts Level 1 and
## runs about 10 s of frames. Prints `SMOKE step ...` lines and quits. Never loaded in normal play.

const TITLE_SCENE := "res://ui/menu/main_menu.tscn"
const LEVEL_1_SCENE := "res://levels/level1/level_1.tscn"
const TITLE_SECONDS := 2.0
const LEVEL_SECONDS := 10.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if not await _step("title", TITLE_SCENE, TITLE_SECONDS):
		return
	if not await _step("level1", LEVEL_1_SCENE, LEVEL_SECONDS):
		return
	print("SMOKE done")
	get_tree().quit(0)


func _step(step_name: String, path: String, seconds: float) -> bool:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		printerr("SMOKE step %s FAIL: Failed to load %s" % [step_name, path])
		get_tree().quit(1)
		return false
	var scene: Node = packed.instantiate()
	get_tree().root.add_child(scene)
	await get_tree().create_timer(seconds).timeout
	print("SMOKE step %s ok" % step_name)
	scene.queue_free()
	await get_tree().process_frame
	return true
