extends Node
## Proof pictures of the pistol reload (#2108): one PNG every 5 ticks (12 per second) from the press to
## just after the magazine seats, saved to `res://proof_out`. Not part of the game.
## Run: godot --path game --rendering-driver vulkan --fixed-fps 60 --resolution 1920x1080 res://weapons/dev/pistol_reload_proof.tscn

const RANGE := preload("res://weapons/dev/range_demo.tscn")


func _ready() -> void:
	var world := RANGE.instantiate()
	add_child(world)
	world.get_node("HUD/Readout").hide()
	var gun := world.get_node("Player/Camera/MultiF")
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	await _ticks(60)
	gun.call("set_mode", &"pistol")
	await _ticks(30)
	gun.call("_shoot", false)
	await _ticks(60)
	gun.call("reload")
	for i: int in 15:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://proof_out/task-2108-%02d.png" % i)
		await _ticks(5)
	get_tree().quit()


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
