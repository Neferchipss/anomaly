extends RefCounted
## Headless test for #755: a kill holds the hit pose for Tune.data.enemy_death_hold_s, then squashes, then frees (0.6 s total).

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []
var _died: int = 0
var _killed: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func _on_killed(_e: Node, _wp: bool) -> void:
	_killed += 1


func test_claw_kill_holds_pose_then_squashes_then_frees() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var prev_onscreen: bool = Tune.data.enemy_attack_require_onscreen
	Tune.data.enemy_attack_require_onscreen = false
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	root.add_child(pool)
	tree.root.add_child(root)
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.set("apply_gravity", false)
	root.add_child(claw)
	claw.call(&"set_attack_token_pool", pool)
	await tree.process_frame
	var visual: Node3D = claw.get(&"_visual_root")
	if visual == null:
		fail("claw has no visual root")
		Tune.data.enemy_attack_require_onscreen = prev_onscreen
		root.queue_free()
		return
	var rest: Vector3 = visual.scale
	var got_token: bool = bool(claw.call(&"request_attack_token", AttackTokenPoolScript.AttackKind.MELEE))
	if not got_token:
		fail("test setup: claw could not take a melee token")
	_died = 0
	_killed = 0
	Events.enemy_killed.connect(_on_killed)
	claw.connect(&"died", func(_s: Node, _w: bool) -> void: _died += 1)
	claw.get(&"damageable").call(&"force_kill", null, false)

	if int(claw.get(&"collision_layer")) != 0 or int(claw.get(&"collision_mask")) != 0:
		fail("collision should be disabled at 0 s")
	if bool(claw.call(&"has_attack_token")):
		fail("attack token should be released at 0 s")

	await _sim_seconds(0.1)
	if not visual.scale.is_equal_approx(rest):
		fail("visual scale should be unchanged at 0.1 s, got %s" % visual.scale)
	await _sim_seconds(0.3) # 0.4 s
	if visual.scale.y >= rest.y * 0.95:
		fail("visual should be squashing at 0.4 s, scale %s" % visual.scale)
	await _sim_seconds(0.27) # 0.67 s
	if is_instance_valid(claw):
		fail("claw should be freed by 0.65 s")
	if _died != 1 or _killed != 1:
		fail("died/enemy_killed should fire once, got %d/%d" % [_died, _killed])
	Events.enemy_killed.disconnect(_on_killed)
	Tune.data.enemy_attack_require_onscreen = prev_onscreen
	root.queue_free()


## Waits for `seconds` of physics time (death cleanup ticks in _physics_process).
func _sim_seconds(seconds: float) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var ticks: int = roundi(seconds * float(Engine.physics_ticks_per_second))
	for _i: int in ticks:
		await tree.physics_frame
