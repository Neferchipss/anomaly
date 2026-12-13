extends RefCounted
## #877: every boss and stage sound id is a recorded ElevenLabs take, and its in-game trigger on the
## real boss rig (in the real Heart hall) plays that file, never a synthesized stream.

const HallScene := preload("res://levels/level5/l5_boss_heart.tscn")
const RigScene := preload("res://enemies/boss/boss_heart.tscn")
const AudioScript := preload("res://audio/boss_audio.gd")

const DIR := "res://audio/sfx/boss"
## Task #877's ids -> the takes generated for each.
const IDS: Dictionary = {
	"sfx_boss_arm_hurt": 3, "sfx_boss_arm_jab_hit": 2, "sfx_boss_arm_sweep_whoosh": 1,
	"sfx_boss_arm_tear": 1, "sfx_boss_cable_cut": 2, "sfx_boss_cable_groan": 1, "sfx_boss_core_crash": 1,
	"sfx_boss_core_hurt": 3, "sfx_boss_end_silence": 1, "sfx_boss_flame_roar": 1,
	"sfx_boss_geyser_crack": 1, "sfx_boss_geyser_erupt": 2, "sfx_boss_intro_wake": 1,
	"sfx_boss_iris_open": 1, "sfx_boss_jab_chime": 1, "sfx_boss_lash_chime": 1,
	"sfx_boss_lash_crack": 2, "sfx_boss_petals_drop": 1, "sfx_boss_phase_horn": 1,
	"sfx_boss_plasma_bolt_fly": 1, "sfx_boss_plasma_chime": 1, "sfx_boss_plasma_impact": 2,
	"sfx_boss_slag_flood_loop": 1, "sfx_boss_slam_impact": 2, "sfx_boss_slam_windup": 1,
	"sfx_boss_supply_drop": 2, "sfx_boss_sweep_horn": 1, "sfx_boss_window_open": 1,
}
const LOOP_IDS: Array[String] = ["sfx_boss_plasma_bolt_fly", "sfx_boss_slag_flood_loop"]

var _failed: Array[String] = []


class DummyPlayer:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)


func test_every_id_has_its_takes_as_loadable_audio() -> void:
	_check(IDS.size() == 28, "task #877 lists 28 ids, got %d" % IDS.size())
	_check(AudioScript.SOUND_IDS.size() == IDS.size(), "BossAudio has %d cues" % AudioScript.SOUND_IDS.size())
	for id: String in IDS:
		var cue := StringName(id.trim_prefix("sfx_boss_"))
		_check(AudioScript.SOUND_IDS.get(cue) == StringName(id), "no cue %s for %s" % [cue, id])
		_check(AudioScript.CUE_DB.has(cue), "no level for %s" % cue)
		for n: int in range(1, int(IDS[id]) + 1):
			var path := "%s/%s_%02d.ogg" % [DIR, id, n]
			_check(FileAccess.file_exists(path), "%s is missing" % path)
		var takes: Array = AudioScript.takes_of(cue)
		_check(takes.size() == int(IDS[id]), "%s loads %d takes, expected %d" % [id, takes.size(), IDS[id]])
		for take: Variant in takes:
			var ogg := take as AudioStreamOggVorbis
			_check(ogg != null, "%s take is not an ogg AudioStream" % id)
			if ogg == null:
				continue
			_check(ogg.get_length() > 0.3, "%s is only %.2f s" % [id, ogg.get_length()])
			_check(ogg.loop == (id in LOOP_IDS), "%s loop flag is %s" % [id, ogg.loop])


