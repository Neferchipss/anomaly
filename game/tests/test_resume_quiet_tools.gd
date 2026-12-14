extends RefCounted
## #2342: CONTINUE / LOAD GAME gives the saved tools back quietly. No hand (`ToolShow`) and no new-tool sound,
## while `Events.tool_unlocked` still fires. A pickup in play still shows the hand and plays the sound.

const PLAYER := "res://player/player.tscn"
const WorldSfx := preload("res://audio/sfx/world_sfx_director.gd")
const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const SOUND := &"sfx_pickup_tool_unlock"

var _failed: Array[String] = []
var _events: Array[StringName] = []
var _sounds: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_resumed_tools_come_back_without_the_hand_or_the_sound() -> void:
	var rig: Dictionary = await _setup()
	var unlocks: ToolUnlocks = rig["unlocks"]
	var slots: Node = SaveSlotsScript.new()
	slots.set(&"autosave_enabled", false)
	slots.call(&"apply_resume", rig["world"], {"level": "res://levels/level1/level_1.tscn", "arena": "t_a0",
			"checkpoint": {"health": 50.0, "tools": ["grapple", "satchel"]}})
	if not unlocks.is_unlocked(&"grapple") or not unlocks.is_unlocked(&"satchel"):
		fail("the resumed player should own the grapple and the satchel")
	if unlocks.is_unlocked(&"volley"):
		fail("the volley gun was not saved")
	if _events != [&"grapple", &"satchel"]:
		fail("tool_unlocked must still fire for each restored tool, got %s" % [_events])
	if rig["camera"].get_node_or_null(^"ToolShow") != null:
		fail("a restored tool must not be held up (ToolShow on the camera)")
	if SOUND in _sounds:
		fail("a restored tool must not play %s" % SOUND)

	# The next tool picked up in play is as loud as ever.
	unlocks.unlock(&"volley")
	if rig["camera"].get_node_or_null(^"ToolShow") == null or not SOUND in _sounds:
		fail("a pickup after a resume should show the hand and play the sound")
	slots.free()
	await _done(rig)


func test_unlock_in_play_still_shows_the_hand_and_plays_the_sound() -> void:
	var rig: Dictionary = await _setup()
	(rig["unlocks"] as ToolUnlocks).unlock(&"grapple")
	if rig["camera"].get_node_or_null(^"ToolShow") == null:
		fail("unlock should put ToolShow on the camera")
	if not SOUND in _sounds:
		fail("unlock should play %s" % SOUND)
	await _done(rig)


## The real player with no tools, and a world sound director of its own (the newest one is the one that plays).
func _setup() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var player: Node3D = (load(PLAYER) as PackedScene).instantiate()
	world.add_child(player)
	tree.root.add_child(world)
	var director: Node = WorldSfx.new()
	tree.root.add_child(director)
	await tree.process_frame
	var unlocks := player.get_node(^"ToolUnlocks") as ToolUnlocks
	unlocks.start_with([])
	_events.clear()
	_sounds.clear()
	# The real Skills would pay and save for these tools.
	var skills: Node = tree.root.get_node(^"Skills")
	Events.tool_unlocked.disconnect(Callable(skills, &"_on_tool_unlocked"))
	Events.tool_unlocked.connect(_on_tool_unlocked)
	director.connect(&"sound_played", _on_sound_played)
	return {"world": world, "director": director, "unlocks": unlocks, "camera": player.get_node(^"Camera")}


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
