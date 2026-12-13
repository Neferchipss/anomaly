extends RefCounted
## Headless verification for #229 (Combat audio feedback: parry clang, parryable chime,
## distinct weakpoint hit sound with rapid-pellet coalescing, named bus routing, and test scene).

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const CombatAudioScene := preload("res://audio/combat_audio.tscn")
const CombatAudioScript := preload("res://audio/combat_audio.gd")
const CombatAudioTestScene := preload("res://audio/dev/combat_audio_test.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")
const ParryDummyScene := preload("res://combat/dev/parry_dummy.tscn")
const ParryBoltScene := preload("res://combat/dev/parry_bolt.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const PouncerAudioScene := preload("res://audio/jackal_pouncer_audio.tscn")
const PouncerAudioScript := preload("res://audio/jackal_pouncer_audio.gd")

var _failed: Array[String] = []


## An attacker that times its own parry chime (like the Pouncer).
class OwnChimeAttacker:
	extends Node3D
	signal parry_chime(contact_in_s: float)


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)


func test_named_buses_exist_and_players_route_to_sfx() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	for bus_name: StringName in [AudioBusesScript.BUS_MUSIC, AudioBusesScript.BUS_SFX, AudioBusesScript.BUS_UI]:
		var resolved: StringName = AudioBusesScript.resolve_bus_name(bus_name)
		_check(AudioServer.get_bus_index(resolved) != -1, "Missing audio bus %s" % String(bus_name))

	var players: Array[Node] = audio.get_all_players()
	_check(players.size() >= 6, "Expected pre-allocated voice pool, got %d" % players.size())
	for player: Node in players:
		_check(
			String(player.get(&"bus")).to_lower() == "sfx",
			"Expected voice %s on sfx bus, got %s" % [player.name, String(player.get(&"bus"))],
		)

	_cleanup_node(audio)


func test_parry_succeeded_triggers_clang() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	var played_cues: Array[StringName] = []
	var played_streams: Array[AudioStream] = []
	audio.sound_played.connect(func(cue: StringName, stream: AudioStream, _p: Node) -> void:
		played_cues.append(cue)
		played_streams.append(stream)
	)

	var attacker := Node3D.new()
	tree.root.add_child(attacker)
	Events.parry_succeeded.emit(attacker)

	_check(audio.parry_clang_count == 1, "Expected parry_clang_count == 1, got %d" % audio.parry_clang_count)
	_check(played_cues.size() == 1 and played_cues[0] == CombatAudioScript.CUE_PARRY_CLANG, "parry_succeeded did not play parry clang")
	_check(played_streams[0] == audio.get_stream(CombatAudioScript.CUE_PARRY_CLANG), "Clang stream mismatch")

	# Chain parry (e.g. Jackal Claw 2-swipe) must play a second clang cleanly.
	Events.parry_succeeded.emit(attacker)
	_check(audio.parry_clang_count == 2, "Expected chain parry to trigger 2nd clang, got %d" % audio.parry_clang_count)

	_cleanup_node(attacker)
	_cleanup_node(audio)


func test_parryable_attack_chimes_once_per_arm_cycle_melee_and_projectile() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)

	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	world.add_child(audio)

	var played_cues: Array[StringName] = []
	audio.sound_played.connect(func(cue: StringName, _s: AudioStream, _p: Node) -> void:
		played_cues.append(cue)
	)

	# 1) Direct ParryableAttack arm -> chimes ONCE even across repeated arm() and multiple frames.
	var attack: AttackScript = AttackScript.new()
	world.add_child(attack)
	await tree.physics_frame
	_check(audio.parry_chime_count == 0, "Unarmed ParryableAttack should not chime")

	attack.arm()
	await tree.physics_frame
	await tree.process_frame
	_check(audio.parry_chime_count == 1, "Armed ParryableAttack should chime once, got %d" % audio.parry_chime_count)
	_check(played_cues.size() == 1 and played_cues[0] == CombatAudioScript.CUE_PARRY_CHIME, "Expected parry_chime cue")

	# Calling arm() again while already live and ticking more frames must NOT double-chime.
	attack.arm()
	for _i: int in 4:
		await tree.physics_frame
		await tree.process_frame
	_check(audio.parry_chime_count == 1, "Staying armed must not re-chime, got %d" % audio.parry_chime_count)

	# Disarming and re-arming must chime once for the new attack.
	attack.disarm()
	await tree.physics_frame
	attack.arm()
	await tree.physics_frame
	_check(audio.parry_chime_count == 2, "Re-arming after disarm should chime again, got %d" % audio.parry_chime_count)
	attack.disarm()
	await tree.physics_frame

	# 2) Real ParryDummy melee start_attack() arms its Attack child -> chimes once.
	var dummy: Node3D = ParryDummyScene.instantiate() as Node3D
	dummy.set(&"auto_attack", false)
	dummy.set_physics_process(false)
	world.add_child(dummy)
	await tree.physics_frame
	var started: bool = bool(dummy.call(&"start_attack"))
	_check(started, "ParryDummy.start_attack() should succeed")
	await tree.physics_frame
	_check(audio.parry_chime_count == 3, "ParryDummy arming should chime once, got %d" % audio.parry_chime_count)
	dummy.get(&"attack").call(&"disarm")
	await tree.physics_frame

	# 3) Real ParryableProjectile.fire() arms its Attack child -> chimes once.
	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, 10.0)
	world.add_child(target)
	var bolt: Node3D = ParryBoltScene.instantiate() as Node3D
	world.add_child(bolt)
	bolt.set_physics_process(false)
	bolt.call(&"fire", dummy, Vector3(0.0, 1.2, 0.0), target, 9.0)
	await tree.physics_frame
	_check(audio.parry_chime_count == 4, "ParryableProjectile.fire() should chime once, got %d" % audio.parry_chime_count)

	_cleanup_node(world)


