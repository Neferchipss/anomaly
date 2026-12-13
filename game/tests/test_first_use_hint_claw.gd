extends RefCounted
## The parry hint counts a Jackal Claw's swipe (#1832): the Claw has no `ParryableAttack` node, so
## the hint has to ask the Claw itself, with the same 8 m range and parry arc.

const HINTS := preload("res://ui/hud/first_use_hints.gd")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ProgressScript := preload("res://player/progress.gd")
const TEST_PATH := "user://first_use_hint_claw_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_a_claw_swipe_tell_in_front_within_8_m_is_a_parry_threat() -> void:
	_cleanup()
	var hints: HINTS = HINTS.new()
	hints.progress = ProgressScript.new(TEST_PATH)
	_tree().root.add_child(hints)
	var player := Node3D.new()
	player.add_to_group(&"player")
	_tree().root.add_child(player)
	var claw: JackalClaw = ClawScene.instantiate()
	claw.ai_enabled = false
	_tree().root.add_child(claw)
	await _tree().process_frame

	claw.global_position = Vector3(0, 0, -5)
	if hints.parry_threat_near(player):
		fail("an idle Claw is no threat")
	await _tree().process_frame
	if hints.is_showing():
		fail("an idle Claw must not raise the hint")

	if not claw.start_combo_now() or not claw.is_parryable():
		fail("setup: the Claw must be in its swipe tell")
	claw.global_position = Vector3(0, 0, 5)
	if hints.parry_threat_near(player):
		fail("a swiping Claw behind the player must not count")
	claw.global_position = Vector3(0, 0, -12)
	if hints.parry_threat_near(player):
		fail("a swiping Claw 12 m away is too far")
	claw.global_position = Vector3(0, 0, -5)
	if not hints.parry_threat_near(player):
		fail("a swiping Claw 5 m ahead must count")
	await _tree().process_frame
	await _tree().process_frame
	if hints.current_id() != &"parry":
		fail("the parry hint must show by itself (got '%s')" % hints.current_id())

	claw.release_attack_token()
	for node: Node in [claw, player, hints]:
		node.get_parent().remove_child(node)
		node.free()
	EnemyBase.invalidate_group_cache()
	_cleanup()


func _cleanup() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
