extends Node3D
## Proof scene for #2125 (heat, crust and worn steel). Not shipped. Run through the screenshot rig
## (`game/tools/shots/task-2125.json`): two Foundries side by side with the same frozen enemies and the HUD
## hidden. The one at the origin has its `Heat` node removed (before); the one `AFTER_X` metres east is as
## shipped (after), so one render gives both from the same spots.

const FOUNDRY := preload("res://levels/level5/l5_a1_furnace_foundry.tscn")
const AFTER_X := 200.0
## [scene, position]
const ENEMIES := [
	["res://enemies/jackal_claw/jackal_claw.tscn", Vector3(-2.5, 0.0, 8.0)],
	["res://enemies/brute/brute.tscn", Vector3(5.0, 0.0, -9.0)],
	["res://enemies/jackal_claw/jackal_claw.tscn", Vector3(0.0, -3.0, 0.0)],
	["res://enemies/jackal_pouncer/jackal_pouncer.tscn", Vector3(12.0, 0.0, 1.0)],
	["res://enemies/scrap_kite/scrap_kite.tscn", Vector3(-1.0, 9.6, -8.0)],
]


func _ready() -> void:
	_stand(0.0, false)
	_stand(AFTER_X, true)


func _stand(x: float, dressed: bool) -> void:
	var foundry: Node3D = FOUNDRY.instantiate() as Node3D
	foundry.position.x = x
	if not dressed:
		var heat := foundry.get_node(^"Heat")
		foundry.remove_child(heat)
		heat.free()
	# One key light and one environment serve both halls.
	if x > 0.0:
		for extra: String in ["DirectionalLight3D", "WorldEnvironment", "Player"]:
			var node := foundry.get_node(extra)
			foundry.remove_child(node)
			node.free()
	add_child(foundry)
	var hud := foundry.get_node_or_null(^"HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	for row: Array in ENEMIES:
		var enemy := (load(row[0]) as PackedScene).instantiate() as Node3D
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.position = (row[1] as Vector3) + Vector3(x, 0.0, 0.0)
		add_child(enemy)
