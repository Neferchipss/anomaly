extends RefCounted
## The Brute's drum and tank hit spheres follow the parts as the rig moves them (#1918): stagger, charge, death
## topple, and the broken stump / burst tank. A shot at the visible drum in the stagger pose is a weakpoint hit.

const BruteScene := preload("res://enemies/brute/brute.tscn")

const PAIRS := {"DrumHitbox": "feed_drum", "TankHitbox": "rear_tank"}
const MAX_GAP_M := 0.1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _spawn() -> Brute:
	var brute: Brute = BruteScene.instantiate()
	brute.ai_enabled = false
	brute.apply_gravity = false
	_tree().root.add_child(brute)
	await _tree().physics_frame
	await _tree().physics_frame
	return brute


## The centre of the part as it is drawn now.
func _visible_center(brute: Brute, part_name: String) -> Vector3:
	var part := brute.get_visual().find_child(part_name, true, false) as MeshInstance3D
	return part.global_transform * part.get_aabb().get_center()


## Steps `frames` physics frames and reports the worst gap of each sphere over all of them.
func _check_follow(brute: Brute, frames: int, why: String) -> void:
	var worst := {"DrumHitbox": 0.0, "TankHitbox": 0.0}
	for i: int in frames:
		await _tree().physics_frame
		await _tree().process_frame
		for box_name: String in PAIRS:
			var box := brute.get_node(box_name) as Node3D
			var gap: float = box.global_position.distance_to(_visible_center(brute, PAIRS[box_name]))
			worst[box_name] = maxf(worst[box_name], gap)
	print("    %s: drum gap %.3f m, tank gap %.3f m" % [why, worst["DrumHitbox"], worst["TankHitbox"]])
	for box_name: String in PAIRS:
		if worst[box_name] > MAX_GAP_M:
			fail("%s: %s is %.2f m off %s" % [why, box_name, worst[box_name], PAIRS[box_name]])


func test_spheres_follow_the_parts_in_the_stagger_pose() -> void:
	var brute: Brute = await _spawn()
	brute.apply_stagger(3.0)
	await _check_follow(brute, 90, "stagger")
	brute.queue_free()


func test_spheres_follow_the_parts_while_charging() -> void:
	var brute: Brute = await _spawn()
	brute.get_visual().set_charging(true)
	await _check_follow(brute, 60, "charge")
	brute.queue_free()


func test_spheres_follow_the_parts_through_the_death_topple() -> void:
	var brute: Brute = await _spawn()
	brute.get_visual().play_death(false, Tune.data.brute_death_collapse_s)
	await _check_follow(brute, 60, "death")
	brute.queue_free()


func test_spheres_follow_the_broken_stump_and_burst_tank() -> void:
	var brute: Brute = await _spawn()
	brute.get_visual().break_drum()
	brute.get_visual().detonate_tank()
	brute.apply_stagger(3.0)
	await _check_follow(brute, 60, "broken, staggered")
	brute.queue_free()


func test_ray_at_the_visible_drum_in_the_stagger_pose_hits_the_weakpoint() -> void:
	var brute: Brute = await _spawn()
	brute.apply_stagger(3.0)
	for i: int in 30:
		await _tree().physics_frame
	await _tree().process_frame
	var center: Vector3 = _visible_center(brute, "feed_drum")
	# From the drum's own side, level with it, so nothing of the Brute is in front.
	var outward := Vector3(signf(center.x - brute.global_position.x), 0.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(center + outward * 6.0, center)
	query.collide_with_areas = true
	query.exclude = [brute.get_rid()]
	var hit: Dictionary = brute.get_world_3d().direct_space_state.intersect_ray(query)
	var hurtbox := hit.get("collider") as EnemyWeakpointHurtbox
	if hurtbox == null or hurtbox.weakpoint_id != &"feed_drum" or not hurtbox.is_weakpoint:
		fail("a ray at the drum hit %s, not the feed_drum weakpoint" % [hit.get("collider")])
	brute.queue_free()
