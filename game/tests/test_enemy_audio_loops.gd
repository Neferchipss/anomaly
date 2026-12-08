extends RefCounted
## Headless tests for enemy positional presence loops (#231):
## - Jackal Claw and Jackal Pouncer each automatically start a distinct positional mono loop on SFX bus
## - Loops stop immediately on death (direct kill & Pouncer bottle-burst corkscrew kill) and free their slot
## - Eight simultaneous enemies stay capped by `Tune.data.enemy_audio_max_loops` with type diversity & handoff
## - Interactive proof scene loads cleanly and stages 8 enemies under the cap

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const SynthScript := preload("res://enemies/base/enemy_audio_synth.gd")
const PoolScript := preload("res://enemies/base/enemy_audio_loop_pool.gd")
const PresenceScript := preload("res://enemies/base/enemy_presence_audio.gd")
const TokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
const PROOF_SCENE := "res://enemies/base/proof/enemy_audio_proof.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_claw_and_pouncer_start_distinct_positional_loops() -> void:
	var root := _make_arena()
	var pool: PoolScript = root.get_node(^"EnemyAudioLoopPool") as PoolScript
	var listener := Node3D.new()
	listener.position = Vector3.ZERO
	root.add_child(listener)
	pool.set_listener_override(listener)

	var claw: Node3D = _spawn(ClawScene, root, pool, Vector3(-3.0, 0.0, 3.0))
	var pouncer: Node3D = _spawn(PouncerScene, root, pool, Vector3(3.0, 0.0, 3.0))
	await _physics_frames(2)

	var claw_audio: PresenceScript = claw.call(&"get_presence_audio") as PresenceScript
	var pouncer_audio: PresenceScript = pouncer.call(&"get_presence_audio") as PresenceScript
	if claw_audio == null or pouncer_audio == null:
		fail("Claw and Pouncer must each have an EnemyPresenceAudio (AudioStreamPlayer3D) child")
		_cleanup(root)
		return

	if not (claw_audio is AudioStreamPlayer3D) or not (pouncer_audio is AudioStreamPlayer3D):
		fail("presence audio nodes must be positional AudioStreamPlayer3D")
	if not bool(claw.call(&"is_presence_audio_playing")) or not claw_audio.playing:
		fail("JackalClaw presence loop did not start automatically")
	if not bool(pouncer.call(&"is_presence_audio_playing")) or not pouncer_audio.playing:
		fail("JackalPouncer presence loop did not start automatically")

	if claw_audio.get_cue_id() != SynthScript.CUE_JACKAL_CLAW:
		fail("expected Claw cue_id jackal_claw, got %s" % claw_audio.get_cue_id())
	if pouncer_audio.get_cue_id() != SynthScript.CUE_JACKAL_POUNCER:
		fail("expected Pouncer cue_id jackal_pouncer, got %s" % pouncer_audio.get_cue_id())
	if claw_audio.stream == pouncer_audio.stream:
		fail("Claw and Pouncer must not share the same audio stream")

	# Verify 3D spatialization config and named SFX bus routing.
	for audio: PresenceScript in [claw_audio, pouncer_audio]:
		if audio.attenuation_model != AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE:
			fail("%s must use inverse-distance 3D attenuation" % audio.get_cue_id())
		if not is_equal_approx(audio.max_distance, Tune.data.enemy_audio_loop_max_distance_m):
			fail("%s max_distance %.1f != Tune.data %.1f" % [
				audio.get_cue_id(), audio.max_distance, Tune.data.enemy_audio_loop_max_distance_m
			])
		if String(audio.bus).to_lower() != "sfx":
			fail("%s expected SFX bus, got %s" % [audio.get_cue_id(), audio.bus])

	# Verify synthesized PCM quality: mono, LOOP_FORWARD, clip-free, seamless, and spectrally distinct.
	var claw_wav: AudioStreamWAV = claw_audio.stream as AudioStreamWAV
	var pouncer_wav: AudioStreamWAV = pouncer_audio.stream as AudioStreamWAV
	var claw_info: Dictionary = SynthScript.analyze_stream(claw_wav)
	var pouncer_info: Dictionary = SynthScript.analyze_stream(pouncer_wav)
	for label: String in ["claw", "pouncer"]:
		var info: Dictionary = claw_info if label == "claw" else pouncer_info
		if bool(info["stereo"]):
			fail("%s presence loop must be mono for 3D spatialization" % label)
		if int(info["loop_mode"]) != AudioStreamWAV.LOOP_FORWARD:
			fail("%s presence loop must set LOOP_FORWARD" % label)
		if int(info["loop_end"]) != int(info["sample_count"]) or int(info["sample_count"]) <= 0:
			fail("%s loop_end (%d) must match sample_count (%d)" % [label, info["loop_end"], info["sample_count"]])
		if float(info["rms"]) < 0.05:
			fail("%s presence loop is effectively silent (rms=%.4f)" % [label, info["rms"]])
		if float(info["peak"]) > 0.95:
			fail("%s presence loop clips headroom (peak=%.3f)" % [label, info["peak"]])
		if float(info["seam_delta"]) > float(info["max_step"]) + 0.02:
			fail("%s presence loop seam jump (%.3f) exceeded normal max sample step (%.3f)" % [
				label, info["seam_delta"], info["max_step"]
			])

	var claw_zcr: float = float(claw_info["zero_crossing_hz"])
	var pouncer_zcr: float = float(pouncer_info["zero_crossing_hz"])
	if pouncer_zcr < claw_zcr * 2.0:
		fail("expected clear spectral contrast (Pouncer ZCR %.1f Hz >= 2x Claw ZCR %.1f Hz)" % [pouncer_zcr, claw_zcr])

	_cleanup(root)


