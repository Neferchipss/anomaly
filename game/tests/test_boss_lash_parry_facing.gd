extends RefCounted
## The boss cable lash answers the tell you were shown (#1855): a real Player who faces the cyan flash
## parries the whip, so does one who turns to follow the tip, and one facing away from both is hit.

const PLAYER := preload("res://player/player.tscn")
const CableScene := preload("res://enemies/boss/boss_cable.tscn")
const STAGE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const TICK := 1.0 / 60.0
const BARE := "bare cable"

enum Look { FLASH, TIP, AWAY }

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_facing_the_flash_parries_and_facing_away_is_hit() -> void:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	for look: Look in [Look.FLASH, Look.TIP, Look.AWAY]:
		var cable: BossCable = CableScene.instantiate()
		cable.position = Vector3(0.0, 0.0, 12.0)
		root.add_child(cable)
		cable.set_process(false)
		cable.set_core_point(Vector3(0.0, 3.0, 0.0))
		_check_lash(root, cable, Vector3(0.0, 0.0, 6.0), look, BARE)
		root.remove_child(cable)
		cable.free()
	root.get_parent().remove_child(root)
	root.free()


## In the real boss stage, from two spots around the ring that are off the cable's anchor line.
func test_real_stage_spots_off_the_anchor_line() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for spot: Vector2 in [Vector2(10.0, 40.0), Vector2(15.0, -65.0)]: # radius (m), degrees off the cable
		for look: Look in [Look.FLASH, Look.TIP, Look.AWAY]:
			var stage: Node3D = (load(STAGE_PATH) as PackedScene).instantiate()
			tree.root.add_child(stage)
			await tree.physics_frame
			stage.set_process(false)
			var heart: BossController = null
			for child: Node in stage.get_children():
				if child is BossController:
					heart = child
			if heart == null:
				fail("no boss heart in the stage")
				return
			heart.auto_advance = false
			var cable: BossCable = heart.cables[0]
			cable.set_process(false)
			var centre: Vector3 = heart.global_position
			var bearing: float = atan2(cable.global_position.z - centre.z, cable.global_position.x - centre.x) \
					+ deg_to_rad(spot.y)
			var at := Vector3(centre.x + cos(bearing) * spot.x, cable.floor_y + 0.05,
					centre.z + sin(bearing) * spot.x)
			_check_lash(stage, cable, at, look, "stage r=%.0f %+.0f deg" % [spot.x, spot.y],
					stage.get_node("Player"))
			tree.root.remove_child(stage)
			stage.free()


## One lash at a player standing at `at`, facing per `look`, pressing parry as the whip starts.
func _check_lash(root: Node3D, cable: BossCable, at: Vector3, look: Look, where: String,
		player: Node3D = null) -> void:
	var hitstop: float = Tune.data.parry_hitstop_s
	Tune.data.parry_hitstop_s = 0.0
	var own: bool = player == null
	if own:
		player = PLAYER.instantiate()
		root.add_child(player)
	if not player.is_in_group(&"player"):
		player.add_to_group(&"player")
	player.set_physics_process(false)
	var parry: Node = player.get_node(^"Abilities/Parry")
	parry.set_physics_process(false)
	player.global_position = at
	var health: Node = player.get_node(^"Health")
	var before: float = health.health

	cable.lash(player)
	cable.advance(TICK)
	var flash: Vector3 = (cable.get_node("ParryTell") as Node3D).global_position
	var away: Vector3 = at - flash
	if where != BARE: # off the anchor line "away from the flash" can face the tip: turn from both
		away = _away_from_both(cable, at, flash)
	_face(player, away if look == Look.AWAY else flash - at)
	var pressed: bool = false
	var t: float = 0.0
	while t < 3.0 and cable.is_lashing():
		if look == Look.TIP and cable.state == BossCable.State.WHIP:
			_face(player, cable.get_tip_position() - at)
		parry.step(TICK)
		cable.advance(TICK)
		if not pressed and cable.state == BossCable.State.WHIP:
			pressed = parry.press()
		t += TICK

	var tag: String = "%s, facing %s" % [where, Look.keys()[look]]
	var taken: float = before - health.health
	if not pressed:
		fail("%s: the parry was never pressed" % tag)
	if look == Look.AWAY:
		if not is_equal_approx(taken, Tune.data.boss_cable_lash_damage):
			fail("%s: took %.1f, expected %.1f" % [tag, taken, Tune.data.boss_cable_lash_damage])
		if cable.get_severed_count() != 0:
			fail("%s: the cable was severed" % tag)
	else:
		if taken > 0.0:
			fail("%s: the lash hit for %.1f" % [tag, taken])
		if cable.get_severed_count() != 1:
			fail("%s: severed %d segments, expected 1" % [tag, cable.get_severed_count()])
	Tune.data.parry_hitstop_s = hitstop
	if own:
		root.remove_child(player)
		player.free()


## The heading opposite the middle of the flash and the side the whip comes in from: at least 90
## degrees from both, so outside the parry arc of either.
func _away_from_both(cable: BossCable, at: Vector3, flash: Vector3) -> Vector3:
	# the whip sweeps across the line from the cable's base to the player, starting on this side
	var from_base: Vector3 = at - cable.global_position
	var tip_side: Vector3 = -Vector3.UP.cross(Vector3(from_base.x, 0.0, from_base.z))
	var to_flash: Vector3 = flash - at
	var mid: float = lerp_angle(atan2(to_flash.z, to_flash.x), atan2(tip_side.z, tip_side.x), 0.5)
	return -Vector3(cos(mid), 0.0, sin(mid))


func _face(player: Node3D, toward: Vector3) -> void:
	player.rotation.y = atan2(-toward.x, -toward.z)
