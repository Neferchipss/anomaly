class_name ItemObtainedScreen
extends CanvasLayer
## Full-screen "ITEM OBTAINED" card (#1957): the first time the player gets the grapple, Volley gun,
## satchel or Rage, the game pauses on the item's name, a looping live demo (`DemoPlayer`), a line of
## text and the buttons for the device in use. Any key closes it after `CLOSE_AFTER_S`. Once per item
## per save (`Progress.tools_shown`). It waits its turn: never during a death, another card or a parry
## tell. Child of the HUD, where it takes over from `ToolGetCard` for these items. Skills bought with
## points are not shown here.

const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const InputDeviceScript := preload("res://ui/hud/input_device.gd")
const ProgressScript := preload("res://player/progress.gd")

signal opened()
signal closed()

const GROUP := &"item_screen"
const ITEMS: Array[StringName] = [&"grapple", &"volley", &"satchel", &"rage"]
const CLOSE_AFTER_S := 0.5
## Nothing may be in the way for this long before the screen comes up.
const CLEAR_S := 0.3
const TRIGGER_DOWN := 0.5
const TRIGGER_UP := 0.25
const DESIGN_SIZE := Vector2(1280.0, 720.0)

## Replaceable for tests; defaults to the shared save.
var progress: ProgressScript

var _queue: Array[StringName] = []
var _item: StringName = &""
var _clear_s: float = 0.0
var _open_s: float = 0.0
var _armed: String = ""
var _triggers_down: Dictionary = {} # JoyAxis -> true
var _gamepad: bool = false
var _dead: bool = false

@onready var _root: Control = %Root
@onready var _demo: DemoPlayer = %Demo
@onready var _name_label: Label = %NameLabel
@onready var _text_label: Label = %TextLabel
@onready var _keys_label: Label = %KeysLabel
@onready var _hint_label: Label = %HintLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	_root.visible = false
	Events.tool_unlocked.connect(_on_tool_unlocked)
	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(_on_player_respawned)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _exit_tree() -> void:
	close()


func _process(delta: float) -> void:
	step(delta)


## Advances the screen's timers; `_process` calls it, tests call it directly.
func step(delta: float) -> void:
	if is_open():
		_open_s += delta
		_hint_label.visible = _open_s >= CLOSE_AFTER_S
		return
	if _queue.is_empty():
		return
	if is_blocked():
		_clear_s = 0.0
		return
	_clear_s += delta
	if _clear_s >= CLEAR_S:
		_open(_queue.pop_front())


func is_open() -> bool:
	return _item != &""


func current_item() -> StringName:
	return _item


func pending() -> Array[StringName]:
	return _queue.duplicate()


func name_text() -> String:
	return _name_label.text


func keys_text() -> String:
	return _keys_label.text


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	if is_open():
		_refresh_keys()


## True while something else has the player's attention.
func is_blocked() -> bool:
	var tree: SceneTree = get_tree()
	if tree.paused or _dead:
		return true
	for group: StringName in [&"death_screen", &"end_card"]:
		for screen: Node in tree.get_nodes_in_group(group):
			if screen.has_method(&"is_open") and bool(screen.call(&"is_open")):
				return true
	var boss_card: Node = get_parent().get_node_or_null(^"Root/BossTitleCard")
	if boss_card != null and bool(boss_card.call(&"is_showing")):
		return true
	return _parry_tell_up(tree)


func close() -> void:
	if not is_open():
		return
	_demo.stop()
	_item = &""
	_clear_s = 0.0
	_root.visible = false
	get_tree().paused = false
	closed.emit()


func _parry_tell_up(tree: SceneTree) -> bool:
	if tree.get_first_node_in_group(ParryableAttack.GROUP) != null:
		return true
	# A Jackal Claw has no `ParryableAttack` node: it answers for its own swipes.
	for claw: Node in tree.get_nodes_in_group(&"jackal_claw"):
		if claw.has_method(&"is_parryable") and bool(claw.call(&"is_parryable")):
			return true
	return false


func _on_tool_unlocked(tool: StringName) -> void:
	if not ITEMS.has(tool) or _queue.has(tool) or _item == tool:
		return
	if not _save().has_shown_tool(tool):
		_queue.append(tool)
		_clear_s = 0.0


func _on_player_died() -> void:
	_dead = true


func _on_player_respawned() -> void:
	_dead = false


func _save() -> ProgressScript:
	return progress if progress != null else ProgressScript.shared()


func _open(item: StringName) -> void:
	_save().mark_tool_shown(item)
	_item = item
	_open_s = 0.0
	_armed = ""
	_triggers_down.clear()
	var device: Node = get_tree().get_first_node_in_group(InputDeviceScript.GROUP)
	if device != null:
		_gamepad = device.get(&"using_gamepad")
	var entry: Dictionary = Catalog.entry(item)
	_name_label.text = String(entry["title"]).to_upper()
	_text_label.text = entry["text"]
	_refresh_keys()
	_hint_label.visible = false
	# Paused first: the demo then freezes the level's physics and runs its own.
	get_tree().paused = true
	_root.visible = true
	_demo.play(item)
	UiSfx.play(&"pause_open")
	opened.emit()


func _refresh_keys() -> void:
	var parts: PackedStringArray = []
	for key: Array in Catalog.entry(_item)["keys"]:
		parts.append("[%s] %s" % [InputGlyphsScript.get_action_label(key[0], _gamepad), key[1]])
	_keys_label.text = "   ".join(parts)


## Every press is swallowed. A key or button pressed after `CLOSE_AFTER_S` closes the screen when it
## is let go, so it never reaches the game as a jump or a shot.
func _input(event: InputEvent) -> void:
	if not is_open():
		return
	get_viewport().set_input_as_handled()
	var id: String = ""
	var down: bool = false
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.echo:
			return
		_use_device(false)
		id = "key %d %d" % [key.keycode, key.physical_keycode]
		down = key.pressed
	elif event is InputEventMouseButton:
		_use_device(false)
		id = "mouse %d" % (event as InputEventMouseButton).button_index
		down = event.is_pressed()
	elif event is InputEventJoypadButton:
		_use_device(true)
		id = "pad %d" % (event as InputEventJoypadButton).button_index
		down = event.is_pressed()
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if absf(motion.axis_value) >= TRIGGER_DOWN:
			_use_device(true)
		if motion.axis != JOY_AXIS_TRIGGER_LEFT and motion.axis != JOY_AXIS_TRIGGER_RIGHT:
			return
		id = "trigger %d" % motion.axis
		if motion.axis_value >= TRIGGER_DOWN and not _triggers_down.has(motion.axis):
			_triggers_down[motion.axis] = true
			down = true
		elif motion.axis_value <= TRIGGER_UP and _triggers_down.has(motion.axis):
			_triggers_down.erase(motion.axis)
		else:
			return
	else:
		return
	if down:
		if _open_s >= CLOSE_AFTER_S:
			_armed = id
	elif id == _armed:
		close()


func _use_device(gamepad: bool) -> void:
	if gamepad != _gamepad:
		set_gamepad(gamepad)


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
