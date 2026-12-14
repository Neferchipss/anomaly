extends RefCounted
## #2292: a grapple or blast landing kicked up puffs up to 1.6 m tall 1 to 2 m from the player's eye, which
## drew as huge cream blobs over the bottom of the screen. No puff may look bigger than 0.2 rad from the camera.

const DUST_SCENE := preload("res://vfx/landing/landing_dust.tscn")
const EYE := Vector3(0.0, 1.6, 0.0)
const MAX_ANGLE := 0.2

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_own_landing_puffs_stay_small_on_screen() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.global_position = EYE
	camera.make_current()
	for cause: StringName in [&"jump", &"grapple", &"blast"]:
		var dust: Node3D = DUST_SCENE.instantiate() as Node3D
		tree.root.add_child(dust)
		Events.player_landed.emit(cause, Vector3.ZERO, 1.2)
		var worst: float = 0.0
		for frame: int in 20:
			for child: Node in dust.get_children():
				var mesh := child as MeshInstance3D
				if not mesh.visible:
					continue
				var size: Vector3 = mesh.global_transform.basis.get_scale()
				worst = maxf(worst, maxf(size.x, size.y) / mesh.global_position.distance_to(EYE))
			await tree.process_frame
		if worst <= 0.01:
			fail("%s: no puffs seen" % cause)
		elif worst > MAX_ANGLE:
			fail("%s: a puff covers %.2f rad of the view (max %.2f)" % [cause, worst, MAX_ANGLE])
		tree.root.remove_child(dust)
		dust.free()
	tree.root.remove_child(camera)
	camera.free()
