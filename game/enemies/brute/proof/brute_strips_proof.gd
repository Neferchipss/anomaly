extends Node3D
## Proof (#1798): the rigged Brute in the Overpass Plaza, one frame strip per action, seen from the player's eye
## height with the game's field of view. The Brute's own AI functions run every attack; a dummy stands where the
## player would be hit. Writes `proof_out/task-1798-strips-<n>.png` and quits.
##
##   godot --path game --rendering-driver vulkan --fixed-fps 60 res://enemies/brute/proof/brute_strips_proof.tscn

const BruteScene := preload("res://enemies/brute/brute.tscn")
const PlazaScene := preload("res://levels/level3/l3_a2_overpass_plaza.tscn")

const AT := Vector3(10.0, 0.05, 2.0)
const EYE_M := 1.7
const FRAME := Vector2i(360, 270)

## name, what starts it, where the dummy stands (metres ahead of the Brute), camera (side, ahead), seconds to shoot.
const SHOTS: Array = [
	["walk", "walk", 30.0, Vector2(5.0, 5.5), [0.4, 0.55, 0.7, 0.85, 1.0, 1.15]],
	["gatling", "gatling", 10.0, Vector2(4.0, 6.5), [0.3, 0.9, 1.3, 2.0, 2.7, 3.2]],
	["backhand", "backhand", 2.8, Vector2(3.0, 5.5), [0.05, 0.3, 0.5, 0.6, 0.75, 1.0]],
	["stomp", "stomp", 3.0, Vector2(5.0, 4.5), [0.05, 0.35, 0.65, 0.8, 0.95, 1.3]],
	["charge wind-up + charge", "charge", 16.0, Vector2(3.5, 10.0), [0.1, 0.4, 0.75, 0.95, 1.1, 1.3]],
	["wall stun", "wall_stun", 16.0, Vector2(4.5, 4.5), [0.05, 0.2, 0.5, 1.0, 1.6, 2.1]],
	["stagger", "stagger", 16.0, Vector2(4.5, 4.5), [0.05, 0.15, 0.4, 0.7, 0.9, 1.1]],
	["hit react", "hit", 30.0, Vector2(4.5, 4.5), [0.0, 0.05, 0.1, 0.15, 0.2, 0.35]],
	["death", "death", 16.0, Vector2(1.5, 6.5), [0.05, 0.3, 0.6, 0.85, 1.0, 1.15]],
]
const PER_SHEET := 5


class Dummy:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


var _view: Camera3D
var _label: Label


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 960))
	get_window().content_scale_size = Vector2i(1280, 960)
	var plaza: Node = PlazaScene.instantiate()
	add_child(plaza)
	for layer_node: Node in plaza.find_children("*", "CanvasLayer", true, false):
		(layer_node as CanvasLayer).visible = false
	_view = Camera3D.new()
	_view.fov = 68.0
	add_child(_view)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	for hud: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if hud != layer:
			(hud as CanvasLayer).visible = false
	_label = Label.new()
	_label.position = Vector2(230, 170)
	_label.add_theme_font_size_override(&"font_size", 54)
	_label.add_theme_constant_override(&"outline_size", 12)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	layer.add_child(_label)
	for i: int in 30:
		await get_tree().physics_frame

	var rows: Array[Image] = []
	for shot: Array in SHOTS:
		rows.append(await _shoot(shot))
	for sheet: int in ceili(rows.size() / float(PER_SHEET)):
		var part: Array[Image] = rows.slice(sheet * PER_SHEET, (sheet + 1) * PER_SHEET)
		var image := Image.create(part[0].get_width(), FRAME.y * part.size(), false, part[0].get_format())
		for r: int in part.size():
			image.blit_rect(part[r], Rect2i(Vector2i.ZERO, part[r].get_size()), Vector2i(0, r * FRAME.y))
		DirAccess.make_dir_recursive_absolute("res://proof_out")
		image.save_png("res://proof_out/task-1798-strips-%d.png" % (sheet + 1))
	get_tree().quit()


func _shoot(shot: Array) -> Image:
	var forward := Vector3(0.0, 0.0, 1.0) # the Brute is turned to face +Z, toward the player's spawn
	var target := Dummy.new()
	var target_camera := Camera3D.new()
	target_camera.name = "Camera"
	target_camera.position.y = EYE_M
	target.add_child(target_camera)
	add_child(target)
	target.global_position = AT + forward * float(shot[2])
	var brute: Brute = BruteScene.instantiate()
	brute.position = AT
	brute.rotation.y = PI
	add_child(brute)
	brute.set_target(target)
	for busy: String in ["_cooldown_left", "_melee_cooldown_left", "_charge_cooldown_left"]:
		brute.set(busy, 999.0)
	var at: Vector2 = shot[3]
	_view.global_position = AT + forward * at.y + Vector3(at.x, EYE_M, 0.0)
	_view.look_at(AT + forward * 1.2 + Vector3.UP * 1.7)
	_view.make_current()
	for i: int in 20:
		await get_tree().physics_frame
	_start(brute, String(shot[1]))

	var times: Array = shot[4]
	var strip: Image = null
	var spent: int = 0
	for f: int in times.size():
		while spent < roundi(float(times[f]) * 60.0):
			await get_tree().physics_frame
			spent += 1
		_label.text = "%s %.2f s" % [shot[0], float(times[f])]
		await RenderingServer.frame_post_draw
		var frame: Image = get_viewport().get_texture().get_image()
		spent += 1 # waiting for the draw passed one fixed frame
		frame = frame.get_region(Rect2i(frame.get_size() / 6, frame.get_size() * 2 / 3))
		frame.resize(FRAME.x, FRAME.y, Image.INTERPOLATE_LANCZOS)
		if strip == null:
			strip = Image.create(FRAME.x * times.size(), FRAME.y, false, frame.get_format())
		strip.blit_rect(frame, Rect2i(Vector2i.ZERO, FRAME), Vector2i(f * FRAME.x, 0))
	brute.queue_free()
	target.queue_free()
	for i: int in 5:
		await get_tree().physics_frame
	return strip


func _start(brute: Brute, what: String) -> void:
	var ok: bool = true
	match what:
		"walk":
			brute.set("_cooldown_left", 999.0)
		"gatling":
			brute.set("_cooldown_left", 0.0)
			ok = brute.start_gatling_now()
		"backhand":
			ok = brute.start_backhand_now()
		"stomp":
			ok = brute.start_stomp_now()
		"charge":
			brute.call(&"_on_drum_hitbox_broken", &"feed_drum")
			brute.set("_charge_cooldown_left", 999.0)
			ok = brute.start_charge_now()
		"wall_stun":
			brute.call(&"_end_charge", true)
		"stagger":
			brute.apply_stagger(1.2)
		"hit":
			brute.ai_enabled = false
			brute.get_visual().trigger_hit_flash(false)
		"death":
			brute.damageable.force_kill(null, false)
	if not ok:
		push_error("brute_strips_proof: %s did not start" % what)
