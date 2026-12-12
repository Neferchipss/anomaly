extends RefCounted
## #785: the Brute, Herald and boss sounds are baked files, not synthesized when the enemy
## appears (perf audit finding 5). Instantiating them calls nothing in any `*_sfx_synth.gd`, every cue
## resolves to a loaded `AudioStreamWAV` with the loop mode it needs, and the cue names are unchanged.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const HeraldScene := preload("res://enemies/herald/herald.tscn")
const BossAudioScript := preload("res://audio/boss_audio.gd")
const BossCoreAudioScript := preload("res://enemies/boss/boss_core_audio.gd")

## The cue lists as they were before the bake (the names must not change).
const BRUTE_CUES: Array[StringName] = [
	&"presence", &"fire", &"winddown", &"shatter",
	&"stomp_tell", &"stomp_land", &"charge_windup", &"charge_run", &"wall_hit", &"tank_blast",
]
const BRUTE_LOOPS: Array[StringName] = [&"presence", &"fire", &"charge_run"]
const HERALD_CUES: Array[StringName] = [&"presence", &"attach", &"removed", &"tell", &"blast", &"crown"]
const HERALD_LOOPS: Array[StringName] = [&"presence"]
const BOSS_CUES: Array[StringName] = [
	&"slam_windup", &"slam_impact", &"sweep_horn", &"jab_chime", &"arm_tear", &"petals_drop",
	&"geyser_crack", &"plasma_chime", &"flame_roar", &"cable_groan", &"lash_chime", &"lash_crack",
	&"cable_cut", &"iris_open", &"core_crash", &"phase_horn", &"end_silence",
]

## Gameplay scripts that used to synthesize.
const SCRIPTS: Array[String] = [
	"res://audio/brute_audio.gd", "res://audio/herald_audio.gd", "res://audio/boss_audio.gd",
	"res://enemies/boss/boss_core.gd",
]

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_gameplay_scripts_never_call_a_synth() -> void:
	for path: String in SCRIPTS:
		var text: String = FileAccess.get_file_as_string(path)
		_check(not text.is_empty(), "cannot read %s" % path)
		_check(not text.contains("_sfx_synth"), "%s still references a *_sfx_synth.gd" % path)
		_check(not text.contains(".build_chime(") and not text.contains(".build_roar("),
			"%s still synthesizes the Core cues" % path)


func test_brute_cues_are_recorded_oggs_with_the_right_loops() -> void:
	var world := _make_world()
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	world.add_child(brute)
	await _tree().physics_frame
	var audio: Node = _find_script(brute, "res://audio/brute_audio.gd")
	_check(audio != null, "Brute has no BruteAudio")
	if audio != null:
		_check_cues(audio, BRUTE_CUES, BRUTE_LOOPS, "brute")
	_cleanup(world)


func test_herald_cues_are_recorded_oggs_with_the_right_loops() -> void:
	for stale: Node in _tree().get_nodes_in_group(&"herald"):
		stale.get_parent().remove_child(stale)
		stale.free()
	var world := _make_world()
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", false)
	world.add_child(herald)
	await _tree().physics_frame
	var audio: Node = _find_script(herald, "res://audio/herald_audio.gd")
	_check(audio != null, "Herald has no HeraldAudio")
	if audio != null:
		_check_cues(audio, HERALD_CUES, HERALD_LOOPS, "herald")
	_cleanup(world)


func test_boss_cues_are_baked_one_shot_wavs() -> void:
	var table: Dictionary = BossAudioScript.STREAMS
	_check(table.size() == BOSS_CUES.size(), "boss table has %d cues, expected %d" % [table.size(), BOSS_CUES.size()])
	for cue: StringName in BOSS_CUES:
		_check(table.has(cue), "boss cue %s missing" % cue)
		_check_wav(table.get(cue), "boss/%s" % cue, false)
	var parent := Node3D.new()
	var audio: Node3D = BossAudioScript.new()
	parent.add_child(audio)
	_tree().root.add_child(parent)
	for cue: StringName in BOSS_CUES:
		var player: AudioStreamPlayer3D = audio.call(&"play_cue", cue, parent)
		_check(player != null and player.stream == table[cue], "boss %s plays the wrong stream" % cue)
		_check(player != null and String(player.bus).to_lower() == "sfx", "boss %s not on SFX" % cue)
	_tree().root.remove_child(parent)
	parent.free()
	_check_wav(BossCoreAudioScript.CHIME_WAV, "boss/core_chime", false)
	_check_wav(BossCoreAudioScript.ROAR_WAV, "boss/core_roar", false)


func _check_cues(audio: Node, cues: Array[StringName], loops: Array[StringName], who: String) -> void:
	for cue: StringName in cues:
		var player: AudioStreamPlayer3D = audio.call(&"get_player", cue)
		_check(player != null, "%s has no player for %s" % [who, cue])
		if player == null:
			continue
		_check(String(player.bus).to_lower() == "sfx", "%s %s not on the SFX bus" % [who, cue])
		_check_ogg(player.stream, "%s/%s" % [who, cue], cue in loops)


## #876: the Brute and Herald play recorded Ogg takes now (the boss cues are still baked WAVs).
func _check_ogg(stream: Variant, label: String, loops: bool) -> void:
	var ogg := stream as AudioStreamOggVorbis
	_check(ogg != null, "%s is not an AudioStreamOggVorbis" % label)
	if ogg == null:
		return
	_check(ogg.get_length() > 0.05, "%s is empty" % label)
	_check(String(ogg.resource_path).begins_with("res://audio/sfx/enemies/"), "%s is not a file under audio/sfx/enemies" % label)
	_check(ogg.loop == loops, "%s loop flag %s, wanted %s" % [label, ogg.loop, loops])


func _check_wav(stream: Variant, label: String, loops: bool) -> void:
	var wav := stream as AudioStreamWAV
	_check(wav != null, "%s is not an AudioStreamWAV" % label)
	if wav == null:
		return
	_check(wav.data.size() > 0 and not wav.stereo, "%s is empty or not mono" % label)
	_check(String(wav.resource_path).begins_with("res://audio/sfx/"), "%s is not a file under audio/sfx" % label)
	var want: int = AudioStreamWAV.LOOP_FORWARD if loops else AudioStreamWAV.LOOP_DISABLED
	_check(wav.loop_mode == want, "%s loop mode %d, wanted %d" % [label, wav.loop_mode, want])
	if loops:
		_check(wav.loop_end > wav.loop_begin and wav.loop_end <= wav.data.size() / 2, "%s loop points %d..%d" % [
			label, wav.loop_begin, wav.loop_end])


func _find_script(root: Node, path: String) -> Node:
	for child: Node in root.get_children():
		var script: Script = child.get_script()
		if script != null and script.resource_path == path:
			return child
	return null


func _make_world() -> Node3D:
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	_tree().root.add_child(world)
	return world


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(world: Node) -> void:
	for p: Node in _tree().get_nodes_in_group(&"attack_token_pool"):
		p.call(&"clear_all")
	world.get_parent().remove_child(world)
	world.free()
