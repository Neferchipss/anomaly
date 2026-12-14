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


## #2223: a storm sky, a few wide flat dust clouds, s09b's fill to dark, and s09a's shadow before the tilt.
func test_storm_sky_flat_dust_fill_and_shadow() -> void:
	for id: String in LENGTHS:
		var shot: Node = (load(FOLDER + id + ".tscn") as PackedScene).instantiate()
		_tree().root.add_child(shot)
		var player := shot.get_node("AnimationPlayer") as AnimationPlayer
		var camera := shot.get_node("Camera3D") as Camera3D
		player.play("shot")
		player.pause()
		var worlds: Array[Node] = shot.find_children("*", "WorldEnvironment", true, false)
		var env: Environment = (worlds[0] as WorldEnvironment).environment
		if env.background_mode != Environment.BG_SKY or env.sky == null or not env.sky.sky_material is ShaderMaterial:
			fail("%s has no painted sky" % id)
		var dust: MultiMesh = (shot.get_node("Dust") as MultiMeshInstance3D).multimesh
		if dust.instance_count > 60:
			fail("%s throws %d dust clouds, far fewer are wanted" % [id, dust.instance_count])
		if not dust.mesh is QuadMesh:
			fail("%s: the dust is not flat drawn clouds" % id)
		if id == "s09b":
			var fill: Node = camera.get_node_or_null("Fill")
			if fill == null:
				fail("s09b has nothing that fills the frame with dust")
			else:
				var mat := (fill as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
				player.seek(2.2, true)
				if float(mat.get_shader_parameter(&"cover")) > 0.01:
					fail("s09b: the dust covers the lens before the last 0.3 s")
				player.seek(2.42, true)
				if float(mat.get_shader_parameter(&"cover")) < 0.99:
					fail("s09b: the dust has not filled the frame 0.2 s later")
				player.seek(2.5, true)
				if float(mat.get_shader_parameter(&"dark")) < 0.99:
					fail("s09b does not end dark")
		if id == "s09a":
			var shade := shot.get_node_or_null("LegShadow") as Decal
			if shade == null:
				fail("s09a has no leg shadow")
			else:
				player.seek(0.1, true)
				var from_z: float = shade.global_position.z
				var low: float = -camera.global_basis.z.y
				player.seek(1.15, true)
				if from_z > camera.global_position.z - 12.0 or absf(shade.global_position.z - camera.global_position.z) > 6.0:
					fail("s09a: the shadow does not slide from up the street to the camera")
				if -camera.global_basis.z.y > 0.25 or low > 0.25:
					fail("s09a: we look up before the shadow has reached us")
				player.seek(2.4, true)
				if -camera.global_basis.z.y < 0.45:
					fail("s09a never looks up")
		shot.queue_free()
		await _tree().process_frame
