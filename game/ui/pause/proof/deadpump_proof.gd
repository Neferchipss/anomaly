extends Node3D
## Proof capture only: an arena behind, and the shot camera's x (rounded) picks the screen on top:
## 0 pause, 1 death, 2 options, 3 options at the largest text, 4 tutorials, 5 Bad Ideas, 6 confirm.
## `demo_reset` marks nothing in the player's own saves: settings and tutorials use proof files.

const Arena := preload("res://levels/test/test_arena.tscn")
const Pause := preload("res://ui/pause/pause_menu.tscn")
const Death := preload("res://ui/death/death_screen.tscn")
const Options := preload("res://ui/options/options_menu.tscn")
const Tutorials := preload("res://ui/tutorials/tutorials_screen.tscn")
const BadIdeasPanelScript := preload("res://ui/bad_ideas/bad_ideas_panel.gd")
const BadIdeasScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const SettingsScript := preload("res://ui/options/settings.gd")

var _state: int = -1
var _screen: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == "ScreenshotRig":
		parent_node.process_mode = Node.PROCESS_MODE_ALWAYS
	SettingsScript.shared().path = "user://settings_proof.cfg"
	var arena: Node = Arena.instantiate()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or roundi(camera.global_position.x) == _state:
		return
	_state = roundi(camera.global_position.x)
	if _screen != null:
		_screen.free()
		_screen = null
	get_tree().paused = false
	_show.call_deferred(_state)


func _show(state: int) -> void:
	match state:
		0, 6:
			var pause: PauseMenu = Pause.instantiate()
			_add(pause)
			Events.weapon_mode_changed.emit(&"rifle")
			Events.ammo_changed.emit(&"pistol", 12, -1)
			Events.ammo_changed.emit(&"rifle", 25, 90)
			Events.ammo_changed.emit(&"volley", 4, 12)
			Events.satchels_changed.emit(2)
			pause.pause()
			if state == 6:
				pause.open_confirm(&"main_menu")
		1:
			var death: DeathScreen = Death.instantiate()
			_add(death)
			death.open()
		2, 3:
			var options: OptionsMenu = Options.instantiate()
			options.text_scale = 1.5 if state == 3 else 1.0
			_add(options)
			options.open(0)
		4:
			var tutorials: TutorialsScreen = Tutorials.instantiate()
			tutorials.seen_path = "user://tutorials_proof.cfg"
			_add(tutorials)
			tutorials.open()
		5:
			var ideas: Node = BadIdeasScript.new()
			ideas.set(&"save_path", "user://bad_ideas_proof.json")
			ideas.set(&"progress", Progress.new("user://bad_ideas_proof_progress.cfg"))
			add_child(ideas)
			for i: int in 3:
				ideas.call(&"on_contraband", &"level_1", StringName("c%d" % i))
			var panel: Control = BadIdeasPanelScript.new()
			panel.set(&"bad_ideas", ideas)
			var layer := CanvasLayer.new()
			layer.layer = 30
			_add(layer)
			layer.add_child(panel)
			panel.call(&"open", &"level_1", "Outskirts")
			var first: StringName = panel.call(&"listed_ids")[0]
			panel.call(&"toggle", first)


func _add(node: Node) -> void:
	_screen = node
	add_child(node)
