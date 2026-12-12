extends RefCounted
## Headless tests for the Rage dash look (#1151): `res://vfx/rage/rage_dash_fx.gd`, mounted by the Rage overlay.
## It reacts only to `started(direction)` / `ended()` of `Player/Abilities/RageDash`.

const RageDashFxScript := preload("res://vfx/rage/rage_dash_fx.gd")
const RageOverlayScene := preload("res://vfx/rage/rage_overlay.tscn")
const GrappleFxScene := preload("res://vfx/grapple/grapple_fx.tscn")
const SettingsScript := preload("res://ui/options/settings.gd")
const TICK := 1.0 / 60.0


## Stands in for `Player/Abilities/RageDash`.
class FakeDash:
	extends Node

	signal started(direction: Vector3)
	signal ended()


var _failed: Array[String] = []
var _nodes: Array[Node] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failed.append(msg)


func _add(node: Node, parent: Node = null) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	(parent if parent != null else tree.root).add_child(node)
	_nodes.append(node)
	return node


func _cleanup() -> void:
	_nodes.reverse() # effects go before the camera they bound
	for node: Node in _nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()
	_nodes.clear()


func _camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = Tune.data.player_fov_deg
	_add(cam)
	cam.current = true
	return cam


func _spawn() -> Dictionary:
	var cam: Camera3D = _camera()
	var dash := FakeDash.new()
	_add(dash)
	var fx: RageDashFx = RageDashFxScript.new()
	_add(fx)
	fx.bind_dash(dash)
	return {"cam": cam, "dash": dash, "fx": fx}


