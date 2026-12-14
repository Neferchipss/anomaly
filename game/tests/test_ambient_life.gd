extends RefCounted
## The world moves (#2079): every level has one ambient layer driven by one wind, the pump beat is a double beat
## every 2.4 s, lightning strikes at most every 12 s and never with Reduce flashing, birds lift off when shooting
## starts and dust falls after explosions.

const SettingsScript := preload("res://ui/options/settings.gd")

const KINDS := {
	"res://levels/level1/level_1.tscn": [&"sand", &"dust_devil", &"windmill", &"cloth", &"cable_end"],
	"res://levels/level2/level_2.tscn": [&"scraps", &"sparks", &"chains", &"birds", &"laundry"],
	"res://levels/level3/level_3.tscn": [&"awnings", &"laundry", &"paper", &"lightning", &"steam", &"drips", &"cables", &"ceiling_dust"],
	"res://levels/level4/level_4.tscn": [&"steam", &"drips", &"cables", &"ceiling_dust"],
	"res://levels/level5/level_5.tscn": [&"steam", &"drips", &"cables", &"ceiling_dust"],
	"res://levels/boss/boss_stage.tscn": [&"steam", &"drips", &"cables", &"ceiling_dust"],
}
## Weakpoint amber, parry cyan, Rage red, grapple green (kb/art-bible.md -> Reserved colours).
const RESERVED: Array[Color] = [Color("ffb21f"), Color("36f0ff"), Color("ff2d3a"), Color("9dff4a")]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _open(tree: SceneTree, path: String) -> Node:
	var level: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(level)
	for i: int in 4:
		await tree.process_frame
	return level


func _layer(level: Node) -> Node:
	var found: Array[Node] = []
	for n: Node in level.find_children("*", "Node3D", true, false):
		if n.has_method(&"get_effects"):
			found.append(n)
	return found[0] if found.size() == 1 else null


func _close(tree: SceneTree, level: Node) -> void:
	tree.root.remove_child(level)
	level.free()
	await tree.process_frame


func test_every_level_has_its_moving_things() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in KINDS:
		var level: Node = await _open(tree, path)
		var layer: Node = _layer(level)
		if layer == null:
			fail("%s: expected exactly one ambient layer" % path)
		else:
			for kind: StringName in KINDS[path]:
				if (layer.call(&"get_effects", kind) as Array).is_empty():
					fail("%s: nothing of kind '%s' moves" % [path, kind])
			for n: Node in layer.call(&"get_all_effects"):
				_check_look(path, n)
		await _close(tree, level)


## No reserved colours and no shadow casting (the sun's shadow budget).
func _check_look(path: String, effect: Node) -> void:
	var nodes: Array[Node] = effect.find_children("*", "GeometryInstance3D", true, false)
	if effect is GeometryInstance3D:
		nodes.append(effect)
	for n: Node in nodes:
		var g := n as GeometryInstance3D
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail("%s: %s casts a shadow" % [path, n.name])
		var mat := g.material_override as ShaderMaterial
		if mat == null:
			fail("%s: %s has no flat ambient material" % [path, n.name])
			continue
		var tint: Variant = mat.get_shader_parameter(&"tint")
		if not (tint is Color):
			fail("%s: %s has no tint" % [path, n.name])
			continue
		for reserved: Color in RESERVED:
			var c: Color = tint
			if Vector3(c.r - reserved.r, c.g - reserved.g, c.b - reserved.b).length() < 0.3:
				fail("%s: %s tint %s is a reserved colour" % [path, n.name, c.to_html(false)])


func test_one_wind_gusts_and_turns_the_windmill() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = await _open(tree, "res://levels/level1/level_1.tscn")
	var layer: Node = _layer(level)
	if layer == null:
		fail("no ambient layer in Level 1")
		await _close(tree, level)
		return
	var wind: RefCounted = layer.get(&"wind")
	var low: float = INF
	var high: float = -INF
	for i: int in 200:
		var v: float = wind.call(&"value_at", i * 0.1)
		low = minf(low, v)
		high = maxf(high, v)
	if low <= 0.0 or high < low * 1.5:
		fail("the wind should gust: %.2f..%.2f" % [low, high])
	var basin: Node = level.get_node("A2WindmillBasin")
	layer.call(&"step", 0.1)
	var first: float = basin.get(&"rotor_angular_speed_rad")
	var changed: bool = false
	for i: int in 100:
		layer.call(&"step", 0.1)
		if absf(float(basin.get(&"rotor_angular_speed_rad")) - first) > 0.05:
			changed = true
	if not changed:
		fail("the windmill speed should follow the wind gusts, stayed at %.3f" % first)
	await _close(tree, level)


