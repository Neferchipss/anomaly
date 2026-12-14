extends RefCounted
## #798: every shipped piece has at most 6 static omni / spot lights, all fading with distance and
## shadowless; script-made effect lights (group `effect_light`) exist only while their effect runs.

const MAX_STATIC := 6
const FADE_BEGIN_M := 25.0
const FADE_LENGTH_M := 10.0
## Lights owned by these folders belong to other lanes (pickup glows, secret pockets): they count
## toward the cap but this test does not ask them to fade.
const FOREIGN := ["res://pickups/", "res://systems/"]
## Left exactly as it was at the owner's request (#798): its lamps keep no fade. The cap and the
## no-shadow rule still apply to it.
const NO_FADE_CHECK := ["l2_a2_hanging_derrick.tscn"]
const VentScene := preload("res://levels/props/furnace_vent.tscn")
const HallScene := preload("res://levels/level5/l5_boss_heart.tscn")
const CoreScene := preload("res://enemies/boss/boss_core.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _add(scene: PackedScene) -> Node:
	var inst: Node = scene.instantiate()
	_tree().root.add_child(inst)
	await _tree().process_frame
	await _tree().process_frame
	return inst


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _lights(root: Node) -> Array[Light3D]:
	var out: Array[Light3D] = []
	for n: Node in root.find_children("*", "Light3D", true, false):
		if (n is OmniLight3D or n is SpotLight3D) and not _in_own_view(n, root):
			out.append(n as Light3D)
	return out


## A view with its own 3D world (the pause menu's gun) never lights the level.
func _in_own_view(light: Node, root: Node) -> bool:
	var n: Node = light.get_parent()
	while n != null and n != root:
		if n is SubViewport and (n as SubViewport).own_world_3d:
			return true
		n = n.get_parent()
	return false


func _effect_lights(root: Node) -> int:
	return _lights(root).filter(func(l: Light3D) -> bool: return l.is_in_group(&"effect_light")).size()


func _is_foreign(light: Node, root: Node) -> bool:
	var n: Node = light
	while n != null and n != root:
		var path: String = n.scene_file_path
		if n.get_script() != null:
			path += " " + (n.get_script() as Script).resource_path
		for prefix: String in FOREIGN:
			if path.contains(prefix):
				return true
		n = n.get_parent()
	return false


func _pieces() -> Array[String]:
	var out: Array[String] = []
	for sub: String in DirAccess.get_directories_at("res://levels"):
		if not sub.begins_with("level"):
			continue
		for f: String in DirAccess.get_files_at("res://levels/%s" % sub):
			var piece: bool = f.begins_with("l") and f.length() > 2 and f[1].is_valid_int() and f[2] == "_"
			if piece and f.ends_with(".tscn") and not ("proof" in f):
				out.append("res://levels/%s/%s" % [sub, f])
	return out


func test_every_piece_has_at_most_six_static_lights_that_fade_and_cast_no_shadow() -> void:
	var pieces := _pieces()
	if pieces.size() < 20:
		fail("only %d pieces found: the collection is broken" % pieces.size())
	for path: String in pieces:
		var inst: Node = await _add(load(path) as PackedScene)
		var static_count := 0
		for light: Light3D in _lights(inst):
			if light.is_in_group(&"effect_light"):
				continue
			static_count += 1
			if _is_foreign(light, inst):
				continue
			var where: String = "%s %s" % [path.get_file(), inst.get_path_to(light)]
			if light.shadow_enabled:
				fail("%s casts shadows" % where)
			if path.get_file() in NO_FADE_CHECK:
				continue
			if not light.distance_fade_enabled:
				fail("%s has no distance fade" % where)
				continue
			var reach: float = (light as OmniLight3D).omni_range if light is OmniLight3D else (light as SpotLight3D).spot_range
			# 25 m; a light reaching further than that may fade later, never before it is past its own reach.
			var begin: float = light.distance_fade_begin
			if not (is_equal_approx(begin, FADE_BEGIN_M) or begin >= reach + FADE_BEGIN_M):
				fail("%s fades from %.1f m (reach %.1f), want %.0f" % [where, begin, reach, FADE_BEGIN_M])
			if not is_equal_approx(light.distance_fade_length, FADE_LENGTH_M):
				fail("%s fades over %.1f m, want %.0f" % [where, light.distance_fade_length, FADE_LENGTH_M])
		if static_count > MAX_STATIC:
			fail("%s has %d static lights, budget %d" % [path.get_file(), static_count, MAX_STATIC])
		_free(inst)


func test_vent_lamp_exists_only_while_it_tells_or_blows() -> void:
	var vent: FurnaceVent = await _add(VentScene) as FurnaceVent
	vent.set_physics_process(false)
	for phase: int in [FurnaceVent.Phase.IDLE, FurnaceVent.Phase.TELL, FurnaceVent.Phase.ACTIVE, FurnaceVent.Phase.COOLDOWN, FurnaceVent.Phase.IDLE]:
		vent.set_phase(phase, 0.0)
		vent.step(0.05)
		var want: int = 1 if phase in [FurnaceVent.Phase.TELL, FurnaceVent.Phase.ACTIVE] else 0
		if _effect_lights(vent) != want or _lights(vent).size() != want:
			fail("vent phase %d: %d lamps, want %d" % [phase, _lights(vent).size(), want])
	_free(vent)


func test_boss_hall_geysers_share_one_lamp_only_in_phase_two() -> void:
	var stage: BossHeartStage = await _add(HallScene) as BossHeartStage
	stage.set_process(false)
	if _effect_lights(stage) != 0:
		fail("boss hall at rest has %d effect lamps" % _effect_lights(stage))
	stage.start_phase(2)
	var seen := 0
	for i: int in 200:
		stage.step(0.1)
		var n: int = stage.find_children("GeyserGlow", "OmniLight3D", true, false).size()
		if n > 1:
			fail("%d geyser lamps at once" % n)
			break
		seen = maxi(seen, n)
	if seen != 1:
		fail("no geyser lamp during phase 2")
	stage.start_phase(3)
	stage.step(0.1)
	if not stage.find_children("GeyserGlow", "OmniLight3D", true, false).is_empty():
		fail("the geyser lamp stays after phase 2")
	_free(stage)


func test_core_lamps_exist_only_while_an_attack_glows_and_bolts_share_one() -> void:
	var core: BossCore = await _add(CoreScene) as BossCore
	core.set_physics_process(false)
	if not _lights(core).is_empty():
		fail("boss core at rest has %d lamps" % _lights(core).size())
	core.call(&"_set_glow", Color.WHITE, 1.0, 3.0)
	if _effect_lights(core) != 1:
		fail("no tell lamp while glowing")
	core.call(&"_set_glow", Color.WHITE, 0.5, 0.0)
	if not _lights(core).is_empty():
		fail("tell lamp stays after the attack")
	var target := Node3D.new()
	_tree().root.add_child(target)
	target.global_position = Vector3(0.0, 1.0, 20.0)
	core.set_target(target)
	var bolts: Array[Node] = []
	core.bolt_fired.connect(func(b: Node3D) -> void: bolts.append(b))
	core.call(&"_launch_bolt")
	core.call(&"_launch_bolt")
	var lamps := 0
	for bolt: Node in bolts:
		lamps += _lights(bolt).size()
	if bolts.size() != 2 or lamps != 1:
		fail("%d bolts carry %d lamps, want 2 bolts and 1 lamp" % [bolts.size(), lamps])
	for bolt: Node in bolts:
		_free(bolt)
	_free(target)
	_free(core)
