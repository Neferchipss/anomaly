class_name MouseOwner
extends Node
## The one owner of the mouse (#2257). A screen that needs the pointer calls `hold(self)` when it
## opens and `release(self)` when it closes; it never saves or restores `Input.mouse_mode` itself.
## While anything holds, the pointer is shown. When the last one lets go, the mouse is captured again
## if a player is in the tree. A holder that is freed or leaves the tree lets go by itself.
## A film calls `blank(self)` (#2357): while it is in the tree there is no pointer, whatever holds.
##
## The same node draws our pointer (`PointerArt`) and keeps the menus right for keyboard and pad:
## WASD walk the menu, focus is never lost, and the highlight follows the mouse or the keys, whichever
## moved last. It lives under the `Splash` autoload (no autoload of its own: `lane:core`).

const PointerArt := preload("res://ui/mouse/pointer_art.gd")
const WASD: Dictionary[StringName, StringName] = {
	&"move_forward": &"ui_up", &"move_back": &"ui_down",
	&"move_left": &"ui_left", &"move_right": &"ui_right",
}
const NAV: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next",
	&"ui_focus_prev", &"move_forward", &"move_back", &"move_left", &"move_right"]
const HISTORY := 24
## Frames with no usable focus before it is put back: a screen gets to take focus itself first.
const LOST_FRAMES := 2

static var _shared: MouseOwner

var _holders: Array[Node] = []
## [film, whether the pointer stays hidden after it until the mouse moves].
var _blankers: Array[Array] = []
var _until_moved: bool = false
var _mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _mouse_driving: bool = true
var _history: Array[Control] = []
var _lost: int = 0
var _pointer_px: int = 0


static func shared() -> MouseOwner:
	if not is_instance_valid(_shared):
		_shared = new()
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_shared)
	return _shared


## Called once by the `Splash` autoload, so the owner is there from the first frame.
static func install(parent: Node) -> void:
	if not is_instance_valid(_shared):
		_shared = new()
		parent.add_child(_shared)


static func hold(screen: Node) -> void:
	var owner_node: MouseOwner = shared()
	owner_node._holders.erase(screen)
	owner_node._holders.append(screen)
	# A screen opening after a film has something to click.
	owner_node._until_moved = false
	owner_node.apply()


## No pointer while `film` is in the tree. `until_moved`: nor after it, until the mouse moves (the credits roll).
static func blank(film: Node, until_moved: bool = false) -> void:
	var owner_node: MouseOwner = shared()
	owner_node._blankers.append([film, until_moved])
	owner_node.apply()


## `leaving`: the level under the screen is going away, so the mouse is not captured again.
static func release(screen: Node, leaving: bool = false) -> void:
	var owner_node: MouseOwner = shared()
	owner_node._holders.erase(screen)
	owner_node.apply(leaving)


## Puts the mouse back the way the open screens want it (after something else changed it).
static func refresh() -> void:
	shared().apply()


## What the owner last asked for (headless runs cannot read it back from `Input`).
static func mode() -> Input.MouseMode:
	return shared()._mode


func _init() -> void:
	name = "MouseOwner"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var window: Window = get_tree().root
	window.window_input.connect(_on_window_input)
	window.size_changed.connect(_fit_pointer)
	window.gui_focus_changed.connect(_on_focus_changed)
	_fit_pointer()


func apply(leaving: bool = false) -> void:
	_prune()
	var wanted: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
	if _holders.is_empty() and not leaving and _player_present():
		wanted = Input.MOUSE_MODE_CAPTURED
	if not _blankers.is_empty() or (_until_moved and wanted == Input.MOUSE_MODE_VISIBLE):
		wanted = Input.MOUSE_MODE_HIDDEN
	_mode = wanted
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


func _notification(what: int) -> void:
	# Alt+Tab: Windows lets the pointer go, so ask for it again.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_inside_tree():
		if not _holders.is_empty() or _mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			apply()


func _process(_delta: float) -> void:
	if _holders.is_empty() and _blankers.is_empty():
		return
	# Also puts back the mode after a card that restored the one it found, or a player spawned under a menu.
	apply()
	if _holders.is_empty():
		return
	_keep_focus()
	_fit_cursor_shape()