func test_pump_is_a_double_beat_every_2_4_s() -> void:
	var beat: Script = load("res://vfx/ambient/ambient_beat.gd")
	for t: float in [0.0, 0.3, 2.4, 2.7, 4.8]:
		if float(beat.call(&"pump", t)) < 0.6:
			fail("expected a beat at t=%.1f, got %.2f" % [t, beat.call(&"pump", t)])
	for t: float in [1.2, 2.0, 3.6]:
		if float(beat.call(&"pump", t)) > 0.1:
			fail("expected quiet at t=%.1f, got %.2f" % [t, beat.call(&"pump", t)])
	if float(beat.call(&"pump", 0.18)) > float(beat.call(&"pump", 0.3)) * 0.8:
		fail("the two beats should be separate, t=0.18 is %.2f" % beat.call(&"pump", 0.18))


func test_lightning_is_rare_and_off_with_reduce_flashing() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := SettingsScript.shared()
	var before: bool = settings.get_value(&"reduce_flashing") == true
	var level: Node = await _open(tree, "res://levels/level3/level_3.tscn")
	var layer: Node = _layer(level)
	var bolts: Array = layer.call(&"get_effects", &"lightning") if layer != null else []
	if bolts.is_empty():
		fail("no lightning in Level 3")
	else:
		var bolt: Node = bolts[0]
		bolt.set_process(false)
		settings.set_value(&"reduce_flashing", false)
		var times: Array[float] = _strikes(bolt, 200.0)
		if times.size() < 4:
			fail("expected several strikes in 200 s, got %d" % times.size())
		for i: int in range(1, times.size()):
			if times[i] - times[i - 1] < 12.0:
				fail("strikes %.1f s apart, at least 12 s wanted" % (times[i] - times[i - 1]))
		settings.set_value(&"reduce_flashing", true)
		if not _strikes(bolt, 200.0).is_empty():
			fail("no lightning with Reduce flashing on")
	settings.set_value(&"reduce_flashing", before)
	await _close(tree, level)


## Times (s) at which a strike starts over `seconds` of stepping.
func _strikes(bolt: Node, seconds: float) -> Array[float]:
	var times: Array[float] = []
	var was: bool = bolt.call(&"is_flashing")
	for i: int in int(seconds * 20.0):
		bolt.call(&"step", 0.05)
		var now: bool = bolt.call(&"is_flashing")
		if now and not was:
			times.append(i * 0.05)
		was = now
	return times


func test_birds_lift_off_on_the_first_shot() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = await _open(tree, "res://levels/level2/level_2.tscn")
	var layer: Node = _layer(level)
	var flocks: Array = layer.call(&"get_effects", &"birds") if layer != null else []
	if flocks.is_empty():
		fail("no birds in Level 2")
	else:
		var flock: Node = flocks[0]
		if flock.call(&"is_airborne"):
			fail("birds should be perched before any shot")
		Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
		if not flock.call(&"is_airborne"):
			fail("birds should lift off when shooting starts")
	await _close(tree, level)


class ResumeRecorder extends Logger:
	var errors: PackedStringArray = PackedStringArray()

	func _log_error(_function: String, _file: String, _line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		var text: String = rationale if not rationale.is_empty() else code
		if text.contains("Resumed function"):
			errors.append(text)


## A level left before its walls are probed (a fast restart, a test) must not leave an await behind.
func test_leaving_a_level_at_once_raises_no_error() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = await _open(tree, "res://levels/level5/level_5.tscn")
	var layer: Node = _layer(level)
	if layer == null:
		fail("no ambient layer in Level 5")
		await _close(tree, level)
		return
	var recorder := ResumeRecorder.new()
	OS.add_logger(recorder)
	# leave on the very tick a wall probe waits for: whoever listened to physics_frame first frees the level
	tree.physics_frame.connect(func() -> void:
		tree.root.remove_child(level)
		level.free(), CONNECT_ONE_SHOT)
	layer.call(&"_snap", layer, Vector3.ZERO, Vector3.RIGHT)
	layer.call(&"_snap_when_physics_is_ready")
	for i: int in 5:
		await tree.physics_frame
	await tree.process_frame
	OS.remove_logger(recorder)
	if not recorder.errors.is_empty():
		fail(recorder.errors[0])


func test_dust_falls_after_an_explosion() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = await _open(tree, "res://levels/boss/boss_stage.tscn")
	var layer: Node = _layer(level)
	var falls: Array = layer.call(&"get_effects", &"ceiling_dust") if layer != null else []
	if falls.is_empty():
		fail("no ceiling dust in the boss stage")
	else:
		var dust: Node = falls[0]
		if dust.call(&"is_falling"):
			fail("no dust before an explosion")
		Events.explosion.emit(Vector3(10.0, 0.0, 0.0), 4.0, 10.0, null)
		if not dust.call(&"is_falling"):
			fail("dust should fall from the ceiling after an explosion")
	await _close(tree, level)
