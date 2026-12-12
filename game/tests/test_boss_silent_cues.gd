extends RefCounted
## Task #1657: the boss's eye opening and the slag geysers cracking must make sound. The real Core
## and the real geyser scripts, with the real BossAudio, must play `iris_open` and `geyser_crack`.

const CoreScene := preload("res://enemies/boss/boss_core.tscn")
const GeyserScript := preload("res://levels/level5/l5_slag_geyser.gd")
const AudioScript := preload("res://audio/boss_audio.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_open_iris_plays_iris_open_once_in_the_real_boss() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await _frames(2)
	var root := Node3D.new()
	root.name = "BossController"
	var core: BossCore = CoreScene.instantiate() as BossCore
	core.name = "Core"
	root.add_child(core)
	var audio := AudioScript.new() as BossAudio
	audio.name = "BossAudio"
	root.add_child(audio)
	tree.root.add_child(root)
	core.open_iris(1.0)
	var n: int = audio.played.count(&"iris_open")
	if n != 1:
		fail("iris_open played %d times for open_iris(1.0), expected 1: %s" % [n, audio.played])
	core.open_iris(0.0)
	if audio.played.count(&"iris_open") != 1:
		fail("a zero-length open_iris must not play iris_open")
	_cleanup(root)


func test_geyser_cycle_plays_geyser_crack_once() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await _frames(2)
	var root := Node3D.new()
	var geyser: Node3D = GeyserScript.new()
	geyser.position = Vector3(9.0, 0.0, -4.0)
	root.add_child(geyser)
	var audio: BossAudio = AudioScript.new()
	audio.name = "BossAudio"
	root.add_child(audio)
	tree.root.add_child(root)
	geyser.start()
	# One full cycle of the default geyser (rest + tell + active), stepped in small slices.
	var cycle_s: float = (geyser as SlagGeyser).cycle_s()
	var t: float = 0.0
	while t < cycle_s:
		(geyser as SlagGeyser).step(0.05)
		t += 0.05
	var n: int = audio.played.count(&"geyser_crack")
	if n != 1:
		fail("geyser_crack played %d times for one geyser cycle, expected 1: %s" % [n, audio.played])
	_cleanup(root)


func _frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()
