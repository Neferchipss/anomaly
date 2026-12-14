extends RefCounted
## Design numbers for the final boss (DESIGN.md → Final boss, D-004). Test only: these pin the
## tells, damage windows and anchor height to the values the design gives, so a tuning edit
## that drifts from the design fails here instead of in a playtest.

const BossFeelScript := preload("res://vfx/boss/boss_feel.gd")
const BossControllerScript := preload("res://enemies/boss/boss_controller.gd")
const STAGE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const GEYSER_TELL_S := 1.5

var _failed: Array[String] = []


func _check_float(field: String, expected: float, lo: float = NAN, hi: float = NAN) -> void:
	var value: float = Tune.data.get(field)
	if is_nan(lo):
		if not is_equal_approx(value, expected):
			_failed.append("%s is %s, design says %s" % [field, value, expected])
	elif value < lo or value > hi:
		_failed.append("%s is %s, design says %s to %s" % [field, value, lo, hi])


func test_arm_tells_and_windows() -> void:
	_check_float("boss_slam_tell_s", 1.1)
	_check_float("boss_sweep_tell_s", 1.0)
	_check_float("boss_arm_sweep_height_m", 1.1)
	_check_float("boss_jab_tell_s", 0.475)
	_check_float("boss_arm_expose_s", 3.0)
	_check_float("boss_arm_joint_exposed_multiplier", 1.5)


func test_core_and_cable_tells() -> void:
	_check_float("boss_core_plasma_tell_s", 0.9)
	_check_float("boss_core_breath_tell_s", 1.0)
	_check_float("boss_cable_groan_s", 1.2)
	_check_float("boss_cable_lash_tell_s", 0.5)
	_check_float("boss_cable_cut_stagger_s", 1.5)


func test_damage_window_iris_and_anchor_height() -> void:
	_check_float("boss_window_s", 4.0)
	_check_float("boss_iris_open_s", 6.0)
	# Build note: target 16-17 m for the anchors (the field holds the chosen value in that band).
	_check_float("boss_anchor_height_m", 0.0, 16.0, 17.0)


func test_slowmo_at_phase_end() -> void:
	if not is_equal_approx(BossFeelScript.SLOWMO_S, 1.0):
		_failed.append("BossFeel.SLOWMO_S is %s, design says 1.0" % BossFeelScript.SLOWMO_S)


func test_weakpoints_per_phase() -> void:
	var expected: Array[int] = [4, 3, 4]
	var actual: Array[int] = BossControllerScript.WEAKPOINTS_PER_PHASE
	var same := actual.size() == expected.size()
	if same:
		for i: int in range(expected.size()):
			if actual[i] != expected[i]:
				same = false
	if not same:
		_failed.append("WEAKPOINTS_PER_PHASE is %s, design says %s (4 joints, 3 valves, 4 anchors)" % [actual, expected])


func test_slag_geyser_tell() -> void:
	var packed: PackedScene = load(STAGE_PATH) as PackedScene
	if packed == null:
		_failed.append("failed to load %s" % STAGE_PATH)
		return
	var stage: Node = packed.instantiate()
	var geysers: Array[SlagGeyser] = []
	_collect_geysers(stage, geysers)
	if geysers.is_empty():
		_failed.append("no SlagGeyser in %s" % STAGE_PATH)
	for geyser: SlagGeyser in geysers:
		if not is_equal_approx(geyser.tell_s, GEYSER_TELL_S):
			_failed.append("%s tell_s is %s, design says %s (1.5 s orange glow)" % [geyser.name, geyser.tell_s, GEYSER_TELL_S])
	stage.free()


func _collect_geysers(node: Node, out: Array[SlagGeyser]) -> void:
	if node is SlagGeyser:
		out.append(node as SlagGeyser)
	for child: Node in node.get_children():
		_collect_geysers(child, out)


## #1604: mounted the way the stage mounts it (at `BossAnchor`, the plinth top 1.5 m above the hall
## floor), the cables lie on the hall floor with their anchors 16-17 m up, the valves sit 9-11 m up
## and the Core's base sits on the plinth.
func test_mounted_at_the_anchor_parts_meet_the_hall() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	const PLINTH_TOP := 1.5
	var anchor := Node3D.new()
	anchor.position = Vector3(0.0, PLINTH_TOP, 0.0)
	tree.root.add_child(anchor)
	var heart: BossController = (load("res://enemies/boss/boss_heart.tscn") as PackedScene).instantiate()
	heart.auto_advance = false
	anchor.add_child(heart)
	while not heart.is_node_ready():
		await tree.process_frame
	for cable: BossCable in heart.cables:
		if absf(cable.floor_y) > 0.05:
			_failed.append("%s floor_y is %s, the hall floor is 0" % [cable.name, cable.floor_y])
		var top: float = cable.anchor.global_position.y
		if top < 16.0 or top > 17.0:
			_failed.append("%s anchor is %s m up, design says 16-17 m" % [cable.name, top])
	for i: int in 3:
		var y: float = heart.core.get_valve_hitbox(i).global_position.y
		if y < 9.0 or y > 11.0:
			_failed.append("valve %d is %s m up, design says 9-11 m" % [i, y])
	var base: float = heart.core.global_position.y + heart.core.get_hang_height()
	if absf(base - PLINTH_TOP) > 0.3:
		_failed.append("the Core's base is at %s m, the plinth top is %s m" % [base, PLINTH_TOP])
	anchor.get_parent().remove_child(anchor)
	anchor.free()
