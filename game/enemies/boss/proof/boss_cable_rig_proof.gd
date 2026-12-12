extends Node3D
## Proof scene (#1015): floor-level frame strips of one rigged siphon cable in the real boss hall, one strip
## per state: idle sway, the cyan lash tell into the whip, and the anchor shot out (snapped, hanging dead).
## Time is stepped by hand so the strips are the same every run. Saves to `res://proof_out/` and quits.
## Run without --headless:
##   godot --path game --rendering-driver vulkan res://enemies/boss/proof/boss_cable_rig_proof.tscn

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const FRAME := Vector2i(640, 720)
const STEP := 1.0 / 60.0

var _view: SubViewport
var _camera: Camera3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proof_out"))
	var hall: Node = HALL.instantiate()
	add_child(hall)
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	var boss: Node3D = load("res://enemies/boss/boss_heart.tscn").instantiate()
	hall.add_child(boss)
	await get_tree().process_frame
	boss.set_process(false)
	boss.set_physics_process(false)
	_view = SubViewport.new()
	_view.size = FRAME
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_camera = Camera3D.new()
	_view.add_child(_camera)
	_camera.current = true

	var cables: Array[BossCable] = []
	for i: int in 4:
		var cable: BossCable = boss.get_node("Cable%d" % i) as BossCable
		cable.set_process(false)
		cable.reset()
		cable.set_weakpoint_enabled(true) # the Cut phase has the anchors live
		cables.append(cable)

	# side-on to the cable's vertical plane, on the floor
	_aim(Vector3(15.5, 1.7, -4.5), Vector3(5.5, 8.0, 5.5), 68.0)
	await _strip("idle", cables[0], [0.05, 0.9, 0.9, 0.9])

	# the lash, aimed at a spot outside the core where a player would stand
	var mark := Node3D.new()
	add_child(mark)
	mark.global_position = Vector3(-13.0, 0.0, 3.0)
	_aim(Vector3(1.0, 1.7, 20.0), Vector3(-10.0, 7.0, 7.0), 74.0)
	cables[1].lash(mark)
	var tell: ParryTell = cables[1].get_node("ParryTell") as ParryTell
	tell.set_process(false) # it times itself in real time; the strip steps it by hand instead
	var swing: float = Tune.data.boss_cable_lash_swing_s
	var whip: float = Tune.data.boss_cable_lash_whip_s
	await _strip("lash", cables[1], [0.1, 0.3, 0.1 + swing, 0.5 * whip], tell)

	_aim(Vector3(19.0, 1.7, 0.0), Vector3(9.0, 8.0, -9.0), 68.0)
	for i: int in 30:
		cables[3].advance(STEP) # it hangs live toward the core first, so the snap has somewhere to fall from
	cables[3].kill_weakpoint()
	print("snapped: cut=%s" % cables[3].is_cut())
	await _strip("snapped", cables[3], [0.05, 0.35, 0.5, 2.6])
	get_tree().quit()


func _aim(from: Vector3, at: Vector3, fov: float) -> void:
	_camera.global_position = from
	_camera.look_at(at)
	_camera.fov = fov


## Four frames left to right, `waits[i]` seconds of game time before each, saved as one image.
func _strip(label: String, cable: BossCable, waits: Array, tell: ParryTell = null) -> void:
	var sheet := Image.create(FRAME.x * waits.size(), FRAME.y, false, Image.FORMAT_RGBA8)
	for i: int in waits.size():
		var t: float = 0.0
		while t < float(waits[i]) - STEP * 0.5:
			cable.advance(STEP)
			if tell != null and tell.is_active():
				tell._process(STEP)
				tell.set_process(false)
			t += STEP
		for f: int in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = _view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, FRAME), Vector2i(FRAME.x * i, 0))
		sheet.fill_rect(Rect2i(FRAME.x * i, 0, 3, FRAME.y), Color.WHITE)
		print("%s frame %d: state=%s" % [label, i, BossCable.State.keys()[cable.state]])
	sheet.save_png("res://proof_out/task-1015-%s.png" % label)
