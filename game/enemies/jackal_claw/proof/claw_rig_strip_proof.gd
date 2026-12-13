extends Node3D
## Proof (#955): a pack of rigged Claws with their real AI in Level 1's Dry Cistern, seen from the
## player's eye. Saves a frame strip (run, tell, strike, parry stagger, both deaths) to
## `res://proof_out/task-955-strip.png` and quits. Run windowed:
## godot --path game res://enemies/jackal_claw/proof/claw_rig_strip_proof.tscn

const CisternScene := preload("res://levels/level1/l1_a1_dry_cistern.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
const CELL := Vector2i(640, 360)

class Dummy extends Node3D:
	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass

var _target: Dummy
var _claws: Array[Node3D] = []
var _frames: Array[Image] = []


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	var level: Node = CisternScene.instantiate()
	for node_name: String in ["Player", "HUD"]:
		var node: Node = level.get_node(node_name)
		level.remove_child(node)
		node.free()
	add_child(level)
	add_child(AttackTokenPoolScript.new())
	_target = Dummy.new()
	_target.position = Vector3(0.0, 0.05, 8.0)
	add_child(_target)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.position = Vector3(0.0, Tune.data.player_eye_height_m, 0.0)
	camera.fov = Tune.data.player_fov_deg
	_target.add_child(camera)
	camera.current = true
	for x: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		var claw: Node3D = ClawScene.instantiate()
		claw.position = Vector3(x, 0.05, -3.0 - absf(x) * 0.3)
		claw.rotation_degrees.y = 180.0
		add_child(claw)
		claw.call(&"set_target", _target)
		_claws.append(claw)
	_run()


func _run() -> void:
	for i: int in 3:
		await _wait(0.14)
		await _shot()
	# First tell and strike of whichever Claw attacks first.
	var attacker: Node3D = await _until(func(c: Node3D) -> bool: return c.call(&"is_cyan_tell_active"))
	await _wait(0.4)
	await _shot()
	await _until(func(c: Node3D) -> bool: return c == attacker and not c.call(&"is_cyan_tell_active"))
	await _wait(0.04)
	await _shot()
	var parried: Node3D = await _until(func(c: Node3D) -> bool: return c.call(&"is_parryable"))
	parried.call(&"try_parry")
	for i: int in 2:
		await _wait(0.35)
		await _shot()
	# Both deaths side by side, in front of the camera.
	var dying: Array[Node3D] = []
	for claw: Node3D in _claws:
		if claw != parried and dying.size() < 2:
			dying.append(claw)
		else:
			claw.queue_free()
	_claws = dying
	for i: int in 2:
		dying[i].set(&"ai_enabled", false)
		dying[i].set(&"velocity", Vector3.ZERO)
		dying[i].position = Vector3(-1.1 + 2.2 * i, 0.05, 4.4)
		dying[i].rotation = Vector3(0.0, PI, 0.0)
	await _wait(0.8)
	await _shot()
	dying[0].get(&"damageable").call(&"force_kill", null, false)
	dying[1].get(&"damageable").call(&"force_kill", null, true)
	for seconds: float in [0.1, 0.15, 0.2]:
		await _wait(seconds)
		await _shot()
	_save()
	get_tree().quit()


func _wait(seconds: float) -> void:
	for _i: int in roundi(seconds * float(Engine.physics_ticks_per_second)):
		await get_tree().physics_frame


func _until(check: Callable) -> Node3D:
	for _i: int in 1200:
		for claw: Node3D in _claws:
			if is_instance_valid(claw) and not claw.get(&"is_dead") and check.call(claw):
				return claw
		await get_tree().physics_frame
	push_error("claw_rig_strip_proof: timed out")
	get_tree().quit(1)
	return null


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	_frames.append(image)


func _save() -> void:
	var columns := 2
	var rows: int = ceili(_frames.size() / float(columns))
	var sheet := Image.create(CELL.x * columns, CELL.y * rows, false, Image.FORMAT_RGB8)
	for i: int in _frames.size():
		sheet.blit_rect(_frames[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	sheet.save_png("res://proof_out/task-955-strip.png")
