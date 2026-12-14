extends Node
## Proof pictures for #2261 (only the parry hand stays): the real player in Level 1, every gun form
## idle, firing and through its reload, the parry, the moves, and the widest and narrowest views.
## Saves PNGs to `res://proof_out/<tag>/`. Not part of the game.
## Run: godot --path game --rendering-driver vulkan --fixed-fps 60 res://weapons/dev/no_hands_proof.tscn -- after

const LEVEL := "res://levels/level1/level_1.tscn"
const MODES: Array[StringName] = [&"pistol", &"rifle", &"volley"]
const SIZES: Dictionary = {"16x9": Vector2i(1280, 720), "21x9": Vector2i(1680, 720)}

var _dir: String = "res://proof_out/after"
var _player: Node3D
var _camera: Camera3D
var _gun: Node3D
var _anim: Node


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		_dir = "res://proof_out/%s" % args[0]
	DirAccess.make_dir_recursive_absolute(_dir)
	get_window().size = SIZES["16x9"]
	if args.has("film"):
		await _film()
		return
	var world := (load(LEVEL) as PackedScene).instantiate()
	add_child(world)
	await _ticks(90)
	_player = world.find_child("Player", true, false) as Node3D
	_camera = _player.get_node(^"Camera") as Camera3D
	_gun = _camera.get_node(^"MultiF") as Node3D
	_anim = _gun.get_node(^"Anim")
	_camera.make_current()
	var base_fov: float = _camera.fov
	await _ticks(60)
	for mode: StringName in MODES:
		_gun.call("set_mode", mode)
		await _ticks(40)
		await _save("%s-idle" % mode)
		_gun.call("_shoot", false)
		await _ticks(3)
		await _save("%s-fire" % mode)
		await _ticks(60)
		await _reload(mode, [0.12, 0.34, 0.5, 0.66, 0.78, 0.9], "%s-reload" % mode)
	# HUD off from here: its panels sit over the grip and the lower edge.
	for layer: Node in world.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for fov: float in [40.0, 68.0, 100.0]:
		for shape: String in SIZES:
			get_window().size = SIZES[shape]
			Tune.data.player_fov_deg = fov
			_camera.fov = fov
			for mode: StringName in MODES:
				_gun.call("set_mode", mode)
				await _ticks(40)
				_camera.fov = fov
				await _save("fov%d-%s-%s-idle" % [fov, shape, mode])
				_gun.call("_shoot", false)
				await _ticks(30)
				await _reload(mode, [0.5], "fov%d-%s-%s-reload" % [fov, shape, mode])
	get_window().size = SIZES["16x9"]
	Tune.data.player_fov_deg = base_fov
	_camera.fov = base_fov
	_gun.call("set_mode", &"rifle")
	await _ticks(40)
	Input.action_press(&"parry")
	await _ticks(2)
	Input.action_release(&"parry")
	await _ticks(8)
	await _save("parry")
	await _ticks(60)
	_player.get_node(^"Abilities/RageDash").emit_signal(&"started", _player.global_basis.x)
	await _ticks(8)
	await _save("move-dash")
	await _ticks(40)
	_player.get_node(^"Abilities/Satchel").emit_signal(&"thrown", null)
	await _ticks(12)
	await _save("move-satchel")
	await _ticks(40)
	Events.grapple_started.emit(_player)
	await _ticks(20)
	await _save("move-grapple")
	Events.grapple_ended.emit()
	await _ticks(40)
	Input.action_press(&"move_forward")
	await _ticks(40)
	await _save("move-run")
	Input.action_release(&"move_forward")
	await _ticks(30)
	_gun.call("set_mode", &"volley")
	await _ticks(30)
	_gun.set("_rage_shot_ready", true)
	_gun.call("_shoot", true)
	await _ticks(4)
	await _save("move-rage-fire")
	get_tree().quit()


## The opening film's hand-over frame, then the pause screen over Level 1.
func _film() -> void:
	var shot := (load("res://levels/cinematics/film/s14.tscn") as PackedScene).instantiate()
	add_child(shot)
	await _ticks(5)
	shot.set(&"t", 5.5)
	await _ticks(10)
	await _save("film-handover")
	shot.queue_free()
	var world := (load(LEVEL) as PackedScene).instantiate()
	add_child(world)
	await _ticks(120)
	var menus: Array[Node] = world.find_children("PauseMenu", "", true, false)
	if menus.is_empty():
		push_error("no PauseMenu in the level")
	else:
		menus[0].call("pause")
		for i: int in 40:
			await get_tree().process_frame
		await _save("pause-menu")
	get_tree().paused = false
	get_tree().quit()


func _reload(mode: StringName, moments: Array, label: String) -> void:
	_gun.call("reload")
	for i: int in moments.size():
		while float(_anim.call("reload_progress")) >= 0.0 and float(_anim.call("reload_progress")) < float(moments[i]):
			await _ticks(1)
		await _save("%s-%02d" % [label, roundi(float(moments[i]) * 100.0)])
	while float(_anim.call("reload_progress")) >= 0.0:
		await _ticks(1)
	await _ticks(30)
	_gun.call("restore_ammo", {mode: Vector2i(int(Tune.data.get("%s_mag_size" % mode)), 200)})


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, label])
