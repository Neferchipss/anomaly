extends Node
## Proof (#2298): every skill preview, a moment into its loop, in one picture (6 x 3, tree order).
## `godot --path game res://ui/tutorials/proof/preview_sheet.tscn -- --out=<png>`

const DEMO := preload("res://ui/tutorials/demo_player.tscn")
const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const SHOT_AT_S := 2.6
const CELL := Vector2i(384, 216)
const COLUMNS := 3


func _ready() -> void:
	var player := DEMO.instantiate() as DemoPlayer
	add_child(player)
	player.size = Vector2(CELL)
	var sheet := Image.create(CELL.x * COLUMNS, CELL.y * ceili(SkillTree.NODES.size() / float(COLUMNS)),
			false, Image.FORMAT_RGBA8)
	for i: int in SkillTree.NODES.size():
		var id: StringName = SkillTree.NODES[i]["id"]
		player.play(Catalog.skill_demo_id(id))
		await get_tree().create_timer(SHOT_AT_S, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var frame: Image = (player.get_node("%Viewport") as SubViewport).get_texture().get_image()
		frame.convert(Image.FORMAT_RGBA8)
		frame.resize(CELL.x, CELL.y)
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % COLUMNS, i / COLUMNS) * CELL)
		print("SHEET %d %s" % [i, id])
		player.stop()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			sheet.save_png(arg.trim_prefix("--out="))
	get_tree().quit()
