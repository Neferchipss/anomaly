extends RefCounted
## #2200: the opening film's s03, s05a, s05b, s06 and s08b (D-014): each has one camera and a `shot` animation
## exactly as long as the script says, nothing plays by itself, and s06's tank is gone once it has burst.

## Shot -> seconds (FINAL-FILM.md).
const LENGTHS := {"s03": 5.0, "s05a": 3.0, "s05b": 3.0, "s06": 2.5, "s08b": 3.0}

var _failed: Array = []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed.append(what)


func _spawn(id: String) -> Node3D:
	var path: String = "res://levels/cinematics/film/%s.tscn" % id
	if not ResourceLoader.exists(path):
		_check(false, "no scene " + path)
		return null
	var shot := (load(path) as PackedScene).instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(shot)
	return shot


func test_each_shot_is_the_scripted_length_and_waits() -> void:
	for id: String in LENGTHS:
		var shot := _spawn(id)
		if shot == null:
			continue
		var player := shot.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
		_check(player != null and player.has_animation(&"shot"), id + " has no `shot` animation")
		_check(shot.find_children("*", "Camera3D", true, false).size() == 1, id + " does not have one camera")
		if player != null and player.has_animation(&"shot"):
			var length: float = player.get_animation(&"shot").length
			_check(is_equal_approx(length, LENGTHS[id]), "%s is %s s, wanted %s" % [id, length, LENGTHS[id]])
			_check(not player.is_playing() and player.autoplay.is_empty(), id + " plays by itself")
			player.play(&"shot")
			player.seek(LENGTHS[id], true)
			_check(is_equal_approx(float(shot.get(&"t")), LENGTHS[id]), id + " does not follow its animation")
		shot.free()


func test_the_tank_is_there_until_it_bursts() -> void:
	var shot := _spawn("s06")
	if shot == null:
		return
	var jackal := shot.get(&"_jackal") as Node3D
	var tank := jackal.get_meta(&"tank_pack") as Node3D
	shot.set(&"t", 0.5)
	_check(tank.visible, "the charging Jackal has no tank")
	shot.set(&"t", 1.5)
	_check(not tank.visible, "the tank did not burst")
	_check(jackal.call(&"get_animation_state") == &"death", "the Jackal did not fold")
	shot.free()
