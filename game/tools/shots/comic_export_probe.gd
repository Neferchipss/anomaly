extends SceneTree
## Plays the opening comic inside an exported build and saves one panel (#2112).
##   DEADPUMP.exe --resolution 1920x1080 --script <abs path to this file> -- --out=<abs png> [--at=3.0]
## Prints whether each compositor effect built its pipeline.


func _init() -> void:
	_run()


func _run() -> void:
	var out: String = "comic_export.png"
	var at: float = 3.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--at="):
			at = float(arg.trim_prefix("--at="))
	await process_frame
	var player: Node = (load("res://ui/cinematic/comic_player.tscn") as PackedScene).instantiate()
	player.set(&"auto_advance", false)
	root.add_child(player)
	player.call(&"play", load("res://ui/cinematic/opening/opening.tres"))
	var waited: int = 0
	while float(player.get(&"time")) < at and waited < 3000:
		player.call(&"advance", 1.0 / 30.0)
		waited += 1
		await process_frame
	for i: int in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	# The panel's own camera: opening panels may duplicate the shared compositor.
	var view: Object = player.call(&"current_view")
	var camera: Camera3D = view.get(&"camera")
	for fx: CompositorEffect in camera.compositor.compositor_effects:
		var pipeline: RID = fx.get(&"_pipeline")
		print("PROBE %s pipeline=%s" % [fx.resource_name, pipeline.is_valid()])
	root.get_texture().get_image().save_png(out)
	print("PROBE saved %s at %.2f s" % [out, float(player.get(&"time"))])
	quit(0)
