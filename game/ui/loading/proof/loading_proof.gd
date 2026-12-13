extends Node
## #1951 proof: the real splash over the real menu, then a real load of Level 2 from it, with PNGs
## of the splash and of the loading screen near its start and near its end.
## Run windowed: godot --path game --rendering-driver vulkan res://ui/loading/proof/loading_proof.tscn

const OUT_DIR := "res://proof_out"
const MENU := "res://ui/menu/main_menu.tscn"
const LEVEL := "res://levels/level2/level_2.tscn"
const SAVE := "user://progress_proof_1951.cfg"
## Quits even if the load never finishes, so a capture run cannot hang.
const TIMEOUT_SEC := 90.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A save with Levels 1 and 2 done: every tool tip can show, and the player's save is not touched.
	Progress._shared = Progress.new(SAVE)
	for id: StringName in [&"level_1", &"level_2"]:
		Progress._shared.call(&"_on_level_completed", id, 60.0)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	get_tree().create_timer(TIMEOUT_SEC, true, false, true).timeout.connect(get_tree().quit.bind(1))
	_run.call_deferred()


func _run() -> void:
	var tree: SceneTree = get_tree()
	# The menu becomes the current scene, so the level swap frees it and leaves this node alive.
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	tree.root.add_child(menu)
	tree.current_scene = menu
	var splash: Node = tree.root.get_node(^"Splash").call(&"maybe_show", MENU)
	await _wait(1.0)
	await _save("task-1951-0-splash")
	await splash.finished
	await _wait(0.5)
	var loader: Node = tree.root.get_node(^"SceneLoader")
	menu.call(&"launch_scene", LEVEL)
	await _wait(0.7)
	await _save("task-1951-1-loading")
	var panel: Node = loader.get(&"panel")
	if panel != null:
		panel.call(&"next_tip")
	await _wait(1.3)
	await _save("task-1951-2-loading-next-tip")
	if loader.call(&"is_loading"):
		await loader.finished
	tree.quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = ProjectSettings.globalize_path(OUT_DIR).path_join(label + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("PROOF saved ", path)
