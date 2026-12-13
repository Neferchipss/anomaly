extends RefCounted
## #738: the HUD mounts the mode crosshair, and the old dot is gone.
## #1723: the weapon audio lives on the gun only, so HUD plus gun hold one and a shot plays once.

const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const GUN_SCENE := preload("res://weapons/multi_f/multi_f.tscn")
const CrosshairScript := preload("res://ui/crosshair/crosshair.gd")
const WeaponAudioScript := preload("res://audio/weapons/weapon_audio.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD_SCENE.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	return hud


func _despawn(hud: Node) -> void:
	hud.get_parent().remove_child(hud)
	hud.free()


func _find_all(node: Node, out: Dictionary) -> void:
	var script: Script = node.get_script() as Script
	if script != null:
		if script.resource_path == "res://ui/hud/crosshair.gd":
			out["dot"] = int(out.get("dot", 0)) + 1
		if node is CrosshairScript:
			out["crosshair"] = int(out.get("crosshair", 0)) + 1
		if node is WeaponAudioScript:
			out["audio"] = int(out.get("audio", 0)) + 1
	for c: Node in node.get_children():
		_find_all(c, out)


func _spawn_gun() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var gun: Node = GUN_SCENE.instantiate()
	tree.root.add_child(gun)
	await tree.process_frame
	return gun


func _audio_nodes(node: Node, out: Array) -> void:
	if node is WeaponAudioScript:
		out.append(node)
	for c: Node in node.get_children():
		_audio_nodes(c, out)


func test_hud_mounts_one_crosshair_no_audio_no_dot() -> void:
	var hud: Node = await _spawn()
	var counts: Dictionary = {}
	_find_all(hud, counts)
	if int(counts.get("crosshair", 0)) != 1:
		fail("expected exactly 1 crosshair scene, got %s" % counts.get("crosshair", 0))
	if int(counts.get("audio", 0)) != 0:
		fail("the HUD should hold no weapon audio (the gun has it), got %s" % counts.get("audio", 0))
	if int(counts.get("dot", 0)) != 0:
		fail("old static dot crosshair script is still in the HUD")
	_despawn(hud)


func test_hud_and_gun_play_each_shot_once() -> void:
	var hud: Node = await _spawn()
	var gun: Node = await _spawn_gun()
	var nodes: Array = []
	_audio_nodes(hud, nodes)
	_audio_nodes(gun, nodes)
	if nodes.size() != 1:
		fail("expected exactly 1 weapon audio node across HUD and gun, got %s" % nodes.size())
	var before: int = 0
	for a: WeaponAudioScript in nodes:
		before += a.get_play_count()
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	var after: int = 0
	for a: WeaponAudioScript in nodes:
		after += a.get_play_count()
	if after != before + 1:
		fail("one shot should play one sound, played %s" % (after - before))
	_despawn(gun)
	_despawn(hud)


func test_each_mode_plays_a_stream() -> void:
	var hud: Node = await _spawn_gun()
	var audio: WeaponAudioScript = _first(hud, WeaponAudioScript) as WeaponAudioScript
	if audio == null:
		fail("no weapon audio on the gun")
		_despawn(hud)
		return
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		var before: int = audio.get_play_count()
		Events.weapon_fired.emit(mode, Vector3.ZERO, Vector3.FORWARD)
		if audio.get_play_count() != before + 1 or audio.get_last_played_stream() == null:
			fail("no shot sound for mode %s" % mode)
		else:
			print("shot sound: ", mode, " -> ", audio.get_last_played_stream().resource_path, " pitch ", audio.get_last_played_pitch())
	var sw_before: int = audio.get_switch_play_count()
	Events.weapon_mode_changed.emit(&"rifle")
	Events.weapon_mode_changed.emit(&"volley")
	if audio.get_switch_play_count() <= sw_before:
		fail("no mode-switch clack")
	_despawn(hud)


func test_markers_differ() -> void:
	var hud: Node = await _spawn()
	var ch: CrosshairScript = _first(hud, CrosshairScript) as CrosshairScript
	if ch == null:
		fail("no crosshair in HUD")
		_despawn(hud)
		return
	var seen: Array = []
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 30.0, false, false)
	seen.append(ch.hit_marker_kind)
	ch._process(1.0)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	seen.append(ch.hit_marker_kind)
	ch._process(1.0)
	Events.enemy_killed.emit(null, false)
	seen.append(ch.hit_marker_kind)
	if seen[0] == seen[1] or seen[1] == seen[2] or seen[0] == seen[2] or seen.has(CrosshairScript.HitMarkerKind.NONE):
		fail("body / weakpoint / kill markers not distinct: %s" % [seen])
	_despawn(hud)


func _first(node: Node, script: Script) -> Node:
	if is_instance_of(node, script):
		return node
	for c: Node in node.get_children():
		var r: Node = _first(c, script)
		if r != null:
			return r
	return null
