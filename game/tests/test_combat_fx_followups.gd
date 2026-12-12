extends RefCounted
## #702 playtest follow-ups: one owner of the grapple FOV kick, audible perch landings, and the
## enemy / boss audio mounted outside Level 1.

const PLAYER_SCENE := preload("res://player/player.tscn")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


## A player standing on a floor, in the tree.
func _make_world() -> Node3D:
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)
	var player: Node = PLAYER_SCENE.instantiate()
	player.name = "Player"
	world.add_child(player)
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	return world


func _free_world(world: Node3D) -> void:
	world.get_parent().remove_child(world)
	world.free()


func test_only_grapple_fx_writes_the_fov_while_combat_fx_is_mounted() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world: Node3D = _make_world()
	await tree.physics_frame
	_check(tree.has_group(&"grapple_fx"), "no GrappleFx mounted by CombatFx")
	var grapple: Node = world.get_node(^"Player/Abilities/Grapple")
	var camera: Camera3D = world.get_node(^"Player/Camera") as Camera3D
	var point := Node3D.new()
	world.add_child(point)
	grapple.set(&"active_point", point) # pulling
	var before: float = camera.fov
	grapple.call(&"_update_fov", 1.0)
	_check(is_equal_approx(camera.fov, before), "grapple.gd kicked the FOV too: %.1f -> %.1f" % [before, camera.fov])
	grapple.set(&"active_point", null)
	_free_world(world)


func test_a_grapple_hop_landing_is_audible() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world: Node3D = _make_world()
	for i: int in 10:
		await tree.physics_frame
	var player: Player = world.get_node(^"Player") as Player
	var audio: PlayerMovementAudio = player.get_node(^"MovementAudio") as PlayerMovementAudio
	var cues: Array[StringName] = []
	audio.sound_played.connect(func(cue: StringName, _db: float, _metal: bool) -> void: cues.append(cue))
	player.launch(Vector3(0.0, Tune.data.grapple_exit_hop_mps, 0.0), &"grapple")
	for i: int in 90:
		await tree.physics_frame
	_check(cues.count(&"landing") == 1, "grapple hop landing made no single thump: %s" % [cues])
	_free_world(world)


func test_enemy_and_boss_audio_are_mounted() -> void:
	for level: int in [1, 2, 3]:
		var root: Node = (load("res://levels/level%d/level_%d.tscn" % [level, level]) as PackedScene).instantiate()
		for rig: String in ["JackalClawAudio", "JackalPouncerAudio"]:
			_check(root.get_node_or_null(NodePath(rig)) != null, "level_%d has no %s" % [level, rig])
		root.free()
	var boss: Node = (load("res://enemies/boss/boss_heart.tscn") as PackedScene).instantiate()
	_check(boss.get_node_or_null(^"BossAudio") is BossAudio, "BossHeart has no BossAudio")
	boss.free()
