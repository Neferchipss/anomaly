extends Node3D
## #1254 proof: the Dry Cistern's exit twice, locked (x = 0) and open (x = 200).

const ARENA := "res://levels/level1/l1_a1_dry_cistern.tscn"


func _ready() -> void:
	for open: bool in [false, true]:
		var arena: Node3D = (load(ARENA) as PackedScene).instantiate() as Node3D
		for part: String in ["Player", "HUD", "Hud", "PauseMenu", "DeathScreen"]:
			var node: Node = arena.get_node_or_null(part)
			if node != null:
				arena.remove_child(node)
				node.free()
		arena.position.x = 200.0 if open else 0.0
		add_child(arena)
		if open:
			(arena.get_node("Arena/Doors/ExitDoor") as ArenaDoor).unlock(true)
