extends RefCounted

const SettingsScript := preload("res://ui/options/settings.gd")
const DAMAGE_NUMBERS_SCENE := preload("res://ui/damage_numbers/damage_numbers.tscn")
const TEST_PATH := "user://settings_gameplay_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _fresh() -> SettingsScript:
	DirAccess.remove_absolute(TEST_PATH)
	return SettingsScript.new(TEST_PATH)


func _snapshot() -> Array:
	return [Tune.data.gore_enabled, Tune.data.damage_numbers_enabled, Tune.data.damage_numbers_scale]


func _restore(snap: Array) -> void:
	Tune.data.gore_enabled = snap[0]
	Tune.data.damage_numbers_enabled = snap[1]
	Tune.data.damage_numbers_scale = snap[2]
	DirAccess.remove_absolute(TEST_PATH)


func test_set_value_applies_to_tune() -> void:
	var snap: Array = _snapshot()
	var s: SettingsScript = _fresh()
	s.set_value(&"gore", false)
	if Tune.data.gore_enabled:
		fail("gore off must set Tune.data.gore_enabled false")
	s.set_value(&"damage_numbers", false)
	if Tune.data.damage_numbers_enabled:
		fail("damage numbers off must set Tune.data.damage_numbers_enabled false")
	for pair: Array in [["s", 0.75], ["m", 1.0], ["l", 1.4]]:
		s.set_value(&"damage_number_size", pair[0])
		if not is_equal_approx(Tune.data.damage_numbers_scale, pair[1]):
			fail("size %s: expected scale %s, got %s" % [pair[0], pair[1], Tune.data.damage_numbers_scale])
	_restore(snap)


func test_load_and_apply_from_saved_file() -> void:
	var snap: Array = _snapshot()
	var a: SettingsScript = _fresh()
	a.set_value(&"gore", false)
	a.set_value(&"damage_numbers", false)
	a.set_value(&"damage_number_size", "l")
	Tune.data.gore_enabled = true
	Tune.data.damage_numbers_enabled = true
	Tune.data.damage_numbers_scale = 1.0
	var b := SettingsScript.new(TEST_PATH)
	b.load_and_apply()
	if Tune.data.gore_enabled or Tune.data.damage_numbers_enabled \
			or not is_equal_approx(Tune.data.damage_numbers_scale, 1.4):
		fail("load_and_apply must apply gore, damage numbers and size: %s" % str(_snapshot()))
	_restore(snap)


func test_reset_restores_defaults() -> void:
	var snap: Array = _snapshot()
	var s: SettingsScript = _fresh()
	s.set_value(&"gore", false)
	s.set_value(&"damage_numbers", false)
	s.set_value(&"damage_number_size", "l")
	s.reset_section("gameplay")
	if not Tune.data.gore_enabled or not Tune.data.damage_numbers_enabled \
			or not is_equal_approx(Tune.data.damage_numbers_scale, 1.0):
		fail("Reset must restore the three gameplay options: %s" % str(_snapshot()))
	_restore(snap)


func test_hit_creates_no_number_when_off() -> void:
	var snap: Array = _snapshot()
	var s: SettingsScript = _fresh()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.7, 3.0)
	cam.current = true
	world.add_child(cam)
	var dn: DamageNumbers = DAMAGE_NUMBERS_SCENE.instantiate() as DamageNumbers
	world.add_child(dn)
	tree.root.add_child(world)
	cam.look_at(Vector3(0.0, 1.7, -4.0), Vector3.UP)
	await tree.process_frame
	var target := Node3D.new()
	world.add_child(target)
	s.set_value(&"damage_numbers", false)
	Events.hit_landed.emit(target, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)
	if dn.get_active_numbers().size() != 0:
		fail("no number may spawn with damage numbers off")
	s.set_value(&"damage_numbers", true)
	Events.hit_landed.emit(target, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)
	if dn.get_active_numbers().size() != 1:
		fail("a number must spawn with damage numbers on")
	world.get_parent().remove_child(world)
	world.free()
	_restore(snap)
