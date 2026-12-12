extends RefCounted
## #844: every combat sound id plays its recorded file (not the synth), takes never repeat back to back.

const CombatAudioScript := preload("res://audio/combat_audio.gd")
const CombatAudioScene := preload("res://audio/combat_audio.tscn")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PLAYER := preload("res://player/player.tscn")

## id -> [cue, minimum takes, max seconds]
const IDS: Dictionary = {
	"sfx_combat_hit_body": [&"body_hit", 4, 0.11],
	"sfx_combat_hit_weakpoint": [&"weakpoint_hit", 4, 0.21],
	"sfx_combat_hit_weakpoint_rage": [&"rage_weakpoint_hit", 2, 0.26],
	"sfx_combat_kill_weakpoint": [&"kill_weakpoint", 2, 0.36],
	"sfx_combat_impact_dirt": [&"impact_dirt", 3, 0.16],
	"sfx_combat_impact_stone": [&"impact_stone", 3, 0.16],
	"sfx_combat_impact_metal": [&"impact_metal", 3, 0.21],
	"sfx_combat_parry_clang": [&"parry_clang", 3, 0.56],
	"sfx_combat_parry_chime": [&"parry_chime", 2, 0.31],
	"sfx_combat_parry_swing": [&"parry_swing", 3, 0.21],
	"sfx_combat_melee_hit": [&"melee_hit", 3, 0.26],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _mount() -> CombatAudioScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)
	return audio


## Run only after the scene tree has started, so a lone `--only` run can mount nodes too.
func _tree_running() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame


func _unmount(node: Node) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if node.is_inside_tree():
		node.get_parent().remove_child(node)
	node.free()


func _is_file_backed(stream: AudioStream) -> bool:
	return stream is AudioStreamOggVorbis and stream.get_length() > 0.0


func _check_play(audio: CombatAudioScript, label: String, cue: StringName, previous: AudioStream) -> AudioStream:
	var played: AudioStream = audio.last_stream
	if audio.last_cue != cue:
		fail("%s played cue %s, expected %s" % [label, audio.last_cue, cue])
	if not _is_file_backed(played):
		fail("%s did not play a file-backed Ogg stream" % label)
	if not (played in audio.get_takes(cue)):
		fail("%s played a stream that is not one of the %s takes" % [label, cue])
	if played == previous and audio.get_takes(cue).size() > 1:
		fail("%s played the same take twice in a row" % label)
	if absf(audio.last_pitch - 1.0) > 0.0301:
		fail("%s pitch %.4f outside +-3%%" % [label, audio.last_pitch])
	var bus: String = String(audio.last_player.get(&"bus")).to_lower()
	if bus != "sfx":
		fail("%s routed to bus %s, expected sfx" % [label, bus])
	return played


func test_files_exist_and_load_as_audio_streams() -> void:
	for id: String in IDS:
		var min_takes: int = int(IDS[id][1])
		var max_len: float = float(IDS[id][2])
		var found: int = 0
		for n: int in range(1, 9):
			var path: String = "res://audio/sfx/combat/%s_%02d.ogg" % [id, n]
			if not FileAccess.file_exists(ProjectSettings.globalize_path(path)):
				continue
			found += 1
			var stream: AudioStream = null
			if ResourceLoader.exists(path):
				stream = ResourceLoader.load(path) as AudioStream
			else:
				stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
			if stream == null:
				fail("%s does not load as an AudioStream" % path)
				continue
			if stream.get_length() <= 0.02 or stream.get_length() > max_len:
				fail("%s length %.3f s outside 0.02..%.2f s" % [path, stream.get_length(), max_len])
		if found < min_takes:
			fail("%s has %d takes, expected at least %d" % [id, found, min_takes])


func test_every_id_is_loaded_by_combat_audio() -> void:
	await _tree_running()
	var audio: CombatAudioScript = _mount()
	for id: String in IDS:
		var cue: StringName = IDS[id][0]
		var takes: Array = audio.get_takes(cue)
		if takes.size() < int(IDS[id][1]):
			fail("%s: CombatAudio loaded %d takes for %s" % [id, takes.size(), cue])
		for take: Variant in takes:
			if not _is_file_backed(take as AudioStream):
				fail("%s: take is not a file-backed Ogg stream" % id)
	_unmount(audio)


func test_hits_play_files_and_never_repeat_a_take() -> void:
	await _tree_running()
	var audio: CombatAudioScript = _mount()
	var target := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(target)
	var cases: Array = [
		[&"body_hit", 14.0, false, false],
		[&"weakpoint_hit", 40.0, true, false],
		[&"rage_weakpoint_hit", 40.0, true, true],
	]
	for case: Array in cases:
		var cue: StringName = case[0]
		var previous: AudioStream = null
		var seen: Dictionary = {}
		for i: int in range(16):
			audio.step(0.2)
			Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, case[1], case[2], case[3])
			previous = _check_play(audio, "%s #%d" % [cue, i], cue, previous)
			seen[previous] = true
		if seen.size() < 2:
			fail("%s used only %d take(s) in 16 hits" % [cue, seen.size()])
	_unmount(target)
	_unmount(audio)


