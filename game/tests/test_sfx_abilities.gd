extends RefCounted
## #886: the player's moves and abilities play recorded takes. Every id's files load, its real trigger
## plays one of them, and with 2+ takes two plays in a row differ. The four Rage-state sounds are held
## (DESIGN: no Rage stinger or heartbeat); their wiring is checked with `rage_state_sounds` on.

const MoveSfx := preload("res://audio/sfx/move_sfx.gd")
const PlayerScene := preload("res://player/player.tscn")
const CombatAudioScene := preload("res://audio/combat_audio.tscn")
const GrappleFxScene := preload("res://vfx/grapple/grapple_fx.tscn")
const ExplosionScene := preload("res://vfx/explosion/explosion_vfx.tscn")
const WeaponAudioScene := preload("res://audio/weapons/weapon_audio.tscn")
const HeartbeatScript := preload("res://audio/player/low_health_heartbeat.gd")

## id -> takes that passed the quality gate
const IDS: Dictionary = {
	&"sfx_combat_gore_gib": 3, &"sfx_grapple_arrival": 1, &"sfx_grapple_flight_loop": 1,
	&"sfx_grapple_launch": 2, &"sfx_grapple_lock_on": 2, &"sfx_player_death": 1,
	&"sfx_player_heartbeat_low_health": 1, &"sfx_player_jump": 2, &"sfx_player_land_hard": 2,
	&"sfx_player_land_metal": 2, &"sfx_player_land_soft": 2, &"sfx_rage_activate": 1,
	&"sfx_rage_burst": 2, &"sfx_rage_dash": 3, &"sfx_rage_end": 1, &"sfx_rage_loop": 1,
	&"sfx_rage_ready": 1, &"sfx_satchel_arm_beep": 1, &"sfx_satchel_blast": 3,
	&"sfx_satchel_throw": 1, &"sfx_weapon_mag_refill": 1, &"sfx_weapon_rage_shot": 1,
}
const LEVEL := "res://levels/level1/l1_a2_windmill_basin.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_id_has_its_takes() -> void:
	for id: StringName in IDS:
		var takes: Array = MoveSfx.takes(id)
		if takes.size() != int(IDS[id]):
			fail("%s: %d takes, want %d" % [id, takes.size(), IDS[id]])
		for stream: Variant in takes:
			if not stream is AudioStreamOggVorbis:
				fail("%s: not a file-backed stream" % id)


func test_director_triggers_play_recorded_takes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = CombatAudioScene.instantiate()
	tree.root.add_child(audio)
	var director: Node = audio.get_node_or_null(^"MoveSfx")
	if director == null:
		fail("combat_audio.tscn has no MoveSfx child")
		audio.free()
		return
	var played: Array = []
	director.connect(&"sound_played", func(id: StringName, stream: AudioStream) -> void:
		played.append([id, stream]))

	Events.player_died.emit()
	Events.rage_burst.emit(Vector3.ZERO, 8.0)
	Events.rage_burst.emit(Vector3.ZERO, 8.0)
	_check_takes(&"sfx_player_death", played, 1)
	_check_takes(&"sfx_rage_burst", played, 2)

	var was_gore: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = false
	Events.enemy_killed.emit(null, false)
	if _count(played, &"sfx_combat_gore_gib") != 0:
		fail("gib sound with the gore option off")
	Tune.data.gore_enabled = true
	for i: int in 2:
		Events.enemy_killed.emit(null, false)
		OS.delay_msec(100)
	_check_takes(&"sfx_combat_gore_gib", played, 2)
	Tune.data.gore_enabled = was_gore

	var point := Node3D.new()
	tree.root.add_child(point)
	for i: int in 2:
		Events.grapple_target_changed.emit(point)
		Events.grapple_target_changed.emit(null)
		OS.delay_msec(200)
	_check_takes(&"sfx_grapple_lock_on", played, 2)
	point.free()

	# DESIGN: no stinger, no heartbeat
	Events.rage_changed.emit(Tune.data.rage_max)
	Events.rage_activated.emit()
	Events.rage_ended.emit()
	for id: StringName in [&"sfx_rage_ready", &"sfx_rage_activate", &"sfx_rage_loop", &"sfx_rage_end"]:
		if _count(played, id) != 0:
			fail("%s played while Rage-state sounds are held" % id)
	director.set(&"rage_state_sounds", true)
	Events.rage_changed.emit(0.0)
	Events.rage_changed.emit(Tune.data.rage_max)
	Events.rage_activated.emit()
	var loop: AudioStreamPlayer = director.call(&"get_player", &"sfx_rage_loop")
	if loop == null or not (loop.stream as AudioStreamOggVorbis).loop:
		fail("rage loop does not loop")
	Events.rage_ended.emit()
	if loop != null and loop.playing:
		fail("rage loop still playing after Rage ended")
	for id: StringName in [&"sfx_rage_ready", &"sfx_rage_activate", &"sfx_rage_loop", &"sfx_rage_end"]:
		_check_takes(id, played, 1)
	tree.root.remove_child(audio)
	audio.free()


