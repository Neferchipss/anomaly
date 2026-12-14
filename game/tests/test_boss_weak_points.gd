extends RefCounted
## #2296: every live weak point is amber on its outside, its hit area covers what you can see, the
## nearest live one is marked, and each stage says what to do.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const HUD := preload("res://ui/hud/hud.tscn")
const WEAK_MASK := 4
## Eye height of a standing player.
const EYE_M := 1.7
## The share of rays at the drawn shape that must land on its hit area.
const MIN_HIT_SHARE := 0.95

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_hit_area_covers_every_drawn_weak_point() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var heart: BossController = stage.get_heart()

	await _settle(tree, heart, 1)
	var arm: BossArm = heart.arms[0]
	await _check_rays(tree, stage, "arm joint", arm.joint_mesh, [], arm.joint_hurtbox)

	await _settle(tree, heart, 2)
	for i: int in 3:
		var valve := (heart.core.get("_rig_meshes") as Dictionary)["valve_%d" % i] as MeshInstance3D
		await _check_rays(tree, stage, "valve %d" % i, valve, [], heart.core.get_valve_hitbox(i))

	await _settle(tree, heart, 3)
	var cable: BossCable = heart.cables[0]
	await _check_rays(tree, stage, "anchor", cable.get("_rig_anchor") as MeshInstance3D,
			["siphon_weakpoint", "siphon_clamp"], cable.anchor)

	heart.core.open_iris(60.0)
	for _i: int in 40:
		await tree.physics_frame
	var frame := (heart.core.get("_rig_meshes") as Dictionary)["frame"] as MeshInstance3D
	await _check_rays(tree, stage, "iris", frame, ["core_glow"], heart.core.get_iris_hitbox())
	_cleanup(tree, stage)


func test_only_live_weak_points_are_amber_and_the_nearest_is_marked() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var heart: BossController = stage.get_heart()
	var marks: Node = heart.get_node_or_null(^"WeakMarks")
	if marks == null:
		fail("the heart has no WeakMarks")
		_cleanup(tree, stage)
		return

	_expect_marks(marks, stage, [], "before the fight")
	await _settle(tree, heart, 1)
	_expect_marks(marks, stage, [&"arm_0", &"arm_1", &"arm_2", &"arm_3"], "stage 1")
	for i: int in 3:
		if _valve_amber(heart.core, i):
			fail("stage 1: valve %d is amber while it cannot be shot" % i)

	await _settle(tree, heart, 2)
	_expect_marks(marks, stage, [&"valve_0", &"valve_1", &"valve_2"], "stage 2")
	for i: int in 3:
		if not _valve_amber(heart.core, i):
			fail("stage 2: valve %d is not amber on its outside" % i)
	heart.core.kill_valve(0)
	await tree.process_frame
	_expect_marks(marks, stage, [&"valve_1", &"valve_2"], "stage 2, one valve broken")
	if _iris_amber(heart.core):
		fail("stage 2: the iris is amber while it cannot be shot")

	await _settle(tree, heart, 3)
	_expect_marks(marks, stage, [&"anchor_0", &"anchor_1", &"anchor_2", &"anchor_3"], "stage 3")
	for cable: BossCable in heart.cables:
		cable.kill_weakpoint()
	heart.core.open_iris(60.0)
	for _i: int in 5:
		await tree.physics_frame
	_expect_marks(marks, stage, [&"iris"], "iris stage")
	if not _iris_amber(heart.core):
		fail("the open iris is not amber")
	_cleanup(tree, stage)


