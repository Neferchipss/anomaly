class_name SkillTerminal
extends Node3D
## D-003 / D-005 skill terminal: walk up, see "[R] UPGRADES", press it, and the Upgrades tree opens.
## The same tree and the same gate as the pause menu's Upgrades entry (`Skills.is_open()`: closed in an
## arena fight and in the boss fight), so nothing shows or happens while a fight is on.
## The look (body, screen, light) is the level's own child nodes; this node only adds the behaviour.
## Uses the `interact` action (E / pad X) and the InteractGate, so the press does not also grapple or reload.

signal opened()
signal closed()

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const UPGRADES_SCENE_PATH := "res://ui/skills/upgrades_screen.tscn"
const PLAYER_GROUP := &"player"
const GROUP := &"skill_terminal"

## The action that opens the tree (an existing one; see the header).
@export var action: StringName = &"interact"
## The prompt shows, and the button works, within this many metres of the terminal.
@export var use_radius_m: float = 3.2
## Height of the prompt above the terminal's origin.
@export var prompt_height_m: float = 2.7

## The `Skills` to read and change; null = the autoload. Tests set their own.
var skills: Node
var upgrades_scene_path: String = UPGRADES_SCENE_PATH

var _prompt: Label3D
var _screen: Node
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _gamepad: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_prompt = get_node_or_null("Prompt") as Label3D
	if _prompt == null:
		_prompt = Label3D.new()
		_prompt.name = "Prompt"
		add_child(_prompt)
	_prompt.position = Vector3(0.0, prompt_height_m, 0.0)
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.fixed_size = false
	_prompt.pixel_size = 0.006
	_prompt.font_size = 64
	_prompt.outline_size = 14
	_prompt.modulate = Color(0.96, 0.93, 0.87, 1.0)
	_prompt.outline_modulate = Color(0.08, 0.06, 0.07, 1.0)
	_prompt.visible = false
	if is_inside_tree():
		InputGlyphsScript.watch(self, _refresh_text)
	_refresh_text()


func _exit_tree() -> void:
	InteractGate.unregister_prompt(self)
	if is_instance_valid(_screen):
		_release()


func _process(_delta: float) -> void:
	var usable: bool = can_use()
	_prompt.visible = usable
	if usable:
		InteractGate.register_prompt(self)
	else:
		InteractGate.unregister_prompt(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(action) and can_use():
		get_viewport().set_input_as_handled()
		use()


## True when the player stands in reach and the tree is allowed to open.
func can_use() -> bool:
	return not is_open() and _tree_allowed() and player_near()


func is_open() -> bool:
	return is_instance_valid(_screen)


func player_near() -> bool:
	if not is_inside_tree():
		return false
	var player := get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	return player != null and player.global_position.distance_to(global_position) <= use_radius_m


## The prompt text, e.g. "R  UPGRADES".
func prompt_text() -> String:
	return "%s  UPGRADES" % InputGlyphsScript.get_action_label(action, _gamepad)


## Opens the Upgrades screen if allowed; returns it, or null when not.
func use() -> Node:
	if not can_use() or not ResourceLoader.exists(upgrades_scene_path):
		return null
	var packed := load(upgrades_scene_path) as PackedScene
	if packed == null:
		return null
	var screen: Node = packed.instantiate()
	if skills != null:
		screen.set("skills", skills)
	_screen = screen
	add_child(screen)
	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	if screen.has_signal(&"closed"):
		screen.connect(&"closed", _on_screen_closed)
	if screen.has_method(&"open"):
		screen.call(&"open")
	_prompt.visible = false
	opened.emit()
	return screen


func _tree_allowed() -> bool:
	var gate: Node = skills if skills != null else get_node_or_null("/root/Skills")
	if gate == null or not gate.has_method(&"is_open") or not bool(gate.call(&"is_open")):
		return false
	# Not over the pause menu or the end-of-level card (they pause the tree themselves).
	return not get_tree().paused


func _on_screen_closed() -> void:
	_release()
	closed.emit()


func _release() -> void:
	var screen: Node = _screen
	_screen = null
	if is_inside_tree():
		get_tree().paused = false
		Input.mouse_mode = _previous_mouse_mode
	if is_instance_valid(screen):
		screen.queue_free()


func _refresh_text() -> void:
	if _prompt == null:
		return
	_gamepad = InputGlyphsScript.using_gamepad(get_tree()) if is_inside_tree() else false
	_prompt.text = prompt_text()
