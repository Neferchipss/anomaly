extends Node
## #2198 proof: `-- <shot id>` waits 20 frames (skipped by the capture), plays film/<shot id>.tscn's `shot` once
## the way the film player frames it (its own 1920x804 viewport between black bars) and writes its length and
## render times to .swarm/<shot id>_perf.txt. Run by `agent-tools.mjs capture` from game/tools/shots/task-2198.json.

const PICTURE := Vector2i(1920, 804)


func _ready() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	var bars := ColorRect.new()
	bars.color = Color.BLACK
	bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bars)
	var viewport := SubViewport.new()
	viewport.size = PICTURE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = get_viewport().msaa_3d
	add_child(viewport)
	var picture := TextureRect.new()
	picture.texture = viewport.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bars.add_child(picture)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	picture.size = Vector2(screen.x, screen.x * PICTURE.y / PICTURE.x)
	picture.position = Vector2(0.0, (screen.y - picture.size.y) * 0.5)
	var shot := (load("res://levels/cinematics/film/%s.tscn" % id) as PackedScene).instantiate()
	viewport.add_child(shot)
	(shot.get_node(^"Camera3D") as Camera3D).make_current()
	var player := shot.get_node(^"AnimationPlayer") as AnimationPlayer
	var view: RID = viewport.get_viewport_rid()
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
	file.store_line("%s length %.2f s, %d frames, picture %s, render ms avg %.2f worst %.2f" % [id,
			player.get_animation(&"shot").length, frames, viewport.size, total / maxi(1, frames - 6), worst])
	file.close()
	get_tree().quit()
