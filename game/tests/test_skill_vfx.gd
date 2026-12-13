extends RefCounted

const DEADEYE_STREAK := preload("res://vfx/skills/deadeye_streak.tscn")
const DEADEYE_PIERCE := preload("res://vfx/skills/deadeye_pierce.tscn")
const DOMINO_RIPPLE := preload("res://vfx/skills/domino_ripple.tscn")
const COMET_SHOCKWAVE := preload("res://vfx/skills/comet_shockwave.tscn")
const SECOND_ROUND_GLINT := preload("res://vfx/skills/second_round_glint.tscn")
const SfxSynth := preload("res://audio/skills/skill_sfx_synth.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Mounts the effect, runs `starter`, then steps it to the end and checks it frees itself.
func _run(scene: PackedScene, starter: Callable, max_life_s: float) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var fx: Node3D = scene.instantiate() as Node3D
	holder.add_child(fx)
	starter.call(fx)
	if not fx.call("is_running"):
		fail("%s did not start" % fx.name)
	var life: float = float(fx.get("life_s"))
	if life <= 0.0 or life > max_life_s:
		fail("%s life %.2f s outside (0, %.2f]" % [fx.name, life, max_life_s])
	var guard: int = 0
	while fx.call("is_running") and guard < 200:
		fx.call("step", 1.0 / 60.0)
		guard += 1
	if not fx.is_queued_for_deletion():
		fail("%s did not free itself" % fx.name)
	holder.free()


func test_deadeye_streak_every_count() -> void:
	for count: int in [0, 1, 2, 3, 5]:
		_run(DEADEYE_STREAK, func(fx: Node) -> void: fx.call("show_streak", count), 0.6)


func test_deadeye_pierce() -> void:
	_run(DEADEYE_PIERCE, func(fx: Node) -> void: fx.call("play", Vector3(0, 1.5, 0), Vector3(0, 1.5, -18)), 0.6)
	# Straight up and a zero-length line must not error either.
	_run(DEADEYE_PIERCE, func(fx: Node) -> void: fx.call("play", Vector3.ZERO, Vector3(0, 8, 0)), 0.6)
	_run(DEADEYE_PIERCE, func(fx: Node) -> void: fx.call("play", Vector3.ONE, Vector3.ONE), 0.6)


func test_domino_ripple() -> void:
	_run(DOMINO_RIPPLE, func(fx: Node) -> void: fx.call("play", Vector3(2, 0, 2), 3.0), 0.8)


func test_comet_shockwave() -> void:
	_run(COMET_SHOCKWAVE, func(fx: Node) -> void: fx.call("play", Vector3(-1, 0, 3), 4.0), 1.0)


func test_second_round_glint() -> void:
	_run(SECOND_ROUND_GLINT, func(fx: Node) -> void: fx.call("play"), 0.6)


func test_sounds_are_audible_and_short() -> void:
	var streams: Array[AudioStreamWAV] = [
		SfxSynth.deadeye_tick(1), SfxSynth.deadeye_tick(3), SfxSynth.deadeye_pierce(),
		SfxSynth.domino_ripple(), SfxSynth.comet_slam(), SfxSynth.second_round_load(),
	]
	for s: AudioStreamWAV in streams:
		var m: Dictionary = SfxSynth.measure(s)
		if float(m["peak"]) < 0.3 or float(m["peak"]) > 0.95:
			fail("peak %.2f out of range" % float(m["peak"]))
		if float(m["duration_s"]) > 0.8:
			fail("sound too long: %.2f s" % float(m["duration_s"]))


func test_every_sound_outlives_the_clip() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var scenes: Array = [DEADEYE_STREAK, DEADEYE_PIERCE, DOMINO_RIPPLE, COMET_SHOCKWAVE, SECOND_ROUND_GLINT]
	var starters: Array[Callable] = [
		func(fx: Node) -> void: fx.call("show_streak", 2),
		func(fx: Node) -> void: fx.call("play", Vector3(0, 1.5, 0), Vector3(0, 1.5, -18)),
		func(fx: Node) -> void: fx.call("play", Vector3.ZERO),
		func(fx: Node) -> void: fx.call("play", Vector3.ZERO),
		func(fx: Node) -> void: fx.call("play"),
	]
	for i: int in scenes.size():
		var holder := Node3D.new()
		tree.root.add_child(holder)
		var fx: Node3D = (scenes[i] as PackedScene).instantiate() as Node3D
		holder.add_child(fx)
		starters[i].call(fx)
		var sound: float = float(fx.get("sound_s"))
		var life: float = float(fx.get("life_s"))
		if sound <= 0.0:
			fail("%s started no sound" % fx.name)
		fx.call("step", maxf(life, 0.0) + 0.001)
		if sound > life and fx.is_queued_for_deletion():
			fail("%s freed at %.2f s while its %.2f s sound still plays" % [fx.name, life, sound])
		fx.call("step", sound + 0.01)
		if not fx.is_queued_for_deletion():
			fail("%s did not free after its sound" % fx.name)
		holder.free()
