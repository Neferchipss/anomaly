extends Node
## Saves each panel at its start, middle and end to res://proof_out, at 1920x1080.
## godot --path game --rendering-driver vulkan res://ui/cinematic/opening/page3/proof/proof.tscn -- [panel numbers]

const DIR := "res://ui/cinematic/opening/p%02d.tscn"


func _ready() -> void:
	var panels: Array = Array(OS.get_cmdline_user_args()).map(func(a: String) -> int: return int(a))
	if panels.is_empty():
		panels = [8, 9, 10, 11]
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	for n: int in panels:
		if not ResourceLoader.exists(DIR % n):
			continue
		var panel: Node = (load(DIR % n) as PackedScene).instantiate()
		view.add_child(panel)
		var player: AnimationPlayer = panel.get_node("AnimationPlayer")
		player.play("panel")
		var length: float = player.current_animation_length
		var times: Array = [["start", 0.0], ["mid", length * 0.55], ["end", length - 0.01]]
		for state: Array in times:
			player.seek(state[1], true)
			player.pause()
			for i: int in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "res://proof_out/task-2037-p%02d-%s.png" % [n, state[0]]
			view.get_texture().get_image().save_png(path)
			print("saved ", path, " length=", length)
		panel.free()
	get_tree().quit()
