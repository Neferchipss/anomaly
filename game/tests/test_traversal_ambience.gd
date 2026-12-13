extends RefCounted
## Headless tests for `TraversalAmbience` (#328).

const AmbienceScene := preload("res://audio/ambience/traversal_ambience.tscn")
const AmbienceScript := preload("res://audio/ambience/traversal_ambience.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

const DT: float = 1.0 / 60.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn() -> AmbienceScript:
	var tree := Engine.get_main_loop() as SceneTree
	var node: AmbienceScript = AmbienceScene.instantiate() as AmbienceScript
	node.random_seed = 328
	tree.root.add_child(node)
	node.set_process(false) # the test drives time itself
	return node


func _despawn(node: AmbienceScript) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _run(node: AmbienceScript, seconds: float) -> void:
	for _i: int in range(int(round(seconds / DT))):
		node.step(DT)


func test_plays_at_start_on_ambience_bus() -> void:
	var node: AmbienceScript = _spawn()
	var wind: AudioStreamPlayer = node.get_wind_player()
	if not wind.playing:
		fail("wind bed is not playing at start")
	if wind.volume_db <= AmbienceScript.SILENT_DB + 20.0:
		fail("wind bed should be audible at start, got %.1f dB" % wind.volume_db)
	if wind.bus != AudioBusesScript.BUS_AMBIENCE:
		fail("expected Ambience bus, got %s" % String(wind.bus))
	var idx: int = AudioBusesScript.find_bus_index(AudioBusesScript.BUS_AMBIENCE)
	if AudioServer.get_bus_send(idx) != AudioBusesScript.BUS_SFX:
		fail("Ambience bus should send to SFX")
	if not (wind.stream is AudioStreamOggVorbis and (wind.stream as AudioStreamOggVorbis).loop):
		fail("wind bed does not loop")
	_despawn(node)


func test_silent_after_arena_started_and_back_after_cleared() -> void:
	var node: AmbienceScript = _spawn()
	var wind: AudioStreamPlayer = node.get_wind_player()
	var full_db: float = wind.volume_db

	Events.arena_started.emit(&"test_arena_328")
	_run(node, 0.5)
	if wind.volume_db >= full_db or wind.volume_db <= AmbienceScript.SILENT_DB:
		fail("expected a gradual fade 0.5 s in, got %.1f dB" % wind.volume_db)
	_run(node, 1.5)
	if not is_equal_approx(wind.volume_db, AmbienceScript.SILENT_DB):
		fail("expected floor 2 s after arena_started, got %.1f dB" % wind.volume_db)

	Events.arena_cleared.emit(&"test_arena_328")
	_run(node, 1.0)
	if node.get_gain() > 0.5:
		fail("fade in too fast: gain %.2f after 1 s" % node.get_gain())
	_run(node, 3.0)
	if not is_equal_approx(wind.volume_db, full_db):
		fail("expected %.1f dB 4 s after arena_cleared, got %.1f" % [full_db, wind.volume_db])
	_despawn(node)


func test_one_shots_are_random_spaced_and_stop_in_arena() -> void:
	var node: AmbienceScript = _spawn()
	var played: Array = [] # [time, kind, stream, position]
	var clock: Array[float] = [0.0]
	node.one_shot_played.connect(func(kind: StringName, stream: AudioStream, _db: float, _pitch: float, at: Vector3) -> void:
		played.append([clock[0], kind, stream, at]))
	for _i: int in range(3000): # 5 minutes
		clock[0] += 0.1
		node.step(0.1)

	var times: Dictionary = {}
	var knock_spots: Dictionary = {}
	var streams: Dictionary = {}
	for entry: Array in played:
		var kind: StringName = entry[1]
		if not times.has(kind):
			times[kind] = []
		(times[kind] as Array).append(entry[0])
		streams[entry[2]] = true
		if kind == &"sfx_amb_l1_knock":
			knock_spots[entry[3]] = true
	for kind: StringName in AmbienceScript.BEDS[&"outskirts"]["shots"]:
		if not times.has(kind):
			fail("%s never played in 5 minutes" % kind)
	var groans: Array = times.get(AmbienceScript.GROAN_ID, [])
	for i: int in range(1, groans.size()):
		var gap: float = float(groans[i]) - float(groans[i - 1])
		if gap < 25.0 - 0.01:
			fail("groan gap %.2f s under 25 s" % gap)
	if knock_spots.size() < 5:
		fail("knocks should come from different places")
	if streams.size() < 3:
		fail("expected 3+ different one-shot sounds, got %d" % streams.size())

	Events.arena_started.emit(&"test_arena_328")
	var before: int = played.size()
	_run(node, 60.0)
	if played.size() != before:
		fail("one-shots played during an arena fight")
	_despawn(node)


## Decodes the loop across its wrap point: the jump there must be no bigger than any inside the file.
func test_wind_loop_seam_has_no_click() -> void:
	for bed: StringName in AmbienceScript.BEDS:
		var stream: AudioStreamOggVorbis = AmbienceScript.load_takes(AmbienceScript.BEDS[bed]["loop"])[0]
		stream.loop = true
		var playback: AudioStreamPlayback = stream.instantiate_playback()
		playback.start(stream.get_length() - 0.5)
		var data: PackedVector2Array = playback.mix_audio(1.0, int(AudioServer.get_mix_rate()))
		var biggest: float = 0.0
		var seam: float = 0.0
		var at: int = int(0.5 * AudioServer.get_mix_rate())
		for i: int in range(1, data.size()):
			var jump: float = absf(data[i].x - data[i - 1].x)
			if absi(i - at) < 200:
				seam = maxf(seam, jump)
			else:
				biggest = maxf(biggest, jump)
		if data.size() < at + 200 or biggest <= 0.0:
			fail("%s: could not decode the loop seam" % bed)
		elif seam > biggest * 1.2:
			fail("%s loop seam jump %.4f exceeds largest in-loop step %.4f" % [bed, seam, biggest])
