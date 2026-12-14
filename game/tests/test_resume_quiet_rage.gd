extends RefCounted
## #2349: a loaded save clears the Windmill Basin without starting it, and Rage then comes back quietly: no
## new-tool sound, while `Events.tool_unlocked` still fires. Getting Rage in play still plays the sound.

const PLAYER := "res://player/player.tscn"
const WorldSfx := preload("res://audio/sfx/world_sfx_director.gd")
const BASIN := &"l1_a2_windmill_basin"
const SOUND := &"sfx_pickup_tool_unlock"

var _failed: Array[String] = []
var _events: Array[StringName] = []
var _sounds: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rage_restored_by_a_cleared_basin_is_quiet() -> void:
	var rig: Dictionary = await _setup()
	var rage: Rage = rig["rage"]
	Events.arena_cleared.emit(BASIN)
	if not rage.is_unlocked():
		fail("clearing the Basin without a start should unlock Rage")
	if _events != [&"rage"]:
		fail("tool_unlocked must still fire for Rage, got %s" % [_events])
	if SOUND in _sounds:
		fail("a restored Rage must not play %s" % SOUND)
	if ToolUnlocks.restoring:
		fail("the quiet flag must be off again after the restore")
	await _done(rig)


func test_rage_given_in_play_plays_the_sound() -> void:
	var rig: Dictionary = await _setup()
	var rage: Rage = rig["rage"]
	Events.arena_started.emit(BASIN)
	if not rage.is_unlocked():
		fail("starting the Basin should unlock Rage")
	if _events != [&"rage"]:
		fail("tool_unlocked should fire for Rage, got %s" % [_events])
	if not SOUND in _sounds:
		fail("getting Rage in play should play %s" % SOUND)
	# leave the Basin so the next player's retry state is clean
	Events.arena_cleared.emit(BASIN)
	await _done(rig)


## The real player with Rage locked, and a world sound director of its own (the newest one is the one that plays).
func _setup() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var player: Node3D = (load(PLAYER) as PackedScene).instantiate()
	world.add_child(player)
	tree.root.add_child(world)
	var director: Node = WorldSfx.new()
	tree.root.add_child(director)
	await tree.process_frame
	var rage := player.get_node(^"Rage") as Rage
	rage.set_unlocked(false)
	_events.clear()
	_sounds.clear()
	# The real Skills would pay and save for this tool.
	var skills: Node = tree.root.get_node(^"Skills")
	Events.tool_unlocked.disconnect(Callable(skills, &"_on_tool_unlocked"))
	Events.tool_unlocked.connect(_on_tool_unlocked)
	director.connect(&"sound_played", _on_sound_played)
	return {"world": world, "director": director, "rage": rage}


func _done(rig: Dictionary) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Events.tool_unlocked.disconnect(_on_tool_unlocked)
	Events.tool_unlocked.connect(Callable(tree.root.get_node(^"Skills"), &"_on_tool_unlocked"))
	(rig["director"] as Node).free()
	(rig["world"] as Node).free()
	await tree.process_frame


func _on_tool_unlocked(tool: StringName) -> void:
	_events.append(tool)


func _on_sound_played(id: StringName, _player: Node) -> void:
	_sounds.append(id)
