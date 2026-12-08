extends RefCounted

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_multi_f_uses_glb_model_and_muzzle_at_barrel_tip() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player := (load(PLAYER) as PackedScene).instantiate() as Node3D
	tree.root.add_child(player)
	await tree.physics_frame

	var gun := player.find_child("MultiF", true, false) as Node3D
	if gun == null:
		fail("Player has no MultiF node")
		player.queue_free()
		return

	if gun.get_node_or_null("Placeholder") != null:
		fail("MultiF still contains Placeholder node")

	var model := gun.get_node_or_null("Viewmodel/Model") as Node3D
	if model == null:
		fail("MultiF has no Model node")
		player.queue_free()
		return

	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		fail("MultiF Model has 0 MeshInstance3D children (glb did not load)")
		player.queue_free()
		return

	var cam := gun.get_parent() as Camera3D
	var cam_inv: Transform3D = cam.global_transform.affine_inverse()
	var max_z := -INF
	var max_r := 0.0
	var barrel_tip := Vector3.ZERO
	var found_barrel := false
	for m: Node in meshes:
		var mi := m as MeshInstance3D
		var aabb: AABB = mi.get_aabb()
		var xform: Transform3D = cam_inv * mi.global_transform
		for i: int in 8:
			var corner: Vector3 = xform * aabb.get_endpoint(i)
			max_z = maxf(max_z, corner.z)
			max_r = maxf(max_r, Vector2(corner.x, corner.z).length())
		if mi.name == "barrel":
			found_barrel = true
			var bmin_z := INF
			var tip_sum := Vector3.ZERO
			var tip_cnt := 0
			for i: int in 8:
				var c: Vector3 = xform * aabb.get_endpoint(i)
				if c.z < bmin_z - 0.005:
					bmin_z = c.z
					tip_sum = c
					tip_cnt = 1
				elif absf(c.z - bmin_z) <= 0.005:
					tip_sum += c
					tip_cnt += 1
			barrel_tip = tip_sum / float(tip_cnt)

	if not found_barrel:
		fail("No 'barrel' MeshInstance3D found under Model")
	else:
		var muzzle := gun.get_node_or_null("Muzzle") as Marker3D
		if muzzle == null:
			fail("MultiF has no Muzzle Marker3D")
		else:
			var m_pos: Vector3 = cam_inv * muzzle.global_position
			var dist: float = m_pos.distance_to(barrel_tip)
			if dist > 0.03:
				fail("Muzzle is %.4f m from barrel tip (expected <= 0.03 m)" % dist)

	# Anti-clipping check: entire viewmodel sits in front of camera near plane (-0.05) and inside capsule radius (0.40 m)
	if max_z > -0.055:
		fail("Viewmodel rear z=%.4f clips camera near plane (-0.05)" % max_z)
	if max_r >= 0.40:
		fail("Viewmodel extends to r=%.4f m >= 0.40 m player capsule (will clip walls)" % max_r)

	var barrel := model.find_child("barrel", true, false) as MeshInstance3D
	var marker := gun.get_node_or_null("Muzzle") as Marker3D
	if barrel != null and marker != null:
		for mode: StringName in [&"rifle", &"volley", &"pistol"]:
			gun.call("set_mode", mode)
			var box: AABB = barrel.get_aabb()
			var tip := Vector3(box.get_center().x, box.get_center().y, box.position.z)
			var tip_cam: Vector3 = cam_inv * (barrel.global_transform * tip)
			var off: float = tip_cam.distance_to(cam_inv * marker.global_position)
			if off > 0.03:
				fail("%s: Muzzle is %.4f m from the barrel tip" % [mode, off])
			var reach: float = Vector2(tip_cam.x, tip_cam.z).length()
			if reach >= 0.40:
				fail("%s: barrel tip reaches %.4f m, past the player capsule" % [mode, reach])

	player.get_parent().remove_child(player)
	player.free()
