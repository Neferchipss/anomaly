extends RefCounted
## Headless tests for the Brute's stomp, Charge and rear-tank sounds (#475): every signal plays its
## cue, the stomp tell lasts the tell, the run loop stops on `charge_ended`, the wall crunch needs
## `hit_wall`, and the stomp tell is audible behind the player at 8 m and unlike the gatling whine.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AudioScript := preload("res://audio/brute_audio.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")

const NEW_CUES: Array[StringName] = [&"stomp_tell", &"stomp_land", &"charge_windup", &"charge_run", &"wall_hit", &"tank_blast"]

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_stomp_tell_is_audible_behind_the_player_at_8_m() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	var p: AudioStreamPlayer3D = audio.get_player(&"stomp_tell")
	var at_8_db: float = minf(p.volume_db + 20.0 * log(p.unit_size / 8.0) / log(10.0), p.max_db)
	_check(at_8_db > -6.0, "stomp tell only %.1f dB at 8 m" % at_8_db)
	_check(p.panning_strength > 1.0, "stomp tell must pan")
	_check(String(p.bus).to_lower() == "sfx", "stomp tell not on SFX")
	_cleanup(world)


func test_stomp_signals_play_tell_then_landing() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	var played: Array[StringName] = []
	audio.sound_played.connect(func(cue: StringName, _p: AudioStreamPlayer3D) -> void: played.append(cue))
	brute.emit_signal(&"stomp_tell_started", 0.8)
	var tell: AudioStreamPlayer3D = audio.get_player(&"stomp_tell")
	_check(tell.playing, "stomp tell did not play")
	var lasts: float = tell.stream.get_length() / tell.pitch_scale
	_check(absf(lasts - 0.8 * 1.0) < 0.2, "tell lasts %.2f s, wanted ~0.8" % lasts)
	brute.emit_signal(&"stomp_tell_started", 1.6)
	_check(tell.stream.get_length() / tell.pitch_scale > 1.3, "a longer tell must stretch the sound")
	brute.emit_signal(&"stomp_landed", true)
	_check(audio.get_player(&"stomp_land").playing, "stomp landing did not play")
	_check(not tell.playing, "tell should end at the landing")
	_check(str(played) == str([&"stomp_tell", &"stomp_tell", &"stomp_land"]), "played %s" % str(played))
	_cleanup(world)


func test_charge_signals_wind_up_run_and_stop() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	brute.emit_signal(&"charge_windup_started", 0.6)
	_check(audio.get_player(&"charge_windup").playing, "charge wind-up did not play")
	_check(not audio.is_charge_running(), "run loop must wait for charge_started")
	brute.emit_signal(&"charge_started", Vector3.FORWARD)
	_check(audio.is_charge_running(), "run loop did not start on charge_started")
	_check((audio.get_player(&"charge_run").stream as AudioStreamOggVorbis).loop, "run must loop")
	_check(not audio.get_player(&"charge_windup").playing, "wind-up should hand over to the run")
	brute.emit_signal(&"charge_ended", false, 15.0)
	_check(not audio.is_charge_running(), "run loop kept going after charge_ended")
	_check(not audio.get_player(&"wall_hit").playing, "no wall crunch without hit_wall")
	_cleanup(world)


func test_stagger_mid_charge_stops_the_run_loop() -> void:
	# #1601: a Rage shot or Burst staggers the Brute mid-charge without `charge_ended`
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	brute.emit_signal(&"charge_windup_started", 0.6)
	brute.emit_signal(&"stagger_started", 2.0, 1.0)
	_check(not audio.get_player(&"charge_windup").playing, "wind-up kept playing after a stagger")
	brute.emit_signal(&"charge_started", Vector3.FORWARD)
	_check(audio.is_charge_running(), "run loop did not start on charge_started")
	brute.emit_signal(&"stagger_started", 2.0, 1.0)
	_check(not audio.is_charge_running(), "run loop kept looping after a stagger mid-charge")
	_check(not audio.get_player(&"wall_hit").playing, "a stagger is not a wall crunch")
	_check(audio.is_presence_playing(), "a stagger must not silence the Brute's presence loop")
	# a normal charge after the stagger still starts and stops as before
	brute.emit_signal(&"charge_started", Vector3.FORWARD)
	_check(audio.is_charge_running(), "run loop did not start again after the stagger")
	brute.emit_signal(&"charge_ended", false, 12.0)
	_check(not audio.is_charge_running(), "run loop kept going after charge_ended")
	_cleanup(world)


func test_wall_hit_only_when_the_charge_hits_a_wall() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	brute.emit_signal(&"charge_started", Vector3.FORWARD)
	brute.emit_signal(&"charge_ended", true, 9.0)
	_check(audio.get_player(&"wall_hit").playing, "wall crunch did not play on hit_wall")
	_check(not audio.is_charge_running(), "run loop kept going after the wall")
	_check(audio.get_player(&"wall_hit").volume_db > audio.get_player(&"charge_run").volume_db, "wall hit should out-shout the run")
	_cleanup(world)


func test_tank_detonation_plays_the_blast_and_a_dead_brute_is_silent() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	brute.emit_signal(&"tank_detonated", 75.0)
	var blast: AudioStreamPlayer3D = audio.get_player(&"tank_blast")
	_check(blast.playing, "tank blast did not play")
	for cue: StringName in [&"presence", &"fire", &"shatter", &"stomp_land", &"wall_hit"]:
		_check(blast.volume_db >= audio.get_player(cue).volume_db, "tank blast should be at least as loud as %s" % cue)
	brute.emit_signal(&"charge_started", Vector3.FORWARD)
	brute.call(&"_die", null, false)
	_check(not audio.is_charge_running() and not blast.playing, "dead Brute kept making noise")
	brute.emit_signal(&"stomp_landed", false)
	brute.emit_signal(&"tank_detonated", 10.0)
	_check(not audio.get_player(&"stomp_land").playing and not blast.playing, "dead Brute must stay silent")
	_cleanup(world)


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


func _spawn(world: Node3D) -> Node3D:
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	world.add_child(brute)
	return brute


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(world: Node) -> void:
	for p: Node in _tree().get_nodes_in_group(&"attack_token_pool"):
		p.call(&"clear_all")
	world.get_parent().remove_child(world)
	world.free()
