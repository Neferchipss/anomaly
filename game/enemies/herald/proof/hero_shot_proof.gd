extends Node
## #2024 proof: plays `hero_shot.tscn` once in an arena and saves moments of it, the last one the
## held pose, to `res://proof_out/`. Run with a window (not headless), and `--fixed-fps 30`:
##   godot --path game --rendering-driver vulkan --fixed-fps 30 res://enemies/herald/proof/hero_shot_proof.tscn

const ARENA := preload("res://levels/test/test_arena.tscn")
const SHOT := preload("res://enemies/herald/hero_shot.tscn")
## file suffix -> second of the shot
const MOMENTS := {"1-folded": 0.3, "2-stamp": 1.34, "3-tower": 2.2, "4-horns": 3.15, "5-blast": 4.08, "6-held": 5.0}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	var arena: Node = ARENA.instantiate()
	add_child(arena)
	(arena.get_node("GrapplePoints") as Node3D).visible = false
	for layer: Node in find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	await get_tree().create_timer(1.0).timeout
	var shot: Node3D = SHOT.instantiate()
	add_child(shot)
	(shot.get_node("Shot") as Camera3D).make_current()
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	for suffix: String in MOMENTS:
		while player.is_playing() and player.current_animation_position < float(MOMENTS[suffix]) - 0.001:
			await get_tree().process_frame
		if not player.is_playing():
			await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://proof_out/task-2024-%s.png" % suffix)
	get_tree().quit()