func test_each_stage_says_what_to_do() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	var pips: BossPips = hud.get_node("%BossPips")
	Events.boss_started.emit([4, 3, 4] as Array[int])
	_expect_goal(pips, "Break the arm joints")
	Events.boss_phase_changed.emit(2)
	_expect_goal(pips, "Get off the floor. Crack the valves")
	Events.boss_phase_changed.emit(3)
	_expect_goal(pips, "Cut the cables")
	Events.boss_weakpoint_destroyed.emit(&"anchor_1", 2)
	_expect_goal(pips, "Cut the cables")
	Events.boss_weakpoint_destroyed.emit(&"anchor_0", 0)
	_expect_goal(pips, "Shoot the eye")
	if tree.paused:
		fail("the goal line paused the game")
	tree.root.remove_child(hud)
	hud.free()


## Adding a clip moves the player's animation table, and the clip that was playing is held by address:
## the next play() then reads freed memory (signal 11 on CI). The Core must let go of it first.
func test_a_new_clip_is_added_with_nothing_playing() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var core: BossCore = stage.get_heart().core
	var player := core.get("_rig_player") as AnimationPlayer
	player.play(BossCore.CLIP_IDLE)
	core.set("_petals_down", true)
	var clip: StringName = core.call(&"_variant", BossCore.CLIP_IDLE)
	if player.is_playing():
		fail("a clip was added while another was playing")
	player.play(clip)
	core.call(&"_variant", BossCore.CLIP_IDLE)
	if not player.is_playing():
		fail("asking for a clip it already has stopped the player")
	_cleanup(tree, stage)


func _expect_goal(pips: BossPips, text: String) -> void:
	if not pips.has_method(&"goal_text"):
		fail("BossPips has no goal line (wanted '%s')" % text)
		return
	var got: String = pips.call(&"goal_text")
	if got != text:
		fail("goal line: wanted '%s', got '%s'" % [text, got])


func _expect_marks(marks: Node, stage: BossHeartStage, wanted: Array, label: String) -> void:
	var from: Vector3 = stage.global_position + Vector3(0.0, EYE_M, 20.0)
	marks.call(&"refresh", from)
	var got: Array = marks.call(&"marked_ids")
	got.sort()
	var want: Array = wanted.duplicate()
	want.sort()
	if str(got) != str(want):
		fail("%s: marked %s, wanted %s" % [label, got, want])
		return
	var nearest: StringName = marks.call(&"nearest_id")
	if want.is_empty():
		if nearest != &"":
			fail("%s: a marker with nothing live" % label)
		return
	var best: float = INF
	for id: StringName in want:
		best = minf(best, from.distance_to(marks.call(&"position_of", id)))
	if nearest == &"" or from.distance_to(marks.call(&"position_of", nearest)) > best + 0.01:
		fail("%s: the marker is on %s, not the nearest live one" % [label, nearest])


func _valve_amber(core: BossCore, index: int) -> bool:
	var mesh := (core.get("_rig_meshes") as Dictionary)["valve_%d" % index] as MeshInstance3D
	for s: int in mesh.mesh.get_surface_count():
		if mesh.mesh.surface_get_material(s).resource_name == "core_glow":
			continue
		var mat := mesh.get_surface_override_material(s) as ShaderMaterial
		if mat != null and mat.get_shader_parameter(&"emissive_enabled") == true:
			return true
	return false


func _iris_amber(core: BossCore) -> bool:
	var mesh := (core.get("_rig_meshes") as Dictionary)["frame"] as MeshInstance3D
	for s: int in mesh.mesh.get_surface_count():
		if mesh.mesh.surface_get_material(s).resource_name != "core_glow":
			continue
		var mat := mesh.get_surface_override_material(s) as ShaderMaterial
		var colour: Color = mat.get_shader_parameter(&"albedo_color")
		return colour != BossCore.VALVE_DARK
	return false


## Phase `n` with its parts in place and no attacks running.
func _settle(tree: SceneTree, heart: BossController, n: int) -> void:
	heart.start_phase(n)
	for _i: int in 80:
		for arm: BossArm in heart.arms:
			arm.advance(0.05)
		heart.core.advance(0.05)
		for cable: BossCable in heart.cables:
			cable.advance(0.05)
		await tree.physics_frame


