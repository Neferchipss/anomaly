extends RefCounted
## Task #1120: the real boss scene carries BossAudio, and the core's own synth chime/roar no
## longer double it.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")

var _failed: Array[String] = []


class DummyPlayer:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func test_heart_has_one_boss_audio_that_plays_horn_and_chime() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	var heart: Node = HeartScene.instantiate()
	root.add_child(heart)
	var audios: Array[Node] = []
	for c: Node in heart.get_children():
		if c is BossAudio:
			audios.append(c)
	if audios.size() != 1:
		fail("expected exactly one BossAudio child of the root, got %d" % audios.size())
		_cleanup(root)
		return
	var audio: BossAudio = audios[0] as BossAudio
	var events: Node = tree.root.get_node("Events")
	events.boss_phase_changed.emit(2)
	if not audio.played.has(&"phase_horn"):
		fail("phase_horn not played on boss_phase_changed(2): %s" % [audio.played])
	var player := DummyPlayer.new()
	player.position = Vector3(0.0, 0.0, 24.0)
	root.add_child(player)
	player.add_to_group(&"player")
	var core: BossCore = heart.get_node("Core") as BossCore
	if not core.attack(&"plasma"):
		fail("plasma attack refused")
	var n: int = audio.played.count(&"plasma_chime")
	if n != 1:
		fail("plasma_chime played %d times, expected 1: %s" % [n, audio.played])
	var chime: AudioStreamPlayer3D = core.get_node_or_null("Chime") as AudioStreamPlayer3D
	if chime != null and chime.playing:
		fail("the core's own Chime player is still playing")
	_cleanup(root)


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()