func test_weakpoint_hit_sound_distinct_from_body_and_ignores_zero_damage() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	var cues: Array[StringName] = []
	var streams: Array[AudioStream] = []
	audio.sound_played.connect(func(cue: StringName, stream: AudioStream, _p: Node) -> void:
		cues.append(cue)
		streams.append(stream)
	)

	var target := Node3D.new()
	tree.root.add_child(target)

	# Wall/floor zero-damage hits (even with is_weakpoint=true) play a surface impact, never a hit sound (#844).
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 0.0, true, false)
	audio.step(0.1)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 0.0, false, false)
	_check(cues.size() == 2, "Zero-damage hits play one impact each, got %d" % cues.size())
	for c: StringName in cues:
		_check(String(c).begins_with("impact_"), "Zero-damage hit played %s, expected an impact" % c)
	_check(audio.weakpoint_hit_count == 0 and audio.body_hit_count == 0, "Zero-damage hits must not count as enemy hits")
	cues.clear()
	streams.clear()
	audio.step(0.1)

	# Weakpoint hit with damage > 0 plays distinct weakpoint stream.
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_check(audio.weakpoint_hit_count == 1, "Expected weakpoint_hit_count == 1")
	_check(cues.size() == 1 and cues[0] == CombatAudioScript.CUE_WEAKPOINT_HIT, "Expected weakpoint_hit cue")

	# Step past cooldown, then fire a body hit -> must play a DIFFERENT stream.
	audio.step(Tune.data.combat_audio_weakpoint_cooldown_s + 0.02)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 30.0, false, false)
	_check(audio.body_hit_count == 1, "Expected body_hit_count == 1")
	_check(cues.size() == 2 and cues[1] == CombatAudioScript.CUE_BODY_HIT, "Expected body_hit cue")
	_check(streams[0] != streams[1], "Weakpoint and body hit must use distinct audio streams")

	# Rage weakpoint hit uses the punchier Rage weakpoint cue.
	audio.step(Tune.data.combat_audio_weakpoint_cooldown_s + 0.02)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 500.0, true, true)
	_check(audio.rage_weakpoint_hit_count == 1, "Expected rage_weakpoint_hit_count == 1")
	_check(cues[2] == CombatAudioScript.CUE_RAGE_WEAKPOINT_HIT, "Expected rage_weakpoint_hit cue")

	_cleanup_node(target)
	_cleanup_node(audio)