## Where a player stands to shoot: the floor, the catwalk and under a crane hook, on the side the part is on.
func _eyes(stage: BossHeartStage, at: Vector3) -> Array[Vector3]:
	var base: Vector3 = stage.global_position
	var flat := Vector3(at.x - base.x, 0.0, at.z - base.z)
	var bearing: float = atan2(flat.x, flat.z) if flat.length() > 0.5 else 0.0
	var eyes: Array[Vector3] = []
	for turn: float in [-0.6, 0.0, 0.6]:
		var dir := Vector3(sin(bearing + turn), 0.0, cos(bearing + turn))
		eyes.append(base + dir * 13.0 + Vector3.UP * EYE_M)
		eyes.append(base + dir * 25.0 + Vector3.UP * (6.5 + EYE_M))
	var hooks: Array[Node3D] = stage.get_grapple_hooks()
	var near: Node3D = hooks[0]
	for hook: Node3D in hooks:
		if hook.global_position.distance_to(at) < near.global_position.distance_to(at):
			near = hook
	eyes.append(near.global_position + Vector3.DOWN * 1.0)
	return eyes


## Casts a ray from each eye through the drawn vertices of `mesh` (only the surfaces in `names`, all
## when empty) and wants them to land on `box`.
func _check_rays(tree: SceneTree, stage: BossHeartStage, label: String, mesh: MeshInstance3D,
		names: Array, box: Node3D) -> void:
	await tree.physics_frame
	var points: PackedVector3Array = _drawn_points(mesh, names)
	if points.is_empty():
		fail("%s: nothing drawn to aim at" % label)
		return
	var mid := Vector3.ZERO
	for p: Vector3 in points:
		mid += p
	mid /= points.size()
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var step: int = maxi(points.size() / 60, 1)
	var cast: int = 0
	var landed: int = 0
	for eye: Vector3 in _eyes(stage, mid):
		for i: int in range(0, points.size(), step):
			# aimed a hair inside the outline, as a player's crosshair on the shape is
			var aim: Vector3 = points[i].lerp(mid, 0.05)
			var query := PhysicsRayQueryParameters3D.create(eye, aim + eye.direction_to(aim) * 2.0, WEAK_MASK)
			query.collide_with_areas = true
			var hit: Dictionary = space.intersect_ray(query)
			cast += 1
			if not hit.is_empty() and hit.collider == box:
				landed += 1
	var share: float = float(landed) / float(cast)
	print("[weak-point] %s: %.0f%% of %d rays at the drawn shape hit" % [label, share * 100.0, cast])
	if share < MIN_HIT_SHARE:
		fail("%s: only %.0f%% of the rays at the drawn shape hit its hit area" % [label, share * 100.0])


## World positions of the skinned vertices.
func _drawn_points(mi: MeshInstance3D, names: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	for s: int in mi.mesh.get_surface_count():
		var source: Material = mi.mesh.surface_get_material(s)
		if not names.is_empty() and not names.has(source.resource_name if source != null else ""):
			continue
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / verts.size()
		for v: int in verts.size():
			var p := Vector3.ZERO
			for k: int in per:
				var w: float = weights[v * per + k]
				if w <= 0.0:
					continue
				var bind: int = bones[v * per + k]
				var bone: int = mi.skin.get_bind_bone(bind)
				if bone < 0:
					bone = skel.find_bone(mi.skin.get_bind_name(bind))
				p += w * (skel.get_bone_global_pose(bone) * mi.skin.get_bind_pose(bind) * verts[v])
			out.append(skel.global_transform * p)
	return out


func _load_stage(tree: SceneTree) -> BossHeartStage:
	var stage := (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	await tree.physics_frame
	stage.set_process(false)
	stage.get_heart().auto_advance = false
	return stage


func _cleanup(tree: SceneTree, stage: Node) -> void:
	tree.root.remove_child(stage)
	stage.free()
