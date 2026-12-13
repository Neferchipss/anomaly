extends RefCounted
## Headless tests for the arena door sounds (#693).

const DoorAudioScript := preload("res://audio/sfx/door_audio.gd")
const WorldSfx := preload("res://audio/sfx/world_sfx.gd")

var _failed: Array[String] = []
var _played: Array[Array] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_lock_and_open_sounds_play_once_per_door_and_ignore_nothing_else() -> void:
	var world := Node3D.new()
	_tree().root.add_child(world)
	var doors: Array[Node3D] = []
	for i: int in 2:
		var door := Node3D.new()
		door.add_to_group(DoorAudioScript.DOOR_GROUP)
		world.add_child(door)
		door.global_position = Vector3(10.0 * i, 0, 0)
		doors.append(door)
	var audio: DoorAudioScript = DoorAudioScript.new()
	world.add_child(audio)
	_played.clear()
	audio.sound_played.connect(func(kind: StringName, door: Node3D, p: AudioStreamPlayer3D) -> void:
		_played.append([kind, door, p]))

	Events.arena_started.emit(&"a1")
	_check(_played.size() == 2, "arena_started: expected 2 lock sounds, got %d" % _played.size())
	for entry: Array in _played:
		_check(entry[0] == &"lock", "arena_started must play the lock sound")
		var p: AudioStreamPlayer3D = entry[2]
		_check(String(p.bus).to_lower() == "sfx", "lock not on SFX bus")
		_check(is_equal_approx(p.max_distance, 40.0), "max distance must be 40 m")
		_check(p.get_parent() == entry[1], "player must sit on its door")
		_check(p.playing, "lock sound not playing")
	_check(_doors_of(&"lock") == 2, "each door must get the lock sound exactly once")

	_played.clear()
	Events.arena_cleared.emit(&"a1")
	_check(_played.size() == 2 and _doors_of(&"unlock") == 2, "arena_cleared: one open sound per door, got %d" % _played.size())
	for entry: Array in _played:
		_check(entry[0] == &"unlock", "arena_cleared must play the open sound")

	world.get_parent().remove_child(world)
	world.free()


func test_no_sound_without_doors_and_after_leaving_the_tree() -> void:
	var world := Node3D.new()
	_tree().root.add_child(world)
	var audio: DoorAudioScript = DoorAudioScript.new()
	world.add_child(audio)
	_played.clear()
	audio.sound_played.connect(func(kind: StringName, door: Node3D, p: AudioStreamPlayer3D) -> void:
		_played.append([kind, door, p]))
	Events.arena_started.emit(&"a1")
	_check(_played.is_empty(), "no doors in the group: nothing should play")
	world.get_parent().remove_child(world)
	world.free()
	_check(Events.arena_started.get_connections().filter(func(c: Dictionary) -> bool: return c["callable"].get_object() == audio).is_empty() if is_instance_valid(audio) else true, "listener must disconnect")


func test_real_arena_doors_are_mounted_and_only_the_changed_door_sounds() -> void:
	var world := Node3D.new()
	_tree().root.add_child(world)
	var scene: PackedScene = load("res://levels/arena/arena_door.tscn")
	var a: Node3D = scene.instantiate()
	var b: Node3D = scene.instantiate()
	world.add_child(a)
	world.add_child(b)
	_check(a.is_in_group(DoorAudioScript.DOOR_GROUP) and b.is_in_group(DoorAudioScript.DOOR_GROUP), "real ArenaDoor must be in group arena_door")
	var audio_a: DoorAudioScript = a.get_node_or_null("DoorAudio")
	var audio_b: DoorAudioScript = b.get_node_or_null("DoorAudio")
	_check(audio_a != null and audio_b != null, "ArenaDoor scene must contain a DoorAudio")
	if audio_a == null or audio_b == null:
		world.get_parent().remove_child(world)
		world.free()
		return
	_played.clear()
	audio_a.sound_played.connect(func(kind: StringName, door: Node3D, p: AudioStreamPlayer3D) -> void:
		_played.append([kind, door, p]))
	audio_b.sound_played.connect(func(kind: StringName, door: Node3D, p: AudioStreamPlayer3D) -> void:
		_played.append([kind, door, p]))
	# Arena A locks only door a, then announces itself: door b (another arena) stays silent.
	a.call(&"lock")
	Events.arena_started.emit(&"a1")
	_check(_played.size() == 1 and _played[0][0] == &"lock" and _played[0][1] == a, "only the locked door a must grind, got %d" % _played.size())
	# A second arena starting must not grind door a again.
	b.call(&"lock")
	_played.clear()
	Events.arena_started.emit(&"a2")
	_check(_played.size() == 1 and _played[0][1] == b, "door a must not replay its lock sound")
	# Arena A clears: it unlocks a; b is still locked and stays silent.
	_played.clear()
	a.call(&"unlock")
	Events.arena_cleared.emit(&"a1")
	_check(_played.size() == 1 and _played[0][0] == &"unlock" and _played[0][1] == a, "only door a must clang open")
	world.get_parent().remove_child(world)
	world.free()


## #887: the recorded takes replace the synthesised lock and unlock (levels are set when converting).
func test_sounds_are_recorded_takes() -> void:
	for id: StringName in [&"sfx_world_arena_door_lock", &"sfx_world_arena_door_unlock"]:
		var takes: Array = WorldSfx.takes(id)
		_check(not takes.is_empty(), "%s has no takes" % id)
		for stream: AudioStream in takes:
			_check(stream.get_length() > 0.4 and stream.get_length() <= 1.25, "%s is %.2f s" % [id, stream.get_length()])


func _doors_of(kind: StringName) -> int:
	var seen: Dictionary = {}
	for entry: Array in _played:
		if entry[0] == kind:
			seen[entry[1]] = int(seen.get(entry[1], 0)) + 1
	for d: Variant in seen:
		if seen[d] != 1:
			return -1
	return seen.size()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree
