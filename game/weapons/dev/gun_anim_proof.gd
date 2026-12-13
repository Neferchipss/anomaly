extends Node
## Proof pictures of the gun animations (#2045): drives the real player in the range through every
## state and saves one PNG per moment to `res://proof_out`. Not part of the game.
## Run: godot --path game --rendering-driver vulkan --fixed-fps 60 --resolution 1920x1080 res://weapons/dev/gun_anim_proof.tscn

const RANGE := preload("res://weapons/dev/range_demo.tscn")
const MOMENTS: Array[float] = [0.12, 0.34, 0.66, 0.9]

var _player: Node3D
var _gun: Node3D
var _anim: Node


func _ready() -> void:
	var world := RANGE.instantiate()
	add_child(world)
	world.get_node("HUD/Readout").hide()
	_player = world.get_node("Player")
	_gun = _player.get_node("Camera/MultiF")
	_anim = _gun.get_node("Anim")
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	await _ticks(60)
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		_gun.call("set_mode", mode)
		await _ticks(40)
		await _save("%s-idle" % mode)
		_gun.call("_shoot", false)
		await _ticks(3)
		await _save("%s-fire" % mode)
		await _ticks(60)
		_gun.call("reload")
		for i: int in MOMENTS.size():
			while float(_anim.call("reload_progress")) >= 0.0 and float(_anim.call("reload_progress")) < MOMENTS[i]:
				await _ticks(1)
			await _save("%s-reload-%d" % [mode, i + 1])
		while float(_anim.call("reload_progress")) >= 0.0:
			await _ticks(1)
		await _ticks(3)
		await _save("%s-reload-5" % mode)
		await _ticks(40)
	_gun.call("set_mode", &"pistol")
	await _ticks(30)
	_gun.call("switch_mode", &"rifle")
	await _ticks(8)
	await _save("switch-1")
	await _ticks(7)
	await _save("switch-2")
	await _ticks(40)
	_gun.call("restore_ammo", {&"rifle": Vector2i(Tune.data.rifle_mag_size, 90)})
	Input.action_press(&"reload")
	await _ticks(60)
	await _save("inspect-1")
	await _ticks(70)
	await _save("inspect-2")
	Input.action_release(&"reload")
	Input.action_press(&"jump")
	await _ticks(2)
	Input.action_release(&"jump")
	await _ticks(60)
	_player.get_node("Abilities/RageDash").emit_signal(&"started", _player.global_basis.x)
	await _ticks(8)
	await _save("dash")
	await _ticks(50)
	Input.action_press(&"parry")
	await _ticks(2)
	Input.action_release(&"parry")
	await _ticks(10)
	await _save("parry")
	await _ticks(50)
	_gun.set("_rage_shot_ready", true)
	_gun.call("set_mode", &"volley")
	await _ticks(30)
	_gun.set("_rage_shot_ready", true)
	_gun.call("_shoot", true)
	await _ticks(4)
	await _save("rage-fire")
	get_tree().quit()


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://proof_out/task-2045-%s.png" % label)
