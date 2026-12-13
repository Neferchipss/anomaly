extends RefCounted
## #1565: the boss Iris's HP default in `tuning.gd` matches the shipped `tuning.tres`, so a tool that
## builds `Tuning.new()` gets the same boss as the game.

const IRIS_HP := 500.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_boss_iris_hp_is_500_in_the_default_and_the_shipped_tuning() -> void:
	var fresh := Tuning.new()
	if not is_equal_approx(fresh.boss_iris_hp, IRIS_HP):
		fail("Tuning.new().boss_iris_hp is %s, want %s" % [fresh.boss_iris_hp, IRIS_HP])
	var shipped := load("res://core/tuning.tres") as Tuning
	if shipped == null:
		fail("res://core/tuning.tres did not load as Tuning")
	elif not is_equal_approx(shipped.boss_iris_hp, IRIS_HP):
		fail("tuning.tres boss_iris_hp is %s, want %s" % [shipped.boss_iris_hp, IRIS_HP])
