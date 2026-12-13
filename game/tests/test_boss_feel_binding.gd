extends RefCounted
## The hall spawns its heart after BossFeel is ready (#1915): the arms and cables of every attempt
## must be bound so slams and cuts shake the camera, and the kill must not mute the Music bus.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _is_bound(sig: Signal, feel: BossFeel) -> bool:
	for c: Dictionary in sig.get_connections():
		if (c["callable"] as Callable).get_object() == feel:
			return true
	return false


func _check_shakes(stage: BossHeartStage, feel: BossFeel, label: String) -> void:
	var heart: BossController = stage.get_heart()
	for arm: BossArm in heart.arms:
		if not _is_bound(arm.attack_started, feel):
			fail("%s: %s is not bound" % [label, arm.name])
	for cable: BossCable in heart.cables:
		if not _is_bound(cable.cut, feel):
			fail("%s: %s is not bound" % [label, cable.name])
	var sent: int = feel.trauma_sent_count
	heart.cables[0].cut.emit()
	if feel.trauma_sent_count <= sent:
		fail("%s: a cable cut sent no camera shake" % label)
	sent = feel.trauma_sent_count
	heart.arms[0].attack_started.emit(&"slam")
	feel.step(heart.arms[0].tell_seconds(&"slam") + 0.05)
	if feel.trauma_sent_count <= sent:
		fail("%s: an arm slam sent no camera shake" % label)


func test_every_attempt_shakes_and_the_kill_keeps_the_music_bus() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	for _i: int in 4:
		await tree.physics_frame
	var feel := stage.find_children("*", "BossFeel", true, false)[0] as BossFeel
	feel.auto_step = false
	var player := stage.get_node("Player") as Node3D

	stage.begin_fight(player)
	_check_shakes(stage, feel, "first attempt")

	var old_heart: int = stage.get_heart().get_instance_id()
	stage.reset_fight() # a Phase 1 death: the hall builds a fresh heart
	for _i: int in 2: # the old heart still hears `Events` until it is freed
		await tree.process_frame
	if stage.get_heart().get_instance_id() == old_heart:
		fail("the retry did not build a fresh heart")
	stage.begin_fight(player)
	_check_shakes(stage, feel, "Phase 1 retry")

	var music: int = AudioServer.get_bus_index(&"Music")
	Events.boss_defeated.emit()
	if AudioServer.is_bus_mute(music):
		fail("the kill muted the Music bus, so the finisher hit and boss_end are not heard")

	AudioServer.set_bus_mute(music, false)
	Engine.time_scale = 1.0
	tree.root.remove_child(stage)
	stage.free()