## WASD walk the menus like the arrows. Only what no screen took for itself reaches this.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or _holders.is_empty():
		return
	for action: StringName in WASD:
		if InputMap.has_action(action) and key.is_action(action) and not key.is_action(WASD[action]):
			var step := InputEventAction.new()
			step.action = WASD[action]
			step.pressed = key.pressed
			Input.parse_input_event(step)
			get_viewport().set_input_as_handled()
			return


func _on_window_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	var moved: bool = (motion != null and not motion.relative.is_zero_approx()) or event is InputEventMouseButton
	if moved:
		_prune() # a film just freed sets `_until_moved` here, not a frame later
		if _until_moved:
			_until_moved = false
			apply()
	if _holders.is_empty():
		return
	if moved:
		_mouse_driving = true
		if motion != null:
			_follow_hover.call_deferred()
		return
	if not _mouse_driving or not event.is_pressed():
		return
	for action: StringName in NAV:
		if InputMap.has_action(action) and event.is_action(action):
			_mouse_driving = false
			# The pointer resting on a button must not leave a second highlight behind.
			get_tree().root.notify_mouse_exited.call_deferred()
			return


## The highlight goes where the mouse is moved.
func _follow_hover() -> void:
	if _holders.is_empty() or not _mouse_driving:
		return
	var control: Control = _clickable(get_tree().root.gui_get_hovered_control())
	if control == null or control.has_focus() or not _usable(control) or _disabled(control) \
			or not _holders.back().is_ancestor_of(control) or _clipped(control):
		return
	control.grab_focus()


func _keep_focus() -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null and _usable(focus):
		_lost = 0
		return
	_lost += 1
	if _lost < LOST_FRAMES:
		return
	_lost = 0
	var top: Node = _holders.back()
	for i: int in range(_history.size() - 1, -1, -1):
		var past: Control = _history[i] if is_instance_valid(_history[i]) else null
		if past != null and top.is_ancestor_of(past) and _usable(past) and not _disabled(past):
			past.grab_focus()
			return
	for node: Node in top.find_children("*", "Control", true, false):
		var control := node as Control
		if _clickable(control) == control and _usable(control) and not _disabled(control):
			control.grab_focus()
			return


func _on_focus_changed(control: Control) -> void:
	_history.erase(control)
	_history.append(control)
	if _history.size() > HISTORY:
		_history.remove_at(0)


func _fit_cursor_shape() -> void:
	var control: Control = _clickable(get_tree().root.gui_get_hovered_control())
	if control == null:
		return
	var shape := Control.CURSOR_ARROW if _disabled(control) else Control.CURSOR_POINTING_HAND
	if control.mouse_default_cursor_shape != shape:
		control.mouse_default_cursor_shape = shape
		get_tree().root.update_mouse_cursor_state()


func _fit_pointer() -> void:
	var px: int = PointerArt.size_for(get_tree().root.size.y)
	if px == _pointer_px or DisplayServer.get_name() == "headless":
		return
	_pointer_px = px
	PointerArt.install(px)


func _prune() -> void:
	for i: int in range(_holders.size() - 1, -1, -1):
		var held: Node = _holders[i] if is_instance_valid(_holders[i]) else null
		if held == null or not held.is_inside_tree() or held.is_queued_for_deletion():
			_holders.remove_at(i)
	for i: int in range(_blankers.size() - 1, -1, -1):
		var film: Node = _blankers[i][0] if is_instance_valid(_blankers[i][0]) else null
		if film == null or not film.is_inside_tree() or film.is_queued_for_deletion():
			_until_moved = _until_moved or bool(_blankers[i][1])
			_blankers.remove_at(i)


func _player_present() -> bool:
	if not is_inside_tree():
		return false
	var player: Node = get_tree().get_first_node_in_group(&"player")
	return player != null and not player.is_queued_for_deletion()


static func _clickable(control: Control) -> Control:
	var node: Node = control
	while node is Control:
		if node is BaseButton or node is Slider:
			return node as Control
		node = node.get_parent()
	return null


static func _usable(control: Control) -> bool:
	return control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE


static func _disabled(control: Control) -> bool:
	return control is BaseButton and (control as BaseButton).disabled


## Half out of a scrolling list: taking focus would scroll it away from under the pointer.
static func _clipped(control: Control) -> bool:
	var node: Node = control.get_parent()
	while node != null:
		if node is ScrollContainer and (node as ScrollContainer).follow_focus:
			return not (node as Control).get_global_rect().encloses(control.get_global_rect())
		node = node.get_parent()
	return false
