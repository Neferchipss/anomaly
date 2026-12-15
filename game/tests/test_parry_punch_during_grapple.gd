extends RefCounted
## #2390: a perfect parry while grappling must not leave the camera in a fisheye view.
## The parry arm's punch (`parry_arm.gd` `_set_punch`) and the grapple FX's FOV kick
## (`grapple_fx.gd` `_apply_camera_fov`) both write `Camera3D.fov`; the grapple FX used to
## read the punch's change as an outside overwrite and stack its kick on top every frame.
## Numbers from the task: base FOV 75, grapple kick 6 deg (`grapple_fx_fov_kick_deg`),
## perfect punch 4 deg over 0.25 s (`parry_perfect_punch_deg`), steps of 1/60 s.

const GRAPPLE_FX_SCENE_PATH := "res://vfx/grapple/grapple_fx.tscn"
const ParryArmScript := preload("res://player/abilities/parry/parry_arm.gd")
const GrappleFxScript := preload("res://vfx/grapple/grapple_fx.gd")

const BASE_FOV := 75.0
const STEP_S := 1.0 / 60.0
const TOLERANCE := 0.01

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## A test camera holding the parry arm (as in `player.tscn`, `Camera/ParryArm`), plus a grapple FX
## bound to that camera. Nothing here is made current, so the `CombatFx` autoload's own grapple FX
## never binds to this camera.
func _make_rig() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	cam.fov = BASE_FOV
	var arm := Node3D.new()
	arm.name = "ParryArm"
	arm.set_script(ParryArmScript)
	cam.add_child(arm)
	var world := Node3D.new()
	world.add_child(cam)
	tree.root.add_child(world)
	var fx: Node = (load(GRAPPLE_FX_SCENE_PATH) as PackedScene).instantiate()
	fx.target_camera = cam
	tree.root.add_child(fx)
	await tree.process_frame
	# Driven by hand at 1/60 s so the frame rate of the test machine doesn't matter.
	arm.set_process(false)
	fx.set_process(false)
	return {"world": world, "cam": cam, "arm": arm, "fx": fx}


func _free_rig(rig: Dictionary) -> void:
	for key: String in ["fx", "world"]:
		var node: Node = rig.get(key)
		if is_instance_valid(node):
			node.queue_free()
	await (Engine.get_main_loop() as SceneTree).process_frame


## Steps both nodes for `seconds`, FX first then the arm (the arm sits deeper in the tree, so the
## FX's CanvasLayer runs first in a real frame too). Returns the largest FOV seen.
func _step(rig: Dictionary, seconds: float) -> float:
	var cam: Camera3D = rig["cam"]
	var fx: Node = rig["fx"]
	var arm: Node = rig["arm"]
	var highest: float = cam.fov
	var steps: int = roundi(seconds / STEP_S)
	for i: int in steps:
		fx.step(STEP_S)
		arm.step(STEP_S)
		highest = maxf(highest, cam.fov)
	return highest


func _kick_deg() -> float:
	return clampf(Tune.data.grapple_fx_fov_kick_deg * clampf(Tune.data.impact_feel_intensity, 0.0, 1.5), 0.0, 14.0)


func test_punch_mid_pull_never_goes_past_base_plus_kick() -> void:
	var rig: Dictionary = await _make_rig()
	var cam: Camera3D = rig["cam"]
	var fx: Node = rig["fx"]
	var arm: Node = rig["arm"]
	var limit: float = BASE_FOV + _kick_deg() + TOLERANCE

	Events.grapple_started.emit(null)
	var highest: float = _step(rig, 0.2)
	if not is_equal_approx(fx.get_fov_offset_deg(), _kick_deg()):
		fail("grapple kick should be at %.2f mid-pull, got %.2f" % [_kick_deg(), fx.get_fov_offset_deg()])
	# perfect parry mid-pull, then step past the 0.25 s punch
	arm._on_parry_perfect(null)
	highest = maxf(highest, _step(rig, 0.4))
	if highest > limit:
		fail("FOV during the punch reached %.2f, more than base + grapple kick (%.2f)" % [highest, limit])
	if absf(cam.fov - (BASE_FOV + _kick_deg())) > TOLERANCE:
		fail("FOV after the punch should be base + kick %.2f while still pulling, got %.2f" % [BASE_FOV + _kick_deg(), cam.fov])

	Events.grapple_ended.emit()
	highest = maxf(highest, _step(rig, 0.5))
	if absf(cam.fov - BASE_FOV) > TOLERANCE:
		fail("FOV after the grapple faded should be back at %.2f, got %.2f" % [BASE_FOV, cam.fov])
	if highest > limit:
		fail("FOV reached %.2f, more than base + grapple kick (%.2f)" % [highest, limit])
	await _free_rig(rig)


func test_punch_during_fade_out_returns_to_base() -> void:
	var rig: Dictionary = await _make_rig()
	var cam: Camera3D = rig["cam"]
	var arm: Node = rig["arm"]
	var limit: float = BASE_FOV + _kick_deg() + TOLERANCE

	Events.grapple_started.emit(null)
	var highest: float = _step(rig, 0.2)
	Events.grapple_ended.emit()
	highest = maxf(highest, _step(rig, 0.05))
	# the parry lands while the kick is still fading out
	arm._on_parry_perfect(null)
	highest = maxf(highest, _step(rig, 0.5))
	if highest > limit:
		fail("FOV reached %.2f, more than base + grapple kick (%.2f)" % [highest, limit])
	if absf(cam.fov - BASE_FOV) > TOLERANCE:
		fail("FOV after the punch and the fade should be back at %.2f, got %.2f" % [BASE_FOV, cam.fov])
	await _free_rig(rig)


func test_options_slider_still_becomes_the_new_base() -> void:
	var rig: Dictionary = await _make_rig()
	var cam: Camera3D = rig["cam"]

	Events.grapple_started.emit(null)
	_step(rig, 0.2)
	# the Options FOV slider writes the camera directly mid-grapple
	cam.fov = 90.0
	_step(rig, 0.1)
	Events.grapple_ended.emit()
	_step(rig, 0.5)
	if absf(cam.fov - 90.0) > TOLERANCE:
		fail("an outside FOV write should become the new base (90), got %.2f" % cam.fov)
	await _free_rig(rig)
