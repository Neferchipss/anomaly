extends Node
## #2198 proof: `-- <shot id>` waits 20 frames (skipped by the capture), plays film/<shot id>.tscn's `shot` once
## and writes its length and render times to .swarm/<shot id>_perf.txt. Run by `agent-tools.mjs capture` from
## game/tools/shots/task-2198.json.


func _ready() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	var shot := (load("res://levels/cinematics/film/%s.tscn" % id) as PackedScene).instantiate()
	add_child(shot)
	(shot.get_node(^"Camera3D") as Camera3D).make_current()
	var player := shot.get_node(^"AnimationPlayer") as AnimationPlayer
	var view: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for i: int in 19:
		await get_tree().process_frame
	player.play(&"shot")
	var frames: int = 0
	var worst: float = 0.0
	var total: float = 0.0
	while player.is_playing():
		await get_tree().process_frame
		var ms: float = maxf(RenderingServer.viewport_get_measured_render_time_gpu(view),
				RenderingServer.viewport_get_measured_render_time_cpu(view))
		if frames > 5:
			worst = maxf(worst, ms)
			total += ms
		frames += 1
	var file := FileAccess.open(ProjectSettings.globalize_path("res://") + "../.swarm/%s_perf.txt" % id, FileAccess.WRITE)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://") + "../.swarm/dbg.png")
	file.store_line("cam %s disable_3d %s size %s children %s root %s" % [get_viewport().get_camera_3d(),
			get_viewport().disable_3d, get_viewport().get_visible_rect().size, shot.get_child_count(),
			get_tree().root.get_children()])
	file.store_line("%s length %.2f s, %d frames, render ms avg %.2f worst %.2f" % [id,
			player.get_animation(&"shot").length, frames, total / maxi(1, frames - 6), worst])
	file.close()
	get_tree().quit()