func test_weakpoint_kill_plays_a_file() -> void:
	await _tree_running()
	var audio: CombatAudioScript = _mount()
	var enemy := Node3D.new()
	var previous: AudioStream = null
	for i: int in range(10):
		Events.enemy_killed.emit(enemy, true)
		previous = _check_play(audio, "kill_weakpoint #%d" % i, &"kill_weakpoint", previous)
	var count: int = audio.kill_count
	Events.enemy_killed.emit(enemy, false)
	if audio.kill_count != count:
		fail("a kill that was not by a weakpoint played the weakpoint kill sound")
	enemy.free()
	_unmount(audio)


func test_world_hits_play_the_surface_impact_files() -> void:
	await _tree_running()
	var audio: CombatAudioScript = _mount()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var surfaces: Dictionary = {&"impact_dirt": "SandFloor", &"impact_stone": "ConcreteWall", &"impact_metal": "ScrapPlate"}
	for cue: StringName in surfaces:
		var wall := StaticBody3D.new()
		wall.name = surfaces[cue]
		tree.root.add_child(wall)
		var previous: AudioStream = null
		for i: int in range(10):
			audio.step(0.1)
			Events.hit_landed.emit(wall, Vector3(0.0, 1.0, -5.0), Vector3.BACK, 0.0, false, false)
			previous = _check_play(audio, "%s #%d" % [cue, i], cue, previous)
		_unmount(wall)
	# Unlabelled geometry: ground reads as dirt, a wall as stone; an explicit `surface` meta wins.
	var plain := StaticBody3D.new()
	plain.name = "Block"
	tree.root.add_child(plain)
	if audio.surface_cue_for(plain, Vector3.UP) != &"impact_dirt":
		fail("an up-facing unlabelled surface should be dirt")
	if audio.surface_cue_for(plain, Vector3.BACK) != &"impact_stone":
		fail("a side-facing unlabelled surface should be stone")
	plain.set_meta(&"surface", &"metal")
	if audio.surface_cue_for(plain, Vector3.UP) != &"impact_metal":
		fail("meta surface=metal should win over the normal")
	_unmount(plain)
	# Pellets in one burst coalesce into one impact.
	var wall2 := StaticBody3D.new()
	tree.root.add_child(wall2)
	audio.reset_telemetry()
	audio.step(0.2)
	for _i: int in range(8):
		Events.hit_landed.emit(wall2, Vector3.ZERO, Vector3.UP, 0.0, false, false)
	if audio.impact_count != 1:
		fail("8 same-frame world pellets played %d impacts, expected 1" % audio.impact_count)
	_unmount(wall2)
	_unmount(audio)


func test_parry_clang_chime_swing_and_melee_play_files() -> void:
	await _tree_running()
	var audio: CombatAudioScript = _mount()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var attacker := Node3D.new()
	var previous: AudioStream = null
	for i: int in range(10):
		Events.parry_succeeded.emit(attacker)
		previous = _check_play(audio, "parry_clang #%d" % i, &"parry_clang", previous)
	attacker.free()
	# Chime (melee and bolt variants): same file family, bolt pitched up 7% +-3%.
	previous = null
	for i: int in range(10):
		audio.call(&"_play_parry_chime", false)
		previous = _check_play(audio, "parry_chime #%d" % i, &"parry_chime", previous)
	audio.call(&"_play_parry_chime", true)
	if absf(audio.last_pitch - 1.07) > 1.07 * 0.0301:
		fail("bolt chime pitch %.4f is not the melee chime +7%% +-3%%" % audio.last_pitch)
	# Swing and melee come from the Parry ability's own signals.
	var world := Node3D.new()
	tree.root.add_child(world)
	var player: Node = PLAYER.instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	var parry: Node = player.get_node(^"Abilities/Parry")
	parry.set_physics_process(false)
	if not parry.is_in_group(&"parry_ability"):
		fail("Parry did not join group parry_ability, so CombatAudio cannot hear it")
	audio.poll_armed_attacks()
	var swing_prev: AudioStream = null
	for i: int in range(10):
		parry.swing_started.emit()
		swing_prev = _check_play(audio, "parry_swing #%d" % i, &"parry_swing", swing_prev)
	var melee_prev: AudioStream = null
	var target := Node3D.new()
	for i: int in range(10):
		parry.melee_landed.emit(target)
		melee_prev = _check_play(audio, "melee_hit #%d" % i, &"melee_hit", melee_prev)
	target.free()
	_unmount(world)
	_unmount(audio)


func test_the_synth_is_not_played() -> void:
	await _tree_running()
	# No cue may hand out a generated stream.
	var audio: CombatAudioScript = _mount()
	for cue: StringName in CombatAudioScript.TAKE_IDS:
		for take: Variant in audio.get_takes(cue):
			if take is AudioStreamWAV:
				fail("%s has a synthesized AudioStreamWAV take" % cue)
	_unmount(audio)
