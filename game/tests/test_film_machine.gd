extends RefCounted
## The opening film's three "the machine crushes the town" shots (#2196, D-014 s09a-c): each is a scene with a
## Camera3D and an animation `shot` of the length the shot list gives, and every picture follows from its time.

const FOLDER := "res://levels/cinematics/film/"
const LENGTHS := {"s09a": 2.5, "s09b": 2.5, "s09c": 2.0}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_shots_have_their_listed_length_and_move_their_camera() -> void:
	for id: String in LENGTHS:
		var path: String = FOLDER + id + ".tscn"
		if not ResourceLoader.exists(path):
			fail("%s is missing" % path)
			continue
		var shot: Node = (load(path) as PackedScene).instantiate()
		_tree().root.add_child(shot)
		var camera := shot.get_node_or_null("Camera3D") as Camera3D
		var player := shot.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if camera == null or player == null or not player.has_animation("shot"):
			fail("%s needs a Camera3D and an animation called shot" % id)
		else:
			var length: float = player.get_animation("shot").length
			if not is_equal_approx(length, LENGTHS[id]):
				fail("%s lasts %.2f s, the shot list says %.2f" % [id, length, LENGTHS[id]])
			if player.is_playing():
				fail("%s plays before the film starts it" % id)
			player.play("shot")
			player.pause()
			player.seek(0.0, true)
			var first: Transform3D = camera.global_transform
			if first.origin.length() < 1.0:
				fail("%s never placed its camera" % id)
			player.seek(length * 0.7, true)
			if camera.global_transform.is_equal_approx(first):
				fail("%s: the camera does not move with the shot" % id)
			for gone: String in ["Player", "HUD", "Arena", "CombatMusic"]:
				if shot.find_child(gone, true, false) != null:
					fail("%s still carries the level's %s" % [id, gone])
		shot.queue_free()
		await _tree().process_frame
