extends RefCounted
## #2356: CONTINUE / LOAD GAME clears the saved arenas quietly. No all-clear sting, no door unlock and no
## exit-open sound, while `Events.arena_cleared` still fires. A clear in play sounds as before.

const DOOR := "res://levels/arena/arena_door.tscn"
const ArenaScript := preload("res://levels/arena/arena.gd")
const ExitScript := preload("res://levels/level1/level_exit.gd")
const DoorAudioScript := preload("res://audio/sfx/door_audio.gd")
const WorldSfx := preload("res://audio/sfx/world_sfx_director.gd")
const CLEAR := &"sfx_world_arena_clear"
const EXIT_OPEN := &"sfx_world_exit_open"

var _failed: Array[String] = []
var _cleared: Array[StringName] = []
var _sounds: Array[StringName] = []
var _door_sounds: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_an_arena_restored_by_a_resume_is_quiet() -> void:
	var rig: Dictionary = await _setup()
	var saves: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"SaveSlots")
	saves.set(&"_resuming", true)
	(rig["arena"] as ArenaScript).restore_cleared()
	saves.set(&"_resuming", false)
	await (Engine.get_main_loop() as SceneTree).process_frame # `_check_exits` is deferred
	if _cleared != [&"t_quiet"]:
		fail("arena_cleared must still fire, got %s" % [_cleared])
	if CLEAR in _sounds:
		fail("a restored arena must not play %s" % CLEAR)
	if EXIT_OPEN in _sounds:
		fail("a restored arena must not play %s" % EXIT_OPEN)
	if not _door_sounds.is_empty():
		fail("a restored arena must not play door sounds, got %s" % [_door_sounds])
	if not (rig["exit"] as Node).has_meta(&"sfx_opened"):
		fail("the exit opened by the restore must be marked, so it stays quiet later")

	# The exit that came back open is not announced by the next live clear either; that clear is heard.
	_sounds.clear()
	Events.arena_cleared.emit(&"t_next")
	await (Engine.get_main_loop() as SceneTree).process_frame
	if not CLEAR in _sounds:
		fail("a live clear after a resume should play %s" % CLEAR)
	if EXIT_OPEN in _sounds:
		fail("an exit opened by the restore must not play %s later" % EXIT_OPEN)
	await _done(rig)


func test_a_live_clear_still_plays_the_three_sounds() -> void:
	var rig: Dictionary = await _setup()
	(rig["arena"] as ArenaScript).restore_cleared() # no resume running: an ordinary clear
	await (Engine.get_main_loop() as SceneTree).process_frame
	if not CLEAR in _sounds:
		fail("a live clear should play %s" % CLEAR)
	if not EXIT_OPEN in _sounds:
		fail("a live clear should play %s" % EXIT_OPEN)
	# Once from the door's own DoorAudio, once from the level-wide one.
	if _door_sounds != [&"unlock", &"unlock"]:
		fail("a live clear should unlock the door audibly, got %s" % [_door_sounds])
	await _done(rig)


## A real arena with one locked door, the exit it gates, a level-wide `DoorAudio` and a sound director.
func _setup() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var arena: ArenaScript = ArenaScript.new()
	arena.arena_id = &"t_quiet"
	var door: Node3D = (load(DOOR) as PackedScene).instantiate()
	door.set(&"start_locked", true)
	arena.add_child(door)
	world.add_child(arena)
	var exit: Area3D = ExitScript.new()
	exit.set(&"required_arena_ids", [&"t_quiet"] as Array[StringName])
	world.add_child(exit)
	var audio: DoorAudioScript = DoorAudioScript.new()
	world.add_child(audio)
	tree.root.add_child(world)
	var director: Node = WorldSfx.new()
	tree.root.add_child(director)
	await tree.process_frame
	_cleared.clear()
	_sounds.clear()
	_door_sounds.clear()
	Events.arena_cleared.connect(_on_cleared)
	director.connect(&"sound_played", func(id: StringName, _p: Node) -> void: _sounds.append(id))
	for source: DoorAudioScript in [audio, door.get_node(^"DoorAudio")]:
		source.sound_played.connect(func(kind: StringName, _d: Node3D, _p: AudioStreamPlayer3D) -> void:
			_door_sounds.append(kind))
	return {"world": world, "director": director, "arena": arena, "exit": exit}


func _done(rig: Dictionary) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Events.arena_cleared.disconnect(_on_cleared)
	(rig["director"] as Node).free()
	(rig["world"] as Node).free()
	await tree.process_frame


func _on_cleared(id: StringName) -> void:
	_cleared.append(id)