func test_grapple_fx_and_blast_and_heartbeat_play_takes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var fx: Node = GrappleFxScene.instantiate()
	tree.root.add_child(fx)
	var point := Node3D.new()
	tree.root.add_child(point)
	var launches: Array = []
	for i: int in 2:
		Events.grapple_started.emit(point)
		launches.append(fx.call(&"get_launch_stream"))
		_is_take(&"sfx_grapple_launch", fx.call(&"get_launch_stream"))
		_is_take(&"sfx_grapple_flight_loop", fx.call(&"get_flight_loop_stream"))
		Events.grapple_ended.emit()
		_is_take(&"sfx_grapple_arrival", fx.call(&"get_arrival_stream"))
	if launches[0] == launches[1]:
		fail("grapple launch: same take twice in a row")
	fx.free()
	point.free()

	var vfx: Node = ExplosionScene.instantiate()
	tree.root.add_child(vfx)
	var blasts: Array = []
	for i: int in 2:
		Events.explosion.emit(Vector3(i * 4.0, 1.0, 0.0), 5.0, 22.0, null)
		var voice: AudioStreamPlayer3D = vfx.call(&"get_audio_player", i)
		_is_take(&"sfx_satchel_blast", voice.stream)
		blasts.append(voice.stream)
	if blasts[0] == blasts[1]:
		fail("satchel blast: same take twice in a row")
	# the Rage Burst's own explosion makes no satchel bang
	Events.explosion.emit(Vector3(30.0, 1.0, 0.0), 8.0, 18.0, null)
	Events.rage_burst.emit(Vector3(30.0, 1.0, 0.0), 8.0)
	if (vfx.call(&"get_audio_player", 2) as AudioStreamPlayer3D).playing:
		fail("Rage Burst also plays the satchel blast")
	if not (vfx.call(&"get_audio_player", 1) as AudioStreamPlayer3D).playing:
		fail("Rage Burst cut a satchel blast elsewhere")
	vfx.free()

	var beat: Node = HeartbeatScript.new()
	tree.root.add_child(beat)
	beat.call(&"beat", 1.0)
	_is_take(&"sfx_player_heartbeat_low_health", (beat.call(&"get_player") as AudioStreamPlayer).stream)
	beat.free()


func test_weapon_refill_and_rage_shot_play_takes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = WeaponAudioScene.instantiate()
	tree.root.add_child(audio)
	Events.rage_shot_fired.emit(0)
	_is_take(&"sfx_weapon_rage_shot", (audio.call(&"get_boom_player") as AudioStreamPlayer).stream)
	audio.free()


