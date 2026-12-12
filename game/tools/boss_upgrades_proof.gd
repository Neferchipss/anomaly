extends Node3D
## Proof capture only (#1112): the real boss hall with the Heart on its anchor, the fight begun, and
## the real pause menu over the real `Skills` autoload. Not shipped in the game.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")
const BOSS_SCENE := preload("res://enemies/boss/boss_heart.tscn")
const PAUSE_SCENE := preload("res://ui/pause/pause_menu.tscn")


func _ready() -> void:
	# The pause menu pauses the tree; the screenshot rig must keep running.
	var node: Node = get_parent()
	while node != null:
		if node.name == "ScreenshotRig":
			node.process_mode = Node.PROCESS_MODE_ALWAYS
		node = node.get_parent()

	var stage := STAGE_SCENE.instantiate() as BossHeartStage
	add_child(stage)
	# The player's own camera would hide the rig's.
	for n: String in ["Player", "HUD"]:
		var piece: Node = stage.get_node_or_null(n)
		if piece != null:
			stage.remove_child(piece)
			piece.free()
	var boss := BOSS_SCENE.instantiate() as BossController
	stage.get_boss_anchor().add_child(boss)
	await get_tree().process_frame
	boss.begin()

	var menu: Node = PAUSE_SCENE.instantiate()
	add_child(menu)
	menu.call(&"pause")
	(menu.get_node(^"%UpgradesButton") as Button).grab_focus()