func test_every_trigger_on_the_real_boss_plays_its_file() -> void:
	var rig := await _rig()
	var audio: BossAudio = rig["audio"]
	var heart: Node3D = rig["heart"]
	var hall: BossHeartStage = rig["hall"]
	var player: DummyPlayer = rig["player"]
	var events: Node = _tree().root.get_node(^"Events")
	var arm: BossArm = heart.get_node(^"Arm0") as BossArm
	var core: BossCore = heart.get_node(^"Core") as BossCore
	var cable: Node = heart.get_node(^"Cable0")
	core.set_physics_process(false) # stepped by hand below

	events.boss_started.emit([4, 3, 4] as Array[int])
	_expect(audio, &"intro_wake")
	events.boss_phase_changed.emit(1)
	_expect(audio, &"phase_horn")

	arm.attack_started.emit(&"slam")
	_expect(audio, &"slam_windup")
	audio.step(2.0)
	_expect(audio, &"slam_impact")
	arm.attack_started.emit(&"sweep")
	_expect(audio, &"sweep_horn")
	arm.attack_started.emit(&"jab")
	_expect(audio, &"jab_chime")
	_strike(arm, &"sweep")
	_check(audio.played.has(&"arm_sweep_whoosh"), "a real sweep played no whoosh: %s" % [audio.played])
	_expect(audio, &"arm_sweep_whoosh")
	_strike(arm, &"jab")
	_expect(audio, &"arm_jab_hit")
	arm.joint_damageable.apply_damage(1.0, null, true)
	_expect(audio, &"arm_hurt")
	var hurts: int = audio.played.count(&"arm_hurt")
	arm.joint_damageable.apply_damage(1.0, null, true)
	_check(audio.played.count(&"arm_hurt") == hurts, "arm_hurt must not stack on itself")
	arm.destroyed.emit()
	_expect(audio, &"arm_tear")

	core.drop_petals()
	_expect(audio, &"petals_drop")
	core.set_valves_enabled(true)
	core.get_valve_health(0).apply_damage(1.0, null, true)
	_expect(audio, &"core_hurt")
	core.open_iris(1.0)
	_expect(audio, &"iris_open")
	var bolts: Array[Node3D] = []
	core.bolt_fired.connect(func(b: Node3D) -> void: bolts.append(b))
	_check(core.attack(&"plasma"), "plasma refused")
	_expect(audio, &"plasma_chime")
	for _i: int in 40:
		core._physics_process(0.1)
		if not bolts.is_empty():
			break
	_check(bolts.size() == 1, "no plasma bolt")
	if bolts.size() == 1:
		_expect_loop(audio, &"plasma_bolt_fly", bolts[0])
		bolts[0].call(&"_on_landed", player)
		_expect(audio, &"plasma_impact")
	_check(core.attack(&"breath"), "breath refused")
	_expect(audio, &"flame_roar")

	cable.emit_signal(&"taut_changed", true)
	_expect(audio, &"cable_groan")
	cable.emit_signal(&"lashed")
	_expect(audio, &"lash_chime")
	audio.step(2.0)
	_expect(audio, &"lash_crack")
	cable.emit_signal(&"cut")
	_expect(audio, &"cable_cut")

	var geyser: SlagGeyser = hall.get_geysers()[0]
	geyser.start_offset_s = 0.0
	geyser.start()
	for _i: int in int(ceil((geyser.rest_s + geyser.tell_s + 0.1) / 0.05)):
		geyser.step(0.05)
	_check(audio.played.has(&"geyser_crack"), "no geyser crack")
	_expect(audio, &"geyser_erupt")
	_check(audio.played.count(&"geyser_erupt") == 1, "one column, one eruption")
	geyser.stop()

	events.boss_window.emit(3.0) # the stage answers with the refill drop
	_check(audio.played.has(&"window_open"), "no window_open: %s" % [audio.played])
	_expect(audio, &"window_open" if audio.played.back() == &"window_open" else &"supply_drop")
	_check(audio.played.has(&"supply_drop"), "no supply_drop from the stage's refill")

	hall._set_slag(true)
	_expect_loop(audio, &"slag_flood_loop", audio)
	var slag: AudioStreamPlayer3D = audio._slag_loop
	hall._set_slag(false)
	_check(slag.is_queued_for_deletion() or not slag.playing, "the slag loop must stop when it drains")

	events.boss_weakpoint_destroyed.emit(&"anchor_3", 0)
	audio.step(1.0)
	_expect(audio, &"core_crash")
	hall._set_slag(true)
	events.boss_defeated.emit()
	_expect(audio, &"end_silence")
	_check(audio._slag_loop == null and audio._loops.is_empty(), "loops outlive the boss")

	for id: String in IDS:
		var cue := StringName(id.trim_prefix("sfx_boss_"))
		_check(audio.played.has(cue), "%s was never triggered" % id)
	hall._set_slag(false)
	_cleanup(rig["root"])


