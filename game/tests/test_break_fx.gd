extends RefCounted
## #631: every Breakable material has a baked crunch, a break plays it and flashes a 0.3 s comic
## word, and the word never sits inside the crosshair's screen radius.

const BreakFxScene := preload("res://vfx/comic_words/break_fx.tscn")
const BreakFxScript := preload("res://vfx/comic_words/break_fx.gd")
const BreakableScript := preload("res://systems/breakable/breakable.gd")
const SynthScript := preload("res://audio/sfx/breakables/break_sfx_synth.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")
const LEVEL_1 := "res://levels/level1/level_1.tscn"
const LedgerScript := preload("res://autoload/ledger.gd")

var _failed: Array[String] = []
var _world: Node3D
var _fx: Node
var _camera: Camera3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_material_has_a_baked_unclipped_sound() -> void:
	var lengths: Dictionary = {}
	for material: StringName in SynthScript.MATERIALS:
		var path := "res://audio/sfx/breakables/break_%s.wav" % material
		var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if wav == null:
			fail("missing %s" % path)
			continue
		var info: Dictionary = CombatSynth.analyze_stream(wav)
		if wav.stereo:
			fail("%s must be mono for 3D" % path)
		if info["peak"] < 0.5 or info["peak"] > 0.97:
			fail("%s peak %.2f" % [path, info["peak"]])
		if info["duration_s"] < 0.25 or info["duration_s"] > 0.7:
			fail("%s is %.2f s" % [path, info["duration_s"]])
		lengths[material] = info["duration_s"]
	if lengths.has("cover") and lengths.has("wood") and lengths["cover"] <= lengths["wood"]:
		fail("the cover crate break must be deeper and longer than the wood crate's")


func test_every_kind_has_a_material_and_a_word() -> void:
	for kind: String in BreakableScript.SIZES:
		var material: StringName = SynthScript.material_for(kind)
		if not SynthScript.MATERIALS.has(material):
			fail("%s has no material sound (%s)" % [kind, material])
		if String(BreakFxScript.WORDS.get(kind, "")).is_empty():
			fail("%s has no comic word" % kind)
	if not is_equal_approx(BreakFxScript.WORD_LIFE_S, 0.3):
		fail("the word lasts 0.3 s")


func test_a_break_plays_its_material_and_flashes_a_word_for_0_3_s() -> void:
	await _setup()
	var seen: Array[Array] = []
	_fx.break_shown.connect(func(_p: Node, m: StringName, w: String) -> void: seen.append([m, w]))
	var expected: Dictionary = {"crate": [&"wood", "KRAK"], "drum": [&"metal", "CLANG"],
			"lamp": [&"glass", "SMASH"], "jar": [&"glass", "CRASH"],
			"junk": [&"junk", "CLUNK"], "cover_crate": [&"cover", "THUD"]}
	for kind: String in expected:
		var prop: Node = _prop(kind, Vector3(-4.0, 0.0, -6.0))
		await _frames(2)
		prop.call(&"apply_damage", 5.0, null)
		await (Engine.get_main_loop() as SceneTree).physics_frame
		await (Engine.get_main_loop() as SceneTree).physics_frame
		prop.call(&"apply_damage", 5.0, null) # the cover crate takes two
		await _frames(1)
	if seen.size() != expected.size():
		fail("expected %d breaks handled, got %d" % [expected.size(), seen.size()])
	var order: Array = expected.keys()
	for i: int in mini(seen.size(), order.size()):
		if seen[i] != expected[order[i]]:
			fail("%s broke with %s" % [order[i], seen[i]])
	# the last word is gone 0.3 s later
	await _wait(0.45)
	if not (_fx.call(&"active_words") as Array).is_empty():
		fail("the word is still up after 0.45 s")
	_teardown()


func test_the_word_lives_0_3_s() -> void:
	await _setup()
	var prop: Node = _prop("crate", Vector3(-4.0, 0.0, -6.0))
	await _frames(2)
	prop.call(&"apply_damage", 5.0, null)
	await _frames(1)
	if (_fx.call(&"active_words") as Array).size() != 1:
		fail("a break must flash exactly one word")
	await _wait(0.2)
	if (_fx.call(&"active_words") as Array).size() != 1:
		fail("the word is gone before 0.2 s")
	await _wait(0.25)
	if not (_fx.call(&"active_words") as Array).is_empty():
		fail("the word outlived 0.3 s by more than a frame or two")
	_teardown()


func test_the_word_never_spawns_within_the_crosshair_radius() -> void:
	# the rule itself, over a grid of screen points on three screen sizes
	for view: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(1152, 648)]:
		var radius: float = view.y * BreakFxScript.CROSSHAIR_CLEAR_FRAC
		for x: int in range(0, int(view.x) + 1, 16):
			for y: int in range(0, int(view.y) + 1, 16):
				var half := Vector2(150.0, 60.0)
				var out: Vector2 = BreakFxScript.clear_of_crosshair(Vector2(x, y), view, half)
				var off: Vector2 = out - view * 0.5
				var gap: float = Vector2(maxf(absf(off.x) - half.x, 0.0), maxf(absf(off.y) - half.y, 0.0)).length()
				if gap < radius - 0.01:
					fail("%s: (%d,%d) gave a word at %s, inside the crosshair" % [view, x, y, out])
					return
	# and for real: a prop dead ahead (the shot that broke it was aimed at it)
	await _setup()
	var prop: Node = _prop("drum", Vector3(0.0, -0.4, -5.0))
	await _frames(2)
	prop.call(&"apply_damage", 5.0, null)
	await _frames(1)
	var words: Array = _fx.call(&"active_words")
	if words.size() != 1:
		fail("a prop dead ahead must still flash a word, got %d" % words.size())
	else:
		var view: Vector2 = _world.get_viewport().get_visible_rect().size
		var centre: Vector2 = _fx.call(&"word_centre", words[0])
		var box: Vector2 = (words[0] as Label).size * 0.5
		var off: Vector2 = centre - view * 0.5
		var gap: float = Vector2(maxf(absf(off.x) - box.x, 0.0), maxf(absf(off.y) - box.y, 0.0)).length()
		if gap < view.y * BreakFxScript.CROSSHAIR_CLEAR_FRAC - 0.01:
			fail("the word sits on the crosshair at %s" % centre)
	_teardown()


