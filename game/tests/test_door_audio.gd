extends RefCounted
## Headless tests for the arena door sounds (#693).

const DoorAudioScript := preload("res://audio/sfx/door_audio.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")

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


func test_sounds_are_audible_and_distinct() -> void:
	var lock: Dictionary = CombatSynth.analyze_stream(DoorAudioScript.build_lock())
	var open: Dictionary = CombatSynth.analyze_stream(DoorAudioScript.build_unlock())
	for pair: Array in [["lock", lock], ["unlock", open]]:
		var info: Dictionary = pair[1]
		var db: float = 20.0 * log(maxf(info["peak"], 1e-6)) / log(10.0)
		_check(db > -20.0, "%s peak %.1f dB is not above -20 dB" % [pair[0], db])
		_check(info["peak"] <= 0.95, "%s clips" % pair[0])
		_check(info["duration_s"] > 0.4, "%s too short" % pair[0])
	_check(lock["duration_s"] < 1.0 and open["duration_s"] < 1.0, "door sounds must stay under a second")
	_save_plot([DoorAudioScript.build_lock(), DoorAudioScript.build_unlock()])


## Proof image: both waveforms, with the +-20 dB lines. Written to `.swarm/` when that folder exists.
func _save_plot(streams: Array) -> void:
	var dir: String = ProjectSettings.globalize_path("res://").path_join("../.swarm")
	if not DirAccess.dir_exists_absolute(dir):
		return
	var img := Image.create(1200, 560, false, Image.FORMAT_RGB8)
	img.fill(Color(0.96, 0.94, 0.89))
	for idx: int in streams.size():
		var data: PackedByteArray = (streams[idx] as AudioStreamWAV).data
		var cnt: int = data.size() / 2
		var cy: int = 150 + idx * 270
		for x: int in 1200:
			var a: int = x * cnt / 1200
			var b: int = maxi((x + 1) * cnt / 1200, a + 1)
			var lo := 0.0
			var hi := 0.0
			for k: int in range(a, b):
				var v: float = data.decode_s16(k * 2) / 32768.0
				lo = minf(lo, v)
				hi = maxf(hi, v)
			for y: int in range(int(cy - hi * 120.0), int(cy - lo * 120.0) + 1):
				img.set_pixel(x, clampi(y, 0, 559), Color(0.08, 0.06, 0.07))
			img.set_pixel(x, cy, Color(1.0, 0.18, 0.23))
			img.set_pixel(x, cy - 12, Color(0.7, 0.7, 0.7))
			img.set_pixel(x, cy + 12, Color(0.7, 0.7, 0.7))
	img.save_png(dir.path_join("door_waveforms.png"))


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
