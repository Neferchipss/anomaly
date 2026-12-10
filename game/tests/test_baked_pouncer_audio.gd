extends RefCounted
## Headless tests for #786: the Pouncer, the combat cues and the weapons play baked files, so no sound
## is synthesized at level load or mid-fight. A synthesized stream has no `resource_path`; a baked one
## is loaded from `res://audio/sfx/`, so "every stream played is a file" is the zero-synthesis proof.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const PouncerAudioScene := preload("res://audio/jackal_pouncer_audio.tscn")
const PouncerAudioScript := preload("res://audio/jackal_pouncer_audio.gd")
const CombatAudioScene := preload("res://audio/combat_audio.tscn")
const CombatAudioScript := preload("res://audio/combat_audio.gd")
const WeaponAudioScript := preload("res://audio/weapons/weapon_audio.gd")
const WhistleScript := preload("res://enemies/jackal_pouncer/pouncer_whistle.gd")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _is_baked(stream: AudioStream) -> bool:
	return stream != null and stream.resource_path.begins_with("res://audio/sfx/")


func test_scripts_never_call_a_synth_build() -> void:
	var rx := RegEx.new()
	rx.compile("\\.(build\\w*)\\(")
	for path: String in [
			"res://audio/jackal_pouncer_audio.gd", "res://audio/combat_audio.gd",
			"res://audio/weapons/weapon_audio.gd", "res://enemies/jackal_pouncer/pouncer_whistle.gd"]:
		var text: String = FileAccess.get_file_as_string(path)
		_check(not text.contains("_sfx_synth"), "%s still references a *_sfx_synth script" % path)
		var body: String = text.substr(text.find("func play_rising")) if path.ends_with("pouncer_whistle.gd") else text
		_check(rx.search(body) == null, "%s calls a build*() synth" % path)


func test_whistle_for_any_tell_length_is_one_of_three_baked_streams() -> void:
	var audio: PouncerAudioScript = PouncerAudioScene.instantiate()
	var seen: Dictionary = {}
	for d: float in [0.2, 0.35, 0.5, 0.6, 0.7, 0.8, 0.85, 1.0, 1.4, 3.0]:
		var wav: AudioStreamWAV = audio.get_whistle_stream(d)
		_check(_is_baked(wav), "whistle for %.2f s is not a baked file" % d)
		seen[wav.resource_path] = true
		_check(WhistleScript.nearest_whistle(d) == wav, "Pouncer's own placeholder whistle differs for %.2f s" % d)
	_check(seen.size() == 3, "expected exactly 3 baked whistles, got %d" % seen.size())
	_check(audio.get_whistle_stream(0.7).get_length() > 0.65 and audio.get_whistle_stream(0.7).get_length() < 0.75,
		"the normal whistle must match the 0.7 s tune tell")
	_check(audio.get_whistle_stream(Tune.data.pouncer_tell_s).resource_path.ends_with("whistle_normal.wav"),
		"today's tune tell must use the normal whistle")
	audio.free()


