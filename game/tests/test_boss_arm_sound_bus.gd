extends RefCounted
## #1626: the boss's Piston Arms play on the effects bus, so the SOUND EFFECTS slider turns them down.

const ArmScene := preload("res://enemies/boss/boss_arm.tscn")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_piston_arm_audio_is_on_the_effects_bus() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	var arm: BossArm = ArmScene.instantiate()
	arm.set_physics_process(false)
	root.add_child(arm)
	# Run alone, the file starts before the tree has processed a frame: wait so `_ready` has run.
	if not arm.is_node_ready():
		await tree.process_frame
	var audio := arm.get_node_or_null(^"Audio") as AudioStreamPlayer3D
	var sfx: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	if audio == null:
		fail("The Piston Arm has no Audio player")
	elif String(sfx).to_lower() != "sfx":
		fail("Setup: no effects bus to route to (got %s)" % sfx)
	elif audio.bus != sfx:
		fail("The Piston Arm's Audio plays on %s, not the effects bus %s" % [audio.bus, sfx])
	tree.root.remove_child(root)
	root.free()