func test_rapid_volley_pellets_coalesce_without_stacking() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	var target := Node3D.new()
	tree.root.add_child(target)

	# 1) 8 simultaneous Volley weakpoint pellets on the same frame -> 1 sound, 7 coalesced.
	for _i: int in 8:
		Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	_check(audio.weakpoint_hit_count == 1, "8 rapid weakpoint pellets should play once, got %d" % audio.weakpoint_hit_count)
	_check(audio.suppressed_weakpoint_count == 7, "Expected 7 coalesced weakpoint pellets, got %d" % audio.suppressed_weakpoint_count)

	# Subsequent body pellets in the same burst window are also suppressed.
	for _i: int in 4:
		Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	_check(audio.body_hit_count == 0, "Body pellets inside active weakpoint burst should be suppressed")
	_check(audio.suppressed_body_count == 4, "Expected 4 suppressed body pellets")

	# 2) After cooldown elapses (~100 ms Assault Rifle cadence), next weakpoint hit plays cleanly.
	audio.step(0.10)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 30.0, true, false)
	_check(audio.weakpoint_hit_count == 2, "Hit after cooldown should play cleanly, got %d" % audio.weakpoint_hit_count)

	# 3) Body pellet first, then weakpoint pellet on the same frame -> upgrades cleanly to weakpoint.
	audio.step(0.10)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	_check(audio.body_hit_count == 1, "Initial body pellet should count once before upgrade")
	_check(audio.weakpoint_hit_count == 3, "Weakpoint pellet in same frame should upgrade over body hit")

	_cleanup_node(target)
	_cleanup_node(audio)


func test_exit_tree_disconnects_signals_and_test_scene_runs_cleanly() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)
	tree.root.remove_child(audio)
	Events.parry_succeeded.emit(null)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 50.0, true, false)
	_check(audio.parry_clang_count == 0 and audio.weakpoint_hit_count == 0, "Detached CombatAudio should not react to Events")
	audio.free()

	# Test scene instantiates and runs showcase cleanly with all three cue categories triggered.
	var scene: Node3D = CombatAudioTestScene.instantiate() as Node3D
	tree.root.add_child(scene)
	for _i: int in 4:
		await tree.process_frame
		await tree.physics_frame
	var scene_audio: CombatAudioScript = scene.get(&"combat_audio") as CombatAudioScript
	_check(scene_audio != null, "Test scene missing CombatAudio")
	if scene_audio != null:
		_check(scene_audio.parry_chime_count >= 1, "Test scene showcase did not trigger parry chime")
		_check(scene_audio.parry_clang_count >= 1, "Test scene showcase did not trigger parry clang")
		_check(scene_audio.weakpoint_hit_count >= 1, "Test scene showcase did not trigger weakpoint hit")
		_check(scene_audio.suppressed_weakpoint_count >= 7, "Test scene showcase did not demonstrate Volley coalescing")
		_check(scene_audio.body_hit_count >= 1, "Test scene showcase did not trigger body hit contrast")
	_cleanup_node(scene)


func test_claw_swipe_tell_chimes_once_at_the_claw() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	world.add_child(audio)
	var cues: Array[StringName] = []
	var players: Array[Node] = []
	audio.sound_played.connect(func(cue: StringName, _s: AudioStream, p: Node) -> void:
		cues.append(cue)
		players.append(p)
	)

	var claw: Node3D = _spawn_claw(world, Vector3(4.0, 0.0, -6.0))
	_check(bool(claw.call(&"start_combo_now")), "Claw should start its combo")
	_check(audio.parry_chime_count == 1, "A Claw tell should chime once, got %d" % audio.parry_chime_count)
	_check(cues.size() == 1 and cues[0] == CombatAudioScript.CUE_PARRY_CHIME, "Expected the parry_chime cue, got %s" % str(cues))
	var at_claw: bool = players.size() == 1 and players[0] is AudioStreamPlayer3D \
		and (players[0] as AudioStreamPlayer3D).global_position.distance_to(claw.global_position) < 0.01
	_check(at_claw, "The Claw chime should be a 3D voice at the Claw")
	for _i: int in 3:
		await tree.physics_frame
		await tree.process_frame
	_check(audio.parry_chime_count == 1, "Staying in the tell must not re-chime, got %d" % audio.parry_chime_count)

	await _cleanup_claw_world(world)


func test_claw_pack_tells_do_not_stack_and_spawned_claws_are_covered() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	# One Claw is already in the level before the controller, the rest are spawned after it.
	var early: Node3D = _spawn_claw(world, Vector3(-2.0, 0.0, -5.0))
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	world.add_child(audio)

	early.call(&"_enter_swipe_tell", 1)
	_check(audio.parry_chime_count == 1, "A Claw already in the level should chime, got %d" % audio.parry_chime_count)

	audio.step(0.2)
	var pack: Array[Node3D] = []
	for i: int in 3:
		pack.append(_spawn_claw(world, Vector3(float(i) * 2.0, 0.0, -5.0)))
	for claw: Node3D in pack:
		claw.call(&"_enter_swipe_tell", 1)
	_check(audio.parry_chime_count == 2, "Three tells in one frame should play one chime, got %d" % (audio.parry_chime_count - 1))

	audio.step(0.05)
	pack[1].call(&"_enter_swipe_tell", 2)
	_check(audio.parry_chime_count == 2, "A tell 0.05 s after a chime stays quiet, got %d" % audio.parry_chime_count)
	audio.step(0.06)
	pack[2].call(&"_enter_swipe_tell", 2)
	_check(audio.parry_chime_count == 3, "A tell 0.11 s after a chime should chime, got %d" % audio.parry_chime_count)

	# Leaving the tree (CombatFx parks its copy) and coming back keeps the Claws wired once.
	world.remove_child(audio)
	world.add_child(audio)
	audio.step(0.2)
	pack[0].call(&"_enter_swipe_tell", 2)
	_check(audio.parry_chime_count == 4, "Re-added controller should still chime once, got %d" % audio.parry_chime_count)

	await _cleanup_claw_world(world)