func _run(fx: RageDashFx, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		var dt: float = minf(TICK, left)
		fx.step(dt)
		left -= dt


func _set_reduce(value: Variant) -> Variant:
	var settings: Settings = SettingsScript.shared()
	var prev: Variant = settings.get_value(&"reduce_flashing")
	settings.set_value(&"reduce_flashing", value)
	return prev


func test_started_raises_effect_and_ended_with_tail_clears_it() -> void:
	var s: Dictionary = _spawn()
	var fx: RageDashFx = s["fx"]
	var cam: Camera3D = s["cam"]
	var base: float = Tune.data.player_fov_deg
	_check(not fx.is_active(), "effect active before any dash")
	s["dash"].started.emit(Vector3(0.0, 0.0, -1.0))
	_run(fx, 0.1)
	_check(fx.is_active() and fx.is_dashing(), "started did not raise the effect")
	_check(fx.are_lines_visible(), "speed lines not visible mid-dash")
	_check(cam.fov > base + 7.0, "FOV not kicked mid-dash: %f vs base %f" % [cam.fov, base])
	s["dash"].ended.emit()
	_run(fx, 0.1)
	_check(fx.is_active(), "effect gone before the 0.2 s tail finished")
	_run(fx, 0.11)
	_check(not fx.is_active(), "effect still active 0.21 s after ended")
	_check(not fx.are_lines_visible(), "speed lines still visible after the tail")
	_check(cam.fov == base, "FOV is %f, expected exactly the Options base %f" % [cam.fov, base])
	_cleanup()


func test_fov_returns_to_changed_options_base() -> void:
	var s: Dictionary = _spawn()
	var cam: Camera3D = s["cam"]
	var saved: float = Tune.data.player_fov_deg
	Tune.data.player_fov_deg = 82.0
	cam.fov = 82.0
	s["dash"].started.emit(Vector3.FORWARD)
	_run(s["fx"], 0.15)
	s["dash"].ended.emit()
	_run(s["fx"], 0.25)
	_check(cam.fov == 82.0, "FOV %f did not return to the Options base 82" % cam.fov)
	Tune.data.player_fov_deg = saved
	_cleanup()


func test_dash_during_grapple_pull_leaves_no_stuck_fov() -> void:
	var cam: Camera3D = _camera()
	var base: float = cam.fov
	var grapple: Node = GrappleFxScene.instantiate()
	_add(grapple)
	var dash := FakeDash.new()
	_add(dash)
	var fx: RageDashFx = RageDashFxScript.new()
	_add(fx)
	fx.bind_dash(dash)
	var point := Node3D.new()
	_add(point)
	Events.grapple_started.emit(point)
	for i in 6:
		fx.begin_frame()
		grapple.step(TICK)
		fx.finish_frame(TICK)
	# the dash cuts the rope: grapple ends, the dash starts right behind it
	Events.grapple_ended.emit()
	dash.started.emit(Vector3.FORWARD)
	for i in 9:
		fx.begin_frame()
		grapple.step(TICK)
		fx.finish_frame(TICK)
	dash.ended.emit()
	for i in 40:
		fx.begin_frame()
		grapple.step(TICK)
		fx.finish_frame(TICK)
	_check(absf(cam.fov - base) <= 0.01, "FOV stuck at %f after grapple + dash, base %f" % [cam.fov, base])
	_cleanup()


func test_reduce_flashing_drops_lines_and_halves_the_kick() -> void:
	var prev: Variant = _set_reduce(true)
	var s: Dictionary = _spawn()
	var fx: RageDashFx = s["fx"]
	var cam: Camera3D = s["cam"]
	var base: float = Tune.data.player_fov_deg
	s["dash"].started.emit(Vector3.FORWARD)
	_run(fx, 0.1)
	_check(not fx.are_lines_visible(), "speed lines visible with reduce_flashing on")
	var kick: float = cam.fov - base
	_check(absf(kick - RageDashFx.FOV_KICK_DEG * 0.5) <= 0.01, "reduced kick is %f, expected %f" % [kick, RageDashFx.FOV_KICK_DEG * 0.5])
	s["dash"].ended.emit()
	_run(fx, 0.25)
	_check(cam.fov == base, "FOV not back to base with reduce_flashing")
	_set_reduce(prev)
	_cleanup()


func test_speed_lines_keep_the_crosshair_area_clear() -> void:
	var s: Dictionary = _spawn()
	s["dash"].started.emit(Vector3.FORWARD)
	_run(s["fx"], 0.1)
	var safe: float = s["fx"].get_safe_radius()
	_check(safe >= 0.5, "safe radius %f too small to protect the crosshair" % safe)
	_check(is_equal_approx(safe, float(Tune.data.rage_overlay_safe_radius)), "safe radius not the Rage overlay's")
	var rect: ColorRect = s["fx"].get_node("Root/SpeedLines")
	_check(rect.mouse_filter == Control.MOUSE_FILTER_IGNORE, "speed lines must ignore the mouse")
	_cleanup()


func test_trail_only_on_the_ground_and_fades_in_half_a_second() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_add(floor_body)
	var body := CharacterBody3D.new()
	var body_shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	body_shape.shape = cap
	body_shape.position.y = 1.0
	body.add_child(body_shape)
	var abilities := Node.new()
	abilities.name = "Abilities"
	body.add_child(abilities)
	var dash := FakeDash.new()
	dash.name = "RageDash"
	abilities.add_child(dash)
	body.position = Vector3(0.0, 0.5, 0.0)
	_add(body)
	_camera()
	var fx: RageDashFx = RageDashFxScript.new()
	_add(fx)
	fx.bind_dash(dash)
	# in the air: no trail
	dash.started.emit(Vector3.FORWARD)
	_check(fx.get_trail_count() == 0, "a trail was laid in the air")
	dash.ended.emit()
	_run(fx, 0.3)
	# let the body settle on the floor
	for i in 30:
		body.velocity.y -= 1.0
		body.move_and_slide()
		await tree.physics_frame
	_check(body.is_on_floor(), "test body never reached the floor")
	dash.started.emit(Vector3.FORWARD)
	_check(fx.get_trail_count() == 1, "no trail on the ground")
	dash.ended.emit()
	_run(fx, 0.3)
	_check(fx.get_trail_count() == 1, "trail gone after 0.3 s, should last about 0.5 s")
	_run(fx, 0.35)
	_check(fx.get_trail_count() == 0, "trail still there well past 0.5 s")
	_cleanup()


func test_rage_overlay_mounts_the_dash_fx() -> void:
	var overlay: Node = RageOverlayScene.instantiate()
	_add(overlay)
	var found: Node = overlay.get_node_or_null("RageDashFx")
	_check(found is RageDashFx, "RageOverlay did not mount a RageDashFx child")
	_cleanup()


func test_cancelled_dash_with_unbound_dash_node_is_clean() -> void:
	var s: Dictionary = _spawn()
	var cam: Camera3D = s["cam"]
	var base: float = cam.fov
	s["dash"].started.emit(Vector3.FORWARD)
	_run(s["fx"], 0.05)
	# the player node goes away mid-dash (level change)
	s["dash"].get_parent().remove_child(s["dash"])
	_run(s["fx"], 0.3)
	_check(not s["fx"].is_active(), "effect stuck after the dash node left the tree")
	_check(cam.fov == base, "FOV stuck after the dash node left the tree")
	s["dash"].free()
	_cleanup()