func test_real_level_jump_land_die_refill_and_satchel() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := (load(LEVEL) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	for i: int in 30:
		await tree.physics_frame
	var player := scene.find_child("Player", true, false) as Player
	var movement := player.get_node(^"MovementAudio") as PlayerMovementAudio
	var played: Array = []
	var on_take := func(id: StringName, stream: AudioStream) -> void:
		played.append([id, stream])
	movement.move_take_played.connect(on_take)
	# `CombatFx` mounts the combat audio, and with it the director, in every level
	var directors: Array[Node] = tree.get_nodes_in_group(&"move_sfx")
	if directors.is_empty():
		fail("no MoveSfx director in a real level")
	else:
		directors.back().connect(&"sound_played", on_take)

	for i: int in 2:
		movement.step(1.0 / 60.0, true, Vector3.ZERO, false, false, &"sand")
		movement.step(1.0 / 60.0, false, Vector3(0, 8.0, 0))
		movement.step(1.0 / 60.0, false, Vector3(0, -10.0, 0))
		movement.step(1.0 / 60.0, true, Vector3.ZERO, false, false, &"sand")
	_check_takes(&"sfx_player_jump", played, 2)
	_check_takes(&"sfx_player_land_soft", played, 2)
	for pair: Array in [[&"concrete", &"sfx_player_land_hard"], [&"grating", &"sfx_player_land_metal"]]:
		for i: int in 2:
			movement.step(1.0 / 60.0, false, Vector3(0, -10.0, 0))
			movement.step(1.0 / 60.0, true, Vector3.ZERO, false, false, pair[0])
		_check_takes(pair[1], played, 2)

	for node: Node in scene.find_children("*", "Node", true, false):
		if node is ToolUnlocks:
			(node as ToolUnlocks).unlock(&"satchel")
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	satchel.call(&"set_satchel_count", 1)
	if not satchel.call(&"throw_charge"):
		fail("could not throw a satchel")
	for i: int in 60:
		await tree.physics_frame
	_check_takes(&"sfx_satchel_throw", played, 1)
	_check_takes(&"sfx_satchel_arm_beep", played, 1)

	var gun: Node = player.find_child("MultiF", true, false)
	var audio: Node = gun.find_child("WeaponAudio", false, false)
	var snapshot: Dictionary = gun.call(&"get_ammo_snapshot") if gun.has_method(&"get_ammo_snapshot") else {}
	var mode: StringName = gun.get(&"_mode").id
	gun.get(&"_ammo")[mode].in_mag = 1
	gun.call(&"refill_mag")
	_is_take(&"sfx_weapon_mag_refill", (audio.call(&"get_refill_player") as AudioStreamPlayer).stream)
	if audio.call(&"get_last_cue") != &"mag_refill":
		fail("refill_mag played %s (snapshot %s)" % [audio.call(&"get_last_cue"), snapshot])

	var dash: Node = player.get_node(^"Abilities/RageDash")
	dash.set(&"rage_active", true)
	dash.call(&"try_dash")
	_check_takes(&"sfx_rage_dash", played, 1)

	# the level's own grapple FX, blast FX and HUD (no scenes added by the test)
	var point := Node3D.new()
	scene.add_child(point)
	Events.grapple_target_changed.emit(point)
	_check_takes(&"sfx_grapple_lock_on", played, 1)
	Events.grapple_started.emit(point)
	var fx: Node = tree.get_nodes_in_group(&"grapple_fx").back()
	if not fx.call(&"is_grappling"):
		fail("the level's grapple FX did not hear grapple_started")
	_is_take(&"sfx_grapple_launch", fx.call(&"get_launch_stream"))
	_is_take(&"sfx_grapple_flight_loop", fx.call(&"get_flight_loop_stream"))
	Events.grapple_ended.emit()
	_is_take(&"sfx_grapple_arrival", fx.call(&"get_arrival_stream"))
	Events.explosion.emit(player.global_position + Vector3(0, 1, -6), 5.0, 1.0, null)
	var blasts: Array = tree.root.find_children("BlastAudio*", "AudioStreamPlayer3D", true, false).filter(
			func(v: Node) -> bool: return (v as AudioStreamPlayer3D).playing)
	if blasts.is_empty():
		fail("no blast voice playing in the level")
	else:
		_is_take(&"sfx_satchel_blast", (blasts[0] as AudioStreamPlayer3D).stream)
	Events.rage_burst.emit(player.global_position, 8.0)
	_check_takes(&"sfx_rage_burst", played, 1)
	Events.enemy_killed.emit(null, false)
	if Tune.data.gore_enabled:
		_check_takes(&"sfx_combat_gore_gib", played, 1)
	Events.player_health_changed.emit(10.0, 100.0)
	for i: int in 10:
		await tree.process_frame
	var beats: Array = tree.root.find_children("*", "Node", true, false).filter(
			func(n: Node) -> bool: return n is LowHealthHeartbeat and (n as LowHealthHeartbeat).play_count > 0)
	if beats.is_empty():
		fail("no heartbeat in the level's HUD under 25% health")
	else:
		_is_take(&"sfx_player_heartbeat_low_health", (beats[0] as LowHealthHeartbeat).get_player().stream)
	Events.player_died.emit()
	_check_takes(&"sfx_player_death", played, 1)
	tree.paused = false

	movement.move_take_played.disconnect(on_take)
	point.free()
	var trail: Node = tree.root.get_node_or_null(^"RageDashTrail")
	if trail != null:
		trail.free()
	scene.free()


func _is_take(id: StringName, stream: Variant) -> void:
	if not stream is AudioStreamOggVorbis or not MoveSfx.takes(id).has(stream):
		fail("%s: playing %s, not a take of it" % [id, stream])


func _count(played: Array, id: StringName) -> int:
	return played.filter(func(p: Array) -> bool: return p[0] == id).size()


## `id` played at least `plays` times, always a take of its own, never the same twice in a row
## when there are 2 or more.
func _check_takes(id: StringName, played: Array, plays: int) -> void:
	var mine: Array = played.filter(func(p: Array) -> bool: return p[0] == id)
	if mine.size() < plays:
		fail("%s: %d plays, want %d" % [id, mine.size(), plays])
		return
	for i: int in mine.size():
		_is_take(id, mine[i][1])
		if int(IDS[id]) > 1 and i > 0 and mine[i][1] == mine[i - 1][1]:
			fail("%s: same take twice in a row" % id)