func test_a_prop_behind_the_player_shows_no_word_but_still_sounds() -> void:
	await _setup()
	var shown: Array[String] = ["unset"]
	_fx.break_shown.connect(func(_p: Node, _m: StringName, w: String) -> void: shown[0] = w)
	var prop: Node = _prop("crate", Vector3(0.0, 0.0, 6.0))
	await _frames(2)
	prop.call(&"apply_damage", 5.0, null)
	await _frames(1)
	if shown[0] != "":
		fail("a word was shown for a prop behind the camera: %s" % shown[0])
	_teardown()


## The game mounts it through the `CombatFx` autoload: a level places nothing itself, and breaking one
## of Level 1's own props makes the sound and the word.
func test_a_prop_broken_in_a_real_level_sounds_and_flashes_a_word() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var mounted: Node = await _mounted_fx()
	if mounted == null:
		fail("CombatFx mounts no BreakFx: no level would sound or show a word")
		return
	var level := (load(LEVEL_1) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(3)
	var prop := level.find_child("RidgeDrumParapet", true, false) as Node3D
	var book: Node = LedgerScript.new()
	book.set(&"save_path", "user://test_break_fx_ledger.cfg")
	prop.set(&"ledger", book)
	var camera := Camera3D.new()
	level.add_child(camera)
	camera.global_position = prop.global_position + Vector3(3.0, 1.5, 5.0)
	camera.look_at(prop.global_position + Vector3(3.0, 1.0, 0.0))
	camera.current = true
	var seen: Array[Array] = []
	var on_shown := func(p: Node, m: StringName, w: String) -> void: seen.append([p, m, w])
	mounted.connect(&"break_shown", on_shown)
	prop.call(&"apply_damage", 5.0, null)
	await _frames(1)
	if seen != [[prop, &"metal", "CLANG"]]:
		fail("the drum broke in Level 1 with %s" % [seen])
	var sounding: Array = mounted.get_children().filter(func(n: Node) -> bool:
		return n is AudioStreamPlayer3D and (n as AudioStreamPlayer3D).stream != null)
	if sounding.size() != 1:
		fail("expected 1 break sound playing, got %d" % sounding.size())
	if (mounted.call(&"active_words") as Array).size() != 1:
		fail("no word on screen for a prop broken in Level 1")
	mounted.disconnect(&"break_shown", on_shown)
	await _wait(0.45)
	tree.root.remove_child(level)
	level.free()
	book.free()


## A proof or test scene with its own copy must not get two sounds and two words per break.
func test_a_local_copy_takes_over_from_the_mounted_one() -> void:
	var mounted: Node = await _mounted_fx()
	if mounted == null:
		fail("CombatFx mounts no BreakFx")
		return
	await _setup()
	var from_mounted: Array[String] = []
	var on_shown := func(_p: Node, _m: StringName, w: String) -> void: from_mounted.append(w)
	mounted.connect(&"break_shown", on_shown)
	var prop: Node = _prop("crate", Vector3(-4.0, 0.0, -6.0))
	await _frames(2)
	prop.call(&"apply_damage", 5.0, null)
	await _frames(1)
	if (_fx.call(&"active_words") as Array).size() != 1:
		fail("the local copy showed no word")
	if not from_mounted.is_empty():
		fail("the mounted BreakFx doubled the local copy: %s" % [from_mounted])
	mounted.disconnect(&"break_shown", on_shown)
	_teardown()


# --- helpers ---------------------------------------------------------------

## The BreakFx inside the running `CombatFx` autoload, or null.
func _mounted_fx() -> Node:
	var fx: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"CombatFx")
	if fx == null:
		return null
	while not fx.is_node_ready():
		await _frames(1)
	for node: Node in fx.find_children("*", "Node", true, false):
		if node.get_script() == BreakFxScript:
			return node
	return null

func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.name = "level_1"
	_camera = Camera3D.new()
	_world.add_child(_camera)
	tree.root.add_child(_world)
	_camera.current = true
	_fx = BreakFxScene.instantiate()
	_world.add_child(_fx)
	await _frames(2)


func _prop(kind: String, at: Vector3) -> Node:
	var prop: StaticBody3D = BreakableScript.new()
	prop.set(&"kind", kind)
	prop.set(&"use_kit_art", false)
	prop.set(&"marked", false)
	prop.name = "%s_%d" % [kind, _world.get_child_count()]
	prop.position = at
	_world.add_child(prop)
	return prop


func _teardown() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


func _frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.process_frame


func _wait(seconds: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.create_timer(seconds).timeout
