extends RefCounted
## Recorded level ambience (#891): every id has files that load, is wired into a real level, plays a
## file-backed stream and picks a different take each time.

const Ambience := preload("res://audio/ambience/traversal_ambience.gd")
const AmbienceScene := preload("res://audio/ambience/traversal_ambience.tscn")
const Emitter := preload("res://audio/ambience/ambience_emitter.gd")

const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn", "res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn", "res://levels/boss/boss_stage.tscn",
]
const IDS: Array[StringName] = [
	&"sfx_amb_boss_stage_loop", &"sfx_amb_l1_knock", &"sfx_amb_l1_skitter", &"sfx_amb_l1_wind_loop",
	&"sfx_amb_l2_cable_creak", &"sfx_amb_l2_conduit_hum_loop", &"sfx_amb_l2_crusher", &"sfx_amb_l2_kite_far",
	&"sfx_amb_l2_wind_loop", &"sfx_amb_l3_broken_pa", &"sfx_amb_l3_gunfire_echo", &"sfx_amb_l3_tarp_flap",
	&"sfx_amb_l3_wind_loop", &"sfx_amb_l4_artillery", &"sfx_amb_l4_floodlight_hum_loop",
	&"sfx_amb_l4_radio_static", &"sfx_amb_l4_wind_loop", &"sfx_amb_l5_cable_creak", &"sfx_amb_l5_core_groan",
	&"sfx_amb_l5_interior_loop", &"sfx_amb_l5_piston_thud", &"sfx_amb_l5_wake_drop",
	&"sfx_amb_turbine_fin_loop", &"sfx_amb_windmill_loop", &"sfx_amb_wreck_groan",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _file_of(stream: AudioStream, id: StringName) -> bool:
	return stream is AudioStreamOggVorbis and stream.resource_path.begins_with("%s%s_" % [Ambience.FILE_DIR, id])


func _spawn(bed: StringName) -> Ambience:
	var node: Ambience = AmbienceScene.instantiate() as Ambience
	node.bed = bed
	node.random_seed = 891
	_tree().root.add_child(node)
	node.set_process(false)
	return node


func _despawn(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func test_every_id_has_files_that_load() -> void:
	for id: StringName in IDS:
		var takes: Array = Ambience.load_takes(id)
		if takes.is_empty():
			fail("%s has no take" % id)
		for take: Variant in takes:
			if not (take is AudioStreamOggVorbis) or (take as AudioStream).get_length() < 0.5:
				fail("%s: a take is not a usable Ogg stream" % id)


## Loads the four real stages and walks each zone: every id must come out of one of them.
func test_every_id_plays_from_a_real_level() -> void:
	var heard: Dictionary = {}
	for path: String in LEVELS:
		var level: Node = (load(path) as PackedScene).instantiate()
		_tree().root.add_child(level)
		await _tree().process_frame
		var amb: Ambience = level.get_node("TraversalAmbience") as Ambience
		amb.set_process(false)
		amb.one_shot_played.connect(func(id: StringName, stream: AudioStream, _d: float, _p: float, _a: Vector3) -> void:
			if _file_of(stream, id):
				heard[id] = true
			else:
				fail("%s: %s did not play its file" % [path, id]))
		for child: Node in level.get_children():
			if child is Emitter:
				var emitter := child as AudioStreamPlayer3D
				var id: StringName = child.sound_id
				if _file_of(emitter.stream, id) and emitter.playing:
					heard[id] = true
				else:
					fail("%s: emitter %s is not playing %s" % [path, child.name, id])
				if level.get_node_or_null(String(child.follow_path).trim_prefix("../")) == null:
					fail("%s: emitter %s follows nothing" % [path, child.name])
		var camera := Camera3D.new()
		level.add_child(camera)
		camera.make_current()
		var zones: Array = [0.0]
		for z: float in amb.zone_starts_z:
			zones.append(z - 2.0)
		for z: float in zones:
			camera.global_position = Vector3(0.0, 2.0, z)
			camera.make_current()
			for _i: int in range(4000): # 400 s in each zone
				amb.step(0.1)
			var loop: AudioStreamPlayer = amb.get_wind_player()
			var loop_id: StringName = Ambience.BEDS[amb.current_bed()]["loop"]
			if _file_of(loop.stream, loop_id) and loop.playing and (loop.stream as AudioStreamOggVorbis).loop:
				heard[loop_id] = true
			else:
				fail("%s: bed %s is not looping %s" % [path, amb.current_bed(), loop_id])
		var drop: AudioStreamPlayer = amb.get_node_or_null("WakeDrop") as AudioStreamPlayer
		if drop != null and _file_of(drop.stream, Ambience.WAKE_DROP_ID):
			heard[Ambience.WAKE_DROP_ID] = true
		_tree().root.remove_child(level)
		level.free()
	for id: StringName in IDS:
		if not heard.has(id):
			fail("%s is never heard in a real level" % id)


func test_two_plays_in_a_row_pick_different_takes() -> void:
	var checked: int = 0
	for bed: StringName in Ambience.BEDS:
		var node: Ambience = _spawn(bed)
		var ids: Array = (Ambience.BEDS[bed]["shots"] as Array).duplicate()
		if Ambience.BEDS[bed].has("rhythm"):
			ids.append(Ambience.BEDS[bed]["rhythm"])
		for id: StringName in ids:
			if Ambience.load_takes(id).size() < 2:
				continue
			checked += 1
			var last: AudioStream = null
			for _i: int in range(30):
				node.call("_play_shot", id)
				var voice: AudioStreamPlayer3D = node.get_voice(id)
				if voice.stream == last:
					fail("%s: same take twice in a row" % id)
					break
				last = voice.stream
				if absf(voice.pitch_scale - 1.0) > Ambience.PITCH_SPREAD + 0.0001:
					fail("%s: pitch %.3f outside 3%%" % [id, voice.pitch_scale])
					break
		_despawn(node)
	if checked < 5:
		fail("only %d ids with 2+ takes checked" % checked)


## One distant sound at a time, 8-25 s apart; in the Foundry the piston thud every 3.4 s.
func test_distant_sounds_are_spaced_and_piston_keeps_time() -> void:
	var node: Ambience = _spawn(&"wreck_interior")
	var distant: Array[float] = []
	var pistons: Array[float] = []
	var clock: Array[float] = [0.0]
	node.one_shot_played.connect(func(id: StringName, _s: AudioStream, _d: float, _p: float, _a: Vector3) -> void:
		(pistons if id == Ambience.PISTON_ID else distant).append(clock[0]))
	for _i: int in range(12000): # 10 minutes
		clock[0] += 0.05
		node.step(0.05)
	for i: int in range(1, distant.size()):
		var gap: float = distant[i] - distant[i - 1]
		if gap < 8.0 - 0.06 or gap > 25.0 + 0.06:
			fail("distant sounds %.2f s apart, want 8-25" % gap)
			break
	if distant.size() < 20:
		fail("only %d distant sounds in 10 minutes" % distant.size())
	var mean: float = (pistons[-1] - pistons[0]) / float(pistons.size() - 1)
	if absf(mean - 3.4) > 0.01:
		fail("piston period %.3f s, want 3.4" % mean)
	_despawn(node)


## The `ambience_*_interval_s` tunables hold a sound back while something else can play.
func test_tuned_gaps_hold_a_sound_back() -> void:
	var knock: Vector2 = Tune.data.ambience_knock_interval_s
	var skitter: Vector2 = Tune.data.ambience_skitter_interval_s
	Tune.data.ambience_knock_interval_s = Vector2(99999.0, 99999.0)
	Tune.data.ambience_skitter_interval_s = Vector2.ZERO
	var node: Ambience = _spawn(&"junkyard")
	var count: Array[int] = [0]
	node.one_shot_played.connect(func(id: StringName, _s: AudioStream, _d: float, _p: float, _a: Vector3) -> void:
		if id == &"sfx_amb_l2_cable_creak":
			count[0] += 1)
	for _i: int in range(6000): # 10 minutes
		node.step(0.1)
	if count[0] != 1:
		fail("cable creak with an endless gap played %d times, want 1" % count[0])
	_despawn(node)
	Tune.data.ambience_knock_interval_s = knock
	Tune.data.ambience_skitter_interval_s = skitter


func test_level_3_crossfades_into_the_foundry_and_wakes_the_wreck() -> void:
	var node: Ambience = _spawn(&"outpost")
	node.zone_beds = [&"wreck_interior"]
	node.zone_starts_z = PackedFloat32Array([-102.6])
	_despawn(node)
	var level: Node = (load("res://levels/level3/level_3.tscn") as PackedScene).instantiate()
	_tree().root.add_child(level)
	await _tree().process_frame
	var amb: Ambience = level.get_node("TraversalAmbience") as Ambience
	amb.set_process(false)
	var camera := Camera3D.new()
	level.add_child(camera)
	camera.make_current()
	camera.global_position = Vector3(0.0, 10.0, -50.0)
	amb.step(0.1)
	if amb.current_bed() != &"outpost" or amb.is_dropping():
		fail("Rampart side should play the outpost bed, got %s" % amb.current_bed())
	camera.global_position = Vector3(0.0, 2.0, -110.0)
	camera.make_current()
	amb.step(1.0)
	var out: AudioStreamPlayer = amb.get_wind_player(&"outpost")
	var in_: AudioStreamPlayer = amb.get_wind_player(&"wreck_interior")
	if not (out.playing and in_.playing):
		fail("both beds should sound during the cross-fade")
	if not amb.is_dropping():
		fail("entering the Foundry should wake the wreck")
	for _i: int in range(40):
		amb.step(0.1)
	if out.playing or not in_.playing:
		fail("after the cross-fade only the Foundry bed should play")
	_tree().root.remove_child(level)
	level.free()
