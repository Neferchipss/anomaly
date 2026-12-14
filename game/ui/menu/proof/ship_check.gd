extends Node
## #2236 final ship check: opens every screen in a real window of one size, saves a PNG of each and
## prints the buttons a d-pad cannot reach from the default focus. Saves and progress are its own files.
## Run: godot --path game res://ui/menu/proof/ship_check.tscn -- --size=1920x1080

const SCREENS: Array[String] = [
	"title", "new_game_warning", "level_select", "loading", "options_0", "options_1", "options_2",
	"options_3", "options_4", "credits", "codex", "tutorials", "pause", "skill_tree", "death",
	"level_clear", "demo_finished",
]
const SkillsScript := preload("res://autoload/skills.gd")
const SaveSlotsScript := preload("res://autoload/save_slots.gd")

var _size := Vector2i(1280, 720)
var _extras: Array[Node] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(240.0, true, false, true).timeout.connect(get_tree().quit.bind(1))
	var only: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var parts: PackedStringArray = arg.trim_prefix("--size=").split("x")
			_size = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	Engine.max_fps = 30
	var window: Window = get_window()
	window.mode = Window.MODE_WINDOWED
	window.borderless = true
	window.position = Vector2i.ZERO
	window.size = _size
	_run.call_deferred(only)


func _run(only: PackedStringArray) -> void:
	await _frames(10)
	print("SHIP window=", get_window().size, " view=", get_viewport().get_visible_rect().size)
	var out: String = ProjectSettings.globalize_path("res://proof_out/ship/%dx%d" % [_size.x, _size.y])
	DirAccess.make_dir_recursive_absolute(out)
	for screen_name: String in SCREENS:
		if not only.is_empty() and not only.has(screen_name):
			continue
		var screen: Node = await _make(screen_name)
		await get_tree().create_timer(1.2, true, false, true).timeout
		if screen_name.begins_with("title") or screen_name == "new_game_warning" or screen_name == "level_select":
			await get_tree().create_timer(1.5, true, false, true).timeout
		_reach(screen_name, screen)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(screen_name + ".png"))
		get_tree().paused = false
		screen.queue_free()
		for node: Node in _extras:
			node.queue_free()
		_extras.clear()
		await _frames(4)
	get_tree().quit()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _make_skills() -> Node:
	var path := "user://skills_ship_check.cfg"
	DirAccess.remove_absolute(path)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", path)
	add_child(skills)
	skills.call(&"award", &"test", 3)
	_extras.append(skills)
	return skills


func _make(screen_name: String) -> Node:
	match screen_name:
		"title", "new_game_warning", "level_select":
			var menu: Node = _scene("res://ui/menu/main_menu.tscn")
			var slots: Node = SaveSlotsScript.new()
			slots.set(&"dir", "user://saves_ship_check")
			add_child(slots)
			_extras.append(slots)
			DirAccess.make_dir_recursive_absolute("user://saves_ship_check")
			if screen_name == "new_game_warning":
				var file := FileAccess.open("user://saves_ship_check/auto.cfg", FileAccess.WRITE)
				file.store_string("[meta]\nlevel_path=\"res://levels/level1/level_1.tscn\"\n")
				file.close()
			menu.set(&"save_slots", slots)
			menu.set(&"progress", Progress.new("user://progress_ship_check.cfg"))
			add_child(menu)
			await _frames(3)
			if screen_name == "level_select":
				menu.call(&"open_levels")
			elif screen_name == "new_game_warning":
				print("SHIP has_save=", slots.call(&"has_any_save"))
				menu.call(&"ask_new_game")
			return menu
		"loading":
			var cover: Node = _scene("res://ui/loading/loading_screen.tscn")
			add_child(cover)
			await _frames(3)
			var loader: Node = get_node(^"/root/SceneLoader")
			cover.call(&"show_level", loader.get_script().call(&"level_title", "res://levels/level2/level_2.tscn"))
			return cover
		"credits", "codex", "tutorials":
			var path: String = {"credits": "res://ui/menu/credits_screen.tscn", "codex": "res://ui/codex/codex_screen.tscn",
					"tutorials": "res://ui/tutorials/tutorials_screen.tscn"}[screen_name]
			var page: Node = _scene(path)
			add_child(page)
			await _frames(3)
			page.call(&"open")
			return page
		"pause":
			var pause: Node = _scene("res://ui/pause/pause_menu.tscn")
			add_child(pause)
			await _frames(3)
			pause.call(&"pause")
			return pause
		"skill_tree":
			var upgrades: Node = _scene("res://ui/skills/upgrades_screen.tscn")
			upgrades.set(&"skills", _make_skills())
			add_child(upgrades)
			await _frames(3)
			upgrades.call(&"open")
			return upgrades
		"death":
			var death: Node = _scene("res://ui/death/death_screen.tscn")
			add_child(death)
			await _frames(3)
			death.call(&"open")
			return death
		"level_clear":
			var clear: Node = _scene("res://ui/level_clear/level_clear_screen.tscn")
			clear.set(&"allow_scene_change", false)
			add_child(clear)
			await _frames(3)
			clear.call(&"open", &"level_1", 95.0)
			clear.call(&"skip_strip")
			return clear
		"demo_finished":
			# The words the closing cinematic puts up, without the 3D shot behind them.
			var words: Node = (load("res://levels/cinematics/closing_cinematic.gd") as GDScript).new()
			words.set_process(false)
			words.call(&"_build_words", "This run 6:12   ·   Total 24:40   ·   +2 skill points")
			for label: Node in words.find_children("*", "Label", true, false):
				(label as Label).modulate.a = 1.0
			add_child(words)
			words.set_process(false)
			return words
	var options: Node = _scene("res://ui/options/options_menu.tscn")
	add_child(options)
	await _frames(3)
	options.call(&"open", int(screen_name.get_slice("_", 1)))
	return options


func _scene(path: String) -> Node:
	return (load(path) as PackedScene).instantiate()


## Walks the focus neighbours from the focused control, as a d-pad does.
func _reach(screen_name: String, screen: Node) -> void:
	var buttons: Array[Node] = screen.find_children("*", "BaseButton", true, false)
	var start: Control = get_viewport().gui_get_focus_owner()
	if start == null:
		if not buttons.is_empty():
			print("SHIP ", screen_name, ": no focus")
		return
	var seen: Array[Control] = [start]
	var i: int = 0
	while i < seen.size():
		for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var next: Control = seen[i].find_valid_focus_neighbor(side)
			if next != null and not seen.has(next):
				seen.append(next)
		i += 1
	for node: Node in buttons:
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.disabled and button.focus_mode != Control.FOCUS_NONE \
				and not seen.has(button):
			print("SHIP ", screen_name, ": not reached ", screen.get_path_to(button), " '",
					(button as Button).text if button is Button else "", "'")