func test_loops_stop_immediately_on_death_including_corkscrew() -> void:
	var root := _make_arena()
	var pool: PoolScript = root.get_node(^"EnemyAudioLoopPool") as PoolScript
	var listener := Node3D.new()
	root.add_child(listener)
	pool.set_listener_override(listener)

	var claw: Node3D = _spawn(ClawScene, root, pool, Vector3(-2.0, 0.0, 3.0))
	var pouncer: Node3D = _spawn(PouncerScene, root, pool, Vector3(2.0, 0.0, 3.0))
	await _physics_frames(2)

	var claw_audio: PresenceScript = claw.call(&"get_presence_audio") as PresenceScript
	var pouncer_audio: PresenceScript = pouncer.call(&"get_presence_audio") as PresenceScript
	if not bool(claw.call(&"is_presence_audio_playing")) or not bool(pouncer.call(&"is_presence_audio_playing")):
		fail("both Claw and Pouncer should be looping before death")

	# Check that audio is already stopped by the time `died` emits.
	var playing_at_died_signal := [true]
	claw.connect(&"died", func(_src: Node, _wp: bool) -> void:
		playing_at_died_signal[0] = claw_audio.playing or bool(claw.call(&"is_presence_audio_playing"))
	)
	claw.call(&"apply_damage", 9999.0, null, false)
	if playing_at_died_signal[0]:
		fail("JackalClaw presence loop must stop before `died` emits")
	if claw_audio.playing or claw_audio.is_loop_active() or claw_audio.is_registered():
		fail("dead JackalClaw loop must be stopped and unregistered")

	# Direct kill on Pouncer stops its loop immediately.
	pouncer.call(&"apply_damage", 9999.0, null, false)
	if pouncer_audio.playing or pouncer_audio.is_loop_active() or pouncer_audio.is_registered():
		fail("dead JackalPouncer loop must be stopped and unregistered")

	# Deferred corkscrew bottle-burst death on a second Pouncer must also stop the loop on death.
	var cork_pouncer: Node3D = _spawn(PouncerScene, root, pool, Vector3(0.0, 0.0, -6.0))
	cork_pouncer.set(&"ai_enabled", true)
	await _physics_frames(2)
	var cork_audio: PresenceScript = cork_pouncer.call(&"get_presence_audio") as PresenceScript
	if not bool(cork_pouncer.call(&"is_presence_audio_playing")):
		fail("corkscrew Pouncer should start looping")
	var prev_speed: float = Tune.data.pouncer_corkscrew_speed
	Tune.data.pouncer_corkscrew_speed = 0.0
	cork_pouncer.call(&"start_crouch")
	cork_pouncer.find_child("BottleR", true, false).call(&"apply_damage", 1.0, null)
	Tune.data.pouncer_corkscrew_speed = prev_speed
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	await _physics_frames(int(Tune.data.pouncer_corkscrew_s * 60.0) + 6)
	if not bool(cork_pouncer.get(&"is_dead")):
		fail("corkscrew Pouncer should have exploded and died")
	if cork_audio.playing or cork_audio.is_loop_active():
		fail("corkscrew-killed JackalPouncer loop must stop on death")

	_cleanup(root)