func test_two_plays_in_a_row_pick_different_takes() -> void:
	var tree := _tree()
	await tree.physics_frame
	var audio := AudioScript.new() as BossAudio
	tree.root.add_child(audio)
	for id: String in IDS:
		if int(IDS[id]) < 2:
			continue
		var cue := StringName(id.trim_prefix("sfx_boss_"))
		var last: AudioStream = null
		for i: int in 12:
			var player: AudioStreamPlayer3D = audio.play_cue(cue)
			_check(player != null, "%s did not play" % id)
			if player == null:
				break
			_check(player.stream != last, "%s played the same take twice in a row" % id)
			_check(absf(player.pitch_scale - 1.0) <= 0.0301, "%s pitch %.3f" % [id, player.pitch_scale])
			_check(String(player.bus).to_lower() == "sfx", "%s on bus %s" % [id, player.bus])
			last = player.stream
	_cleanup(audio)


# ---------------------------------------------------------------- scaffolding

## The last thing BossAudio started is `cue`, on a player streaming one of its files.
func _expect(audio: BossAudio, cue: StringName) -> void:
	var player: AudioStreamPlayer3D = null
	for v: Dictionary in audio._voices:
		if v["cue"] == cue:
			player = v["player"] as AudioStreamPlayer3D
	_check(player != null, "%s: its trigger played nothing (%s)" % [cue, audio.played.slice(-3)])
	if player != null:
		_check_file(player.stream, cue)


func _expect_loop(audio: BossAudio, cue: StringName, parent: Node) -> void:
	_check(audio.played.back() == cue, "%s: its trigger played %s" % [cue, audio.played.slice(-3)])
	var player: AudioStreamPlayer3D = audio._loops.back() if not audio._loops.is_empty() else null
	_check(player != null and player.get_parent() == parent, "%s: no looping player on its source" % cue)
	if player != null:
		_check_file(player.stream, cue)


func _check_file(stream: AudioStream, cue: StringName) -> void:
	var want := "%s/sfx_boss_%s_" % [DIR, cue]
	_check(stream is AudioStreamOggVorbis and (stream.resource_path.begins_with(want)
			or AudioScript.takes_of(cue).has(stream)), "%s plays a stream that is not its file" % cue)


## Steps the real arm from a fresh attack to the end of its blow.
func _strike(arm: BossArm, kind: StringName) -> void:
	arm.set_physics_process(false)
	arm.set_active(true)
	for _i: int in 200:
		if arm.state == BossArm.State.IDLE:
			break
		arm._step(0.05)
	_check(arm.attack(kind), "the arm refused %s (state %s)" % [kind, arm.state])
	for _i: int in 200:
		arm._step(0.05)
		if arm.state == BossArm.State.IDLE:
			break


func _rig() -> Dictionary:
	var tree := _tree()
	await tree.physics_frame
	await tree.physics_frame
	var root := Node3D.new()
	tree.root.add_child(root)
	var hall: Node3D = HallScene.instantiate() as Node3D
	var heart: Node3D = RigScene.instantiate() as Node3D
	root.add_child(hall)
	root.add_child(heart)
	var player := DummyPlayer.new()
	player.position = Vector3(0.0, 0.0, 24.0)
	player.add_to_group(&"player")
	root.add_child(player)
	return {"root": root, "hall": hall, "heart": heart, "player": player, "audio": heart.get_node(^"BossAudio")}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()