func test_pouncer_plays_three_tells_of_different_lengths_with_only_baked_streams() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	tree.root.add_child(world)
	await tree.process_frame
	var audio: PouncerAudioScript = PouncerAudioScene.instantiate()
	var played: Array[AudioStream] = []
	audio.sound_played.connect(func(_cue: StringName, _p: Node, player: AudioStreamPlayer3D) -> void:
		played.append(player.stream))
	world.add_child(audio)
	await tree.process_frame
	var pouncer: PouncerScript = PouncerScene.instantiate()
	pouncer.ai_enabled = false
	pouncer.position = Vector3(0.0, 0.0, 10.0)
	world.add_child(pouncer)
	var pool: Node = pouncer.get_attack_token_pool()
	if pool != null:
		pool.set(&"allow_when_no_camera", true)
	await tree.physics_frame
	var tune_tell: float = Tune.data.pouncer_tell_s
	var ticks_before: int = Time.get_ticks_usec()
	for tell: float in [0.5, tune_tell, 1.0]:
		Tune.data.pouncer_tell_s = tell
		_check(pouncer.start_crouch(), "crouch %.2f did not start" % tell)
		await tree.physics_frame
		pouncer.call(&"_enter", PouncerScript.State.ORBIT, 0.1)
		if pool != null:
			pool.call(&"clear_all")
	Tune.data.pouncer_tell_s = tune_tell
	var elapsed_ms: float = float(Time.get_ticks_usec() - ticks_before) / 1000.0
	_check(played.size() >= 3, "expected 3 whistles, got %d" % played.size())
	for stream: AudioStream in played:
		_check(_is_baked(stream), "a played stream was synthesized (no file behind it)")
	var placeholder := pouncer.get_node_or_null("Whistle") as AudioStreamPlayer3D
	_check(placeholder == null or _is_baked(placeholder.stream), "the Pouncer's own placeholder whistle was synthesized")
	print("3 tells of different lengths took %.1f ms (no synthesis)" % elapsed_ms)
	if pool != null:
		pool.call(&"clear_all")
	world.get_parent().remove_child(world)
	world.free()


func test_pouncer_audio_and_combat_audio_load_baked_streams() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var t0: int = Time.get_ticks_usec()
	var pouncer_audio: PouncerAudioScript = PouncerAudioScene.instantiate()
	tree.root.add_child(pouncer_audio)
	await tree.process_frame
	var t1: int = Time.get_ticks_usec()
	var combat: CombatAudioScript = CombatAudioScene.instantiate()
	tree.root.add_child(combat)
	await tree.process_frame
	var t2: int = Time.get_ticks_usec()
	_check(_is_baked(pouncer_audio.get_hiss_stream()), "hiss is not a baked file")
	_check(pouncer_audio.get_hiss_stream().loop_mode == AudioStreamWAV.LOOP_FORWARD, "the baked hiss must loop")
	for cue: StringName in [&"chime", &"whoosh", &"landing", &"parried", &"burst", &"death"]:
		_check(_is_baked(pouncer_audio.get_stream(cue)), "pouncer cue %s is not a baked file" % cue)
	for cue: StringName in [CombatAudioScript.CUE_PARRY_CLANG, CombatAudioScript.CUE_PARRY_CHIME,
			CombatAudioScript.CUE_WEAKPOINT_HIT, CombatAudioScript.CUE_RAGE_WEAKPOINT_HIT, CombatAudioScript.CUE_BODY_HIT]:
		_check(_is_baked(combat.get_stream(cue)), "combat cue %s is not a baked file" % cue)
	print("pouncer audio setup %.1f ms, combat audio setup %.1f ms (baked)" % [
		float(t1 - t0) / 1000.0, float(t2 - t1) / 1000.0])
	tree.root.remove_child(pouncer_audio)
	pouncer_audio.free()
	tree.root.remove_child(combat)
	combat.free()


func test_weapon_audio_resolves_every_cue_to_a_file_on_disk() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var weapons: WeaponAudioScript = WeaponAudioScript.new()
	tree.root.add_child(weapons)
	await tree.process_frame
	var keys: Array[StringName] = []
	for key: StringName in WeaponAudioScript.TAKE_IDS:
		keys.append(key)
	for mode: StringName in WeaponAudioScript.RELOAD_TAKE_IDS:
		keys.append(StringName("reload_%s" % mode))
	for key: StringName in keys:
		var takes: Array = weapons.get_takes(key)
		_check(not takes.is_empty(), "weapon cue %s has no take" % key)
		for take: Variant in takes:
			var path: String = (take as AudioStream).resource_path
			_check(path.begins_with(WeaponAudioScript.TAKE_DIR) and FileAccess.file_exists(path),
				"weapon cue %s take %s is not a file on disk" % [key, path])
	_check(weapons.get_missing_cues().is_empty(), "weapon audio reports missing cues: %s" % [weapons.get_missing_cues()])
	tree.root.remove_child(weapons)
	weapons.free()