func test_eight_enemies_respect_tune_cap_diversity_and_death_handoff() -> void:
	var root := _make_arena()
	var pool: PoolScript = root.get_node(^"EnemyAudioLoopPool") as PoolScript
	var listener := Node3D.new()
	listener.position = Vector3.ZERO
	root.add_child(listener)
	pool.set_listener_override(listener)

	var orig_cap: int = Tune.data.enemy_audio_max_loops
	if orig_cap <= 0 or orig_cap >= 8:
		fail("expected Tune.data.enemy_audio_max_loops in 1..7 for 8-enemy readability, got %d" % orig_cap)

	# Spawn 8 enemies: 5 Claws closer (3..7 m) and 3 Pouncers slightly farther (8..12 m).
	# Type-diversity rule must ensure at least 1 Pouncer stays audible inside the cap even behind 5 Claws.
	var enemies: Array[Node3D] = []
	for i: int in 5:
		enemies.append(_spawn(ClawScene, root, pool, Vector3(0.0, 0.0, 3.0 + float(i))))
	for i: int in 3:
		enemies.append(_spawn(PouncerScene, root, pool, Vector3(0.0, 0.0, 8.0 + float(i) * 2.0)))
	pool.refresh()
	await _physics_frames(2)

	if pool.get_registered_count() != 8:
		fail("expected 8 registered loops, got %d" % pool.get_registered_count())
	if pool.get_active_count() != orig_cap:
		fail("expected active loop count == cap (%d), got %d" % [orig_cap, pool.get_active_count()])

	var playing_count: int = _count_actually_playing(enemies)
	if playing_count != orig_cap:
		fail("expected exactly %d AudioStreamPlayer3D nodes playing across 8 enemies, got %d" % [orig_cap, playing_count])

	if orig_cap >= 2:
		if pool.get_active_count_for_cue(SynthScript.CUE_JACKAL_CLAW) < 1:
			fail("expected at least 1 active Claw loop in mixed 8-enemy pack")
		if pool.get_active_count_for_cue(SynthScript.CUE_JACKAL_POUNCER) < 1:
			fail("expected type diversity: at least 1 active Pouncer loop even when 5 Claws are closer")

	# Kill the closest active enemy -> its loop stops immediately and a waiting capped enemy takes the slot.
	var first_active: Node3D = null
	for e: Node3D in enemies:
		if bool(e.call(&"is_presence_audio_playing")):
			first_active = e
			break
	if first_active == null:
		fail("no active enemy found to test death handoff")
	else:
		var was_playing_set: Array[Node3D] = []
		for e: Node3D in enemies:
			if bool(e.call(&"is_presence_audio_playing")):
				was_playing_set.append(e)
		first_active.call(&"apply_damage", 9999.0, null, false)
		if bool(first_active.call(&"is_presence_audio_playing")):
			fail("killed enemy must stop looping immediately")
		if pool.get_active_count() != orig_cap or _count_actually_playing(enemies) != orig_cap:
			fail("killing 1 of 8 enemies should hand the freed slot to a waiting enemy (cap=%d, got=%d)" % [
				orig_cap, pool.get_active_count()
			])
		var promoted_new: bool = false
		for e: Node3D in enemies:
			if bool(e.call(&"is_presence_audio_playing")) and not was_playing_set.has(e):
				promoted_new = true
				break
		if not promoted_new:
			fail("expected a previously capped waiting enemy to be promoted when an active enemy died")

	# Lowering `Tune.data.enemy_audio_max_loops` dynamically must immediately enforce the new cap.
	Tune.data.enemy_audio_max_loops = 2
	pool.refresh()
	if pool.get_active_count() != 2 or _count_actually_playing(enemies) != 2:
		fail("lowering Tune.data.enemy_audio_max_loops to 2 should cap active loops at 2, got %d" % pool.get_active_count())

	# Killing all remaining enemies brings active loops cleanly down to 0.
	for e: Node3D in enemies:
		if bool(e.call(&"is_alive")):
			e.call(&"apply_damage", 9999.0, null, false)
	if pool.get_active_count() != 0 or _count_actually_playing(enemies) != 0:
		fail("all loops must be silent once all 8 enemies are dead (got %d)" % pool.get_active_count())

	Tune.data.enemy_audio_max_loops = orig_cap
	_cleanup(root)


