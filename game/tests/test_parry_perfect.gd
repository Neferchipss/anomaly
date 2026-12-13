extends RefCounted
## The perfect parry (#2046). The Parry node is driven with `step()`, so the timings are exact.

const PLAYER := preload("res://player/player.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _parry: Node
var _rage: Node
var _enemy: Node3D
var _attack: AttackScript
var _perfects: int = 0
var _parries: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _on_perfect(_who: Node) -> void:
	_perfects += 1


func _on_parry(_who: Node) -> void:
	_parries += 1


func _setup() -> void:
	_world = Node3D.new()
	_tree().root.add_child(_world)
	_player = PLAYER.instantiate()
	_world.add_child(_player)
	_enemy = Node3D.new()
	_enemy.position = Vector3(0.0, 0.0, -3.0)
	_world.add_child(_enemy)
	_attack = AttackScript.new()
	_enemy.add_child(_attack)
	_attack.attacker = _enemy
	_attack.damage = 10.0
	_parry = _player.get_node(^"Abilities/Parry")
	_parry.set_physics_process(false)
	_rage = _player.get_node(^"Rage")
	_rage.set_physics_process(false)
	_rage.call(&"restore", 0.0)
	_rage.meter = 0.0
	_perfects = 0
	_parries = 0
	Events.parry_perfect.connect(_on_perfect)
	Events.parry_succeeded.connect(_on_parry)


func _teardown() -> void:
	Events.parry_perfect.disconnect(_on_perfect)
	Events.parry_succeeded.disconnect(_on_parry)
	_tree().root.remove_child(_world)
	_world.free()
	Engine.time_scale = 1.0


func _strike() -> void:
	_attack.arm()
	_attack.strike(_player)


## One parry whose hit lands `after_s` after the press; returns the Rage it gave.
func _parry_at(after_s: float) -> float:
	var before: float = _rage.meter
	_parry.press()
	if after_s > 0.0:
		_parry.step(after_s)
	_strike()
	return _rage.meter - before


func test_perfect_up_to_0_06_s() -> void:
	for after_s: float in [0.0, 0.03, 0.06]:
		_setup()
		var gained: float = _parry_at(after_s)
		_check(_perfects == 1, "%.2f s: not perfect" % after_s)
		_check(_parries == 1, "%.2f s: parry_succeeded fired %d times" % [after_s, _parries])
		_check(is_equal_approx(gained, 12.0), "%.2f s: Rage +%.1f, want +12" % [after_s, gained])
		_teardown()


func test_normal_from_0_07_to_0_15_s() -> void:
	for after_s: float in [0.07, 0.15]:
		_setup()
		var gained: float = _parry_at(after_s)
		_check(_perfects == 0, "%.2f s: counted as perfect" % after_s)
		_check(_parries == 1, "%.2f s: parry_succeeded fired %d times" % [after_s, _parries])
		_check(is_equal_approx(gained, 8.0), "%.2f s: Rage +%.1f, want +8" % [after_s, gained])
		_teardown()


func test_late_grace_save_is_never_perfect() -> void:
	_setup()
	_strike()
	_parry.step(0.02)
	_parry.press()
	_check(_parries == 1, "late grace did not parry")
	_check(_perfects == 0, "a late grace save was perfect")
	_check(_rage.meter == 8.0, "late grace Rage %.1f, want 8" % _rage.meter)
	_teardown()


func test_perfect_also_during_rage() -> void:
	_setup()
	Events.rage_activated.emit()
	_parry_at(0.06)
	_check(_perfects == 1, "no perfect during Rage")
	_parry_at(0.2)
	_check(_perfects == 1 and _parries == 2, "0.2 s in Rage's window should be a normal parry")
	Events.rage_ended.emit()
	_teardown()


func test_streak_counts_and_resets() -> void:
	_setup()
	for want: int in [1, 2, 3]:
		_parry_at(0.0)
		_check(_parry.perfect_streak == want, "streak %d, want %d" % [_parry.perfect_streak, want])
		_parry.step(1.0)
	_parry.step(Tune.data.parry_perfect_streak_s)
	_check(_parry.perfect_streak == 0, "streak did not run out after 4 s")
	_parry_at(0.0)
	_check(_parry.perfect_streak == 1, "streak did not start again at 1")
	_parry_at(0.1)
	_check(_parry.perfect_streak == 0, "a normal parry did not break the streak")
	_teardown()


func test_feedback_normal_and_perfect() -> void:
	var fx: CanvasLayer = load("res://vfx/parry/parry_feedback.tscn").instantiate()
	_tree().root.add_child(fx)
	fx.set_process(false)
	Events.parry_perfect.emit(null)
	Events.parry_succeeded.emit(null)
	_check(fx.call(&"panel_visible"), "no impact panel on a perfect parry")
	_check(fx.call(&"perfect_text") == "PERFECT", "no PERFECT word")
	_check(fx.call(&"clang_count") == 0 and not fx.call(&"flash_visible"), "normal effects on a perfect parry")
	fx.call(&"step", 0.05)
	_check(fx.call(&"panel_visible"), "panel gone before 0.10 s")
	fx.call(&"step", 0.05)
	_check(not fx.call(&"panel_visible") and fx.call(&"ring_visible"), "no ring after the panel")
	fx.call(&"step", 0.45)
	_check(fx.call(&"perfect_text") == "", "PERFECT still there after 0.5 s")
	Tune.data.parry_flash_enabled = false
	Events.parry_perfect.emit(null)
	Events.parry_succeeded.emit(null)
	_check(not fx.call(&"panel_visible"), "panel flips with the flash option off")
	_check(fx.call(&"soft_edge_visible") and fx.call(&"ring_visible"), "no soft edge and ring")
	Tune.data.parry_flash_enabled = true
	_tree().root.remove_child(fx)
	fx.free()


func test_arm_swings_and_goes_away() -> void:
	_setup()
	var arm: Node3D = _player.get_node(^"Camera/ParryArm")
	arm.set_process(false)
	_check(not arm.visible, "arm showing before a press")
	arm.call(&"start")
	_check(arm.visible, "no arm on the press")
	arm.call(&"step", 0.45)
	_check(arm.visible, "a miss should still be dropping at 0.45 s")
	arm.call(&"step", 0.1)
	_check(not arm.visible, "arm still there after the recovery")
	var tris: int = 0
	for node: Node in arm.get_child(0).find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var indices: PackedInt32Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
			tris += indices.size() / 3
	_check(tris > 0 and tris < 4000, "arm has %d triangles" % tris)
	_teardown()


func test_perfect_freeze_is_longer() -> void:
	_check(is_equal_approx(Tune.data.parry_perfect_hitstop_s, 0.22), "perfect hit-stop is not 0.22 s")
