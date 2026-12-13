extends RefCounted
## #1684: pausing does not run down the shared free satchel refund limit.

const PLAYER := preload("res://player/player.tscn")
const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pause_does_not_run_down_the_limit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	var saved_limit: float = Tune.data.skill_return_charge_limit_s
	Tune.data.skill_return_charge_limit_s = 0.5
	var player: Node3D = PLAYER.instantiate()
	tree.root.add_child(player)
	await tree.physics_frame
	LimitScript.reset()
	if not LimitScript.try_claim():
		fail("setup: the first claim must pay")

	tree.paused = true
	# 1 s by the wall clock: a SceneTreeTimer can finish early in headless runs and miss a wall-clock limit
	var paused_at: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - paused_at < 1000:
		await tree.process_frame
	tree.paused = false
	if LimitScript.try_claim():
		fail("pausing for 1 s ran the 0.5 s limit down")

	await tree.create_timer(0.6, false, true).timeout
	await tree.process_frame
	if not LimitScript.try_claim():
		fail("0.6 s of unpaused play must run the 0.5 s limit out")

	LimitScript.reset()
	Tune.data.skill_return_charge_limit_s = saved_limit
	player.get_parent().remove_child(player)
	player.free()