func _spawn_claw(world: Node3D, at: Vector3) -> Node3D:
	var claw: Node3D = ClawScene.instantiate() as Node3D
	claw.set(&"ai_enabled", false)
	claw.position = at
	world.add_child(claw)
	claw.set_physics_process(false)
	return claw


## Frees a test's world and the shared pools a real Claw leaves on the root.
func _cleanup_claw_world(world: Node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_cleanup_node(world)
	for _i: int in 2: # the token pool is added deferred
		await tree.process_frame
	for group: StringName in [&"enemy_attack_token_pool", &"enemy_audio_loop_pool"]:
		for pool: Node in tree.get_nodes_in_group(group):
			_cleanup_node(pool)


func test_attacker_with_own_parry_chime_gets_no_generic_chime() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	world.add_child(audio)

	var own := OwnChimeAttacker.new()
	world.add_child(own)
	var own_attack: AttackScript = AttackScript.new()
	own.add_child(own_attack)
	own_attack.arm()
	await tree.physics_frame
	await tree.process_frame
	_check(audio.parry_chime_count == 0, "Attacker with parry_chime must not get the generic chime, got %d" % audio.parry_chime_count)

	var plain := Node3D.new()
	world.add_child(plain)
	var plain_attack: AttackScript = AttackScript.new()
	plain.add_child(plain_attack)
	plain_attack.arm()
	await tree.physics_frame
	_check(audio.parry_chime_count == 1, "A plain armed attack must still chime once, got %d" % audio.parry_chime_count)

	_cleanup_node(world)


## #1845: the crouch arms the attack (so a bash can't interrupt it) but a parry does nothing yet; the
## whole leap gives one chime, when `parry_chime` fires.
func test_pouncer_leap_gives_one_chime_at_its_parry_chime_signal() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	world.add_child(audio)
	var voice: PouncerAudioScript = PouncerAudioScene.instantiate() as PouncerAudioScript
	world.add_child(voice)

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var target := Node3D.new()
	world.add_child(target)
	var pouncer: PouncerScript = PouncerScene.instantiate() as PouncerScript
	pouncer.position = Vector3(0.0, 0.0, -10.0)
	world.add_child(pouncer)
	pouncer.set_target(target)

	var signals := [0]
	var voice_chimes := [0]
	var chimes_before_signal := [-1]
	pouncer.parry_chime.connect(func(_in: float) -> void:
		signals[0] += 1
	)
	voice.sound_played.connect(func(cue: StringName, _p: Node, _player: AudioStreamPlayer3D) -> void:
		if cue == &"chime":
			voice_chimes[0] += 1
	)
	await tree.physics_frame

	_check(pouncer.start_crouch(), "Pouncer should start its crouch")
	for _i: int in 4:
		await tree.physics_frame
		await tree.process_frame
	_check(pouncer.leap_attack.is_live(), "The crouch must still arm leap_attack")
	_check(audio.parry_chime_count == 0, "The crouch must play no CombatAudio chime, got %d" % audio.parry_chime_count)

	for _i: int in 200:
		if signals[0] == 0:
			chimes_before_signal[0] = audio.parry_chime_count + voice_chimes[0]
		await tree.physics_frame
		await tree.process_frame
		if pouncer.get_state() == PouncerScript.State.RECOVERY:
			break
	_check(signals[0] == 1, "Expected one parry_chime signal, got %d" % signals[0])
	_check(chimes_before_signal[0] == 0, "No chime may sound before parry_chime, got %d" % chimes_before_signal[0])
	var total: int = audio.parry_chime_count + voice_chimes[0]
	_check(total == 1, "A whole leap must give one chime, got %d" % total)

	_cleanup_node(world)


func _cleanup_node(node: Node) -> void:
	if is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
