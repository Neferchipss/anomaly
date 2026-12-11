extends RefCounted
## Headless tests for the parry bash (#1291): the gun bashes for the swing time, no blade node,
## hit-stop stays 0.15 s.

const GunScene := preload("res://weapons/multi_f/multi_f.tscn")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _gun() -> Node:
	var gun: Node = GunScene.instantiate()
	_tree().root.add_child(gun)
	return gun


func _drop(node: Node) -> void:
	_tree().root.remove_child(node)
	node.free()


func test_bash_flag_is_raised_and_cleared() -> void:
	var gun := _gun()
	var view: Node3D = gun.get_node("Viewmodel")
	_check(not gun.bashing, "bashing before any press")
	gun.start_bash()
	_check(gun.bashing, "bashing not raised on the press")
	gun._bash_tween.custom_step(0.15)
	_check(gun.bashing, "bash ended before the swing time")
	_check(view.position.z < gun._viewmodel_rest.z, "gun not thrust forward mid-bash")
	gun._bash_tween.custom_step(0.20)
	_check(not gun.bashing, "bash not cleared after the swing time")
	_check(view.position.is_equal_approx(gun._viewmodel_rest), "gun not back at rest")
	_drop(gun)


func test_no_blade_under_the_viewmodel() -> void:
	var gun := _gun()
	gun.start_bash()
	for node in gun.find_children("*", "", true, false):
		_check(not String(node.name).to_lower().contains("blade"), "blade node %s" % node.name)
	_drop(gun)


func test_bash_hides_the_old_parry_blade() -> void:
	var camera := Node3D.new()
	var blade := Node3D.new()
	blade.name = "ParryBlade"
	camera.add_child(blade)
	_tree().root.add_child(camera)
	var gun: Node = GunScene.instantiate()
	camera.add_child(gun)
	blade.visible = true
	gun.start_bash()
	_check(not blade.visible, "the old parry blade is still visible during the bash")
	_drop(camera)


func test_hitstop_stays_015() -> void:
	_check(is_equal_approx(Tune.data.parry_hitstop_s, 0.15), "parry_hitstop_s is not 0.15")