func test_proof_scene_loads_and_stages_eight_capped_enemies() -> void:
	if not ResourceLoader.exists(PROOF_SCENE):
		fail("%s does not exist" % PROOF_SCENE)
		return
	var tree := Engine.get_main_loop() as SceneTree
	var inst: Node = (load(PROOF_SCENE) as PackedScene).instantiate()
	tree.root.add_child(inst)
	await _physics_frames(3)

	var enemies: Array = inst.get(&"staged_enemies") as Array
	var proof_pool: PoolScript = inst.get(&"pool") as PoolScript
	if enemies.size() != 8:
		fail("proof scene should stage 8 enemies, got %d" % enemies.size())
	if proof_pool == null:
		fail("proof scene missing EnemyAudioLoopPool")
	else:
		if proof_pool.get_active_count() != Tune.data.enemy_audio_max_loops:
			fail("proof scene active loops (%d) != Tune.data.enemy_audio_max_loops (%d)" % [
				proof_pool.get_active_count(), Tune.data.enemy_audio_max_loops
			])
		if proof_pool.get_active_count_for_cue(SynthScript.CUE_JACKAL_CLAW) < 1:
			fail("proof scene should have at least 1 active Claw loop")
		if proof_pool.get_active_count_for_cue(SynthScript.CUE_JACKAL_POUNCER) < 1:
			fail("proof scene should have at least 1 active Pouncer loop")
	if not bool(inst.get(&"death_stop_verified")) or not bool(inst.get(&"death_handoff_verified")):
		fail("proof scene self-check for death stop + slot handoff did not pass")

	inst.get_parent().remove_child(inst)
	inst.free()


## Enemies saved inside a level ready while the level is still blocked for `add_child()`.
func test_enemies_placed_in_a_level_share_one_capped_pool() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for p: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		p.free()
	var previous_scene: Node = tree.current_scene
	var level := Node3D.new()
	# Matches engine startup, where the level is already `current_scene` when its children ready.
	level.tree_entered.connect(func() -> void: tree.current_scene = level)
	var enemies: Array[Node3D] = []
	for i: int in 8:
		var enemy: Node3D = ClawScene.instantiate() as Node3D
		enemy.set(&"ai_enabled", false)
		enemy.position = Vector3(float(i), 0.0, 3.0)
		level.add_child(enemy)
		enemies.append(enemy)
	tree.root.add_child(level)
	await _physics_frames(3)

	var pools: int = tree.get_nodes_in_group(PoolScript.POOL_GROUP).size()
	if pools != 1:
		fail("expected exactly 1 pool in the tree for a pre-built level, got %d" % pools)
	var playing_count: int = _count_actually_playing(enemies)
	if playing_count != Tune.data.enemy_audio_max_loops:
		fail("pre-built level should play %d loops, got %d" % [Tune.data.enemy_audio_max_loops, playing_count])

	if previous_scene != null:
		tree.current_scene = previous_scene
	_cleanup(level)


func _make_arena() -> Node3D:
	_reset_pools()
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	root.name = "EnemyAudioTestArena"
	var pool := PoolScript.new()
	pool.name = "EnemyAudioLoopPool"
	root.add_child(pool)
	var token_pool := TokenPoolScript.new()
	token_pool.name = "AttackTokenPool"
	token_pool.allow_when_no_camera = true
	root.add_child(token_pool)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _spawn(scene: PackedScene, root: Node3D, pool: PoolScript, at: Vector3) -> Node3D:
	var enemy: Node3D = scene.instantiate() as Node3D
	enemy.set(&"ai_enabled", false)
	enemy.set(&"auto_cleanup_on_death", false)
	enemy.position = at
	root.add_child(enemy)
	enemy.call(&"set_audio_loop_pool", pool)
	return enemy


func _count_actually_playing(enemies: Array[Node3D]) -> int:
	var count: int = 0
	for e: Node3D in enemies:
		if not is_instance_valid(e):
			continue
		var pa: PresenceScript = e.call(&"get_presence_audio") as PresenceScript
		if pa != null and pa.playing:
			count += 1
	return count


func _reset_pools() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for p: Node in tree.get_nodes_in_group(TokenPoolScript.POOL_GROUP):
		p.call(&"clear_all")
	for p: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		p.call(&"clear_all")


func _cleanup(root: Node) -> void:
	_reset_pools()
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _physics_frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
