extends RefCounted
## Task #1657: the boss's eye opening and the slag geysers cracking must make sound. The real Core
## with the real BossAudio plays `iris_open`; the real hall's geysers reach the boss rig's BossAudio.

const CoreScene := preload("res://enemies/boss/boss_core.tscn")
const HallScene := preload("res://levels/level5/l5_boss_heart.tscn")
const RigScene := preload("res://enemies/boss/boss_heart.tscn")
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


func test_hall_geyser_plays_crack_once_when_rig_is_added_after_the_hall() -> void:
	await _check_hall_geyser(true)


func test_hall_geyser_plays_crack_once_when_hall_is_added_after_the_rig() -> void:
	await _check_hall_geyser(false)


## The real hall and the real boss rig as sibling scenes (as the game's boss bot builds them): one
## geyser stepped through one full cycle cracks exactly once.
func _check_hall_geyser(hall_first: bool) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await _frames(2)
	var root := Node3D.new()
	tree.root.add_child(root)
	var hall: Node3D = HallScene.instantiate() as Node3D
	var rig: Node3D = RigScene.instantiate() as Node3D
	root.add_child(hall if hall_first else rig)
	root.add_child(rig if hall_first else hall)
	var audio := rig.get_node(^"BossAudio") as BossAudio
	var geysers: Array[SlagGeyser] = (hall as BossHeartStage).get_geysers()
	if geysers.is_empty():
		fail("the hall has no geysers")
		_cleanup(root)
		return
	var geyser: SlagGeyser = geysers[0]
	geyser.start_offset_s = 0.0
	geyser.start()
	var t: float = 0.0
	while t < geyser.cycle_s():
		geyser.step(0.05)
		t += 0.05
	var n: int = audio.played.count(&"geyser_crack")
	if n != 1:
		fail("geyser_crack played %d times for one geyser cycle (hall first: %s), expected 1: %s" % [n, hall_first, audio.played])
	geyser.stop()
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
