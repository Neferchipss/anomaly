extends RefCounted
## Walls a live demo off from the game. The demo's player is the real one, so it talks to the same
## autoloads: while a demo runs, every `Events` listener from outside it is parked, the skill picks
## are swapped for the demo's, the level's physics is frozen and SFX are muted. `end()` puts it all
## back. Nothing is saved: `Skills`, `Ledger` and `Progress` never hear the demo.

const HurtboxScript := preload("res://combat/hurtbox.gd")
## Only the skill screens use these, and no demo emits them: they stay connected.
const KEPT_SIGNALS: Array[StringName] = [
	&"skills_changed", &"skill_points_changed", &"skills_open_changed", &"skill_point_awarded",
]
const MUTED_BUSES: Array[StringName] = [&"SFX", &"Ambience"]

var active: bool = false

var _tree: SceneTree
var _parked: Array[Dictionary] = []
var _owned: Dictionary = {}
var _refund_left: float = 0.0
var _mute: Dictionary = {}
var _mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _froze_space: RID


func begin(tree: SceneTree) -> void:
	if active:
		return
	active = true
	_tree = tree
	# These connect to the bus on first use: that must happen outside the sandbox.
	Progress.shared()
	Settings.shared()
	for info: Dictionary in _bus_signals():
		var sig: StringName = info["name"]
		for conn: Dictionary in Events.get_signal_connection_list(sig):
			_parked.append({"signal": sig, "callable": conn["callable"], "flags": conn["flags"]})
			Events.disconnect(sig, conn["callable"])
	_owned = (Skills.get(&"_owned") as Dictionary).duplicate()
	_refund_left = SatchelRefundLimit._left_s
	_mouse_mode = Input.mouse_mode
	AudioBuses.ensure_loaded()
	for bus: StringName in MUTED_BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		if index >= 0:
			_mute[bus] = AudioServer.is_bus_mute(index)
			AudioServer.set_bus_mute(index, true)
	# A paused tree stops the physics server, so the demo would never see its own floor. Run it
	# with the paused level's space frozen.
	if tree.paused:
		_froze_space = tree.root.world_3d.space
		PhysicsServer3D.space_set_active(_froze_space, false)
		PhysicsServer3D.set_active(true)


## Swaps the picks the demo's player sees. Never saved.
func set_skills(ids: Array) -> void:
	var picks: Dictionary = {}
	for id: Variant in ids:
		picks[StringName(id)] = true
	Skills.set(&"_owned", picks)


## Lets go of every action the demo may be holding.
static func release_actions() -> void:
	for action: StringName in InputMap.get_actions():
		if not String(action).begins_with("ui_") and action != &"pause":
			Input.action_release(action)


func end() -> void:
	if not active:
		return
	active = false
	release_actions()
	# whatever the demo connected goes, then the game's listeners come back in order
	for info: Dictionary in _bus_signals():
		var sig: StringName = info["name"]
		for conn: Dictionary in Events.get_signal_connection_list(sig):
			Events.disconnect(sig, conn["callable"])
	for entry: Dictionary in _parked:
		var callable: Callable = entry["callable"]
		if callable.is_valid() and not Events.is_connected(entry["signal"], callable):
			Events.connect(entry["signal"], callable, entry["flags"])
	_parked.clear()
	Skills.set(&"_owned", _owned)
	SatchelRefundLimit._left_s = _refund_left
	HurtboxScript.reset_time_scale()
	for bus: StringName in _mute:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), _mute[bus])
	_mute.clear()
	Input.mouse_mode = _mouse_mode
	if _froze_space.is_valid():
		PhysicsServer3D.space_set_active(_froze_space, true)
		PhysicsServer3D.set_active(not _tree.paused)
		_froze_space = RID()


## The bus's own signals (not `Node`'s), minus the ones that stay connected.
func _bus_signals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for info: Dictionary in (Events.get_script() as Script).get_script_signal_list():
		if not KEPT_SIGNALS.has(StringName(info["name"])):
			out.append(info)
	return out
