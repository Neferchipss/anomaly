extends Node3D
## #1661 proof: the real Level 5 connector with the player 1.9 m from the skill terminal; the prompt shows.

func _ready() -> void:
	var level: Node3D = (load("res://levels/level5/l5_c5b_spine_catwalk.tscn") as PackedScene).instantiate() as Node3D
	add_child(level)
	var player := Node3D.new()
	player.add_to_group(&"player")
	add_child(player)
	var term := level.get_node("SkillTerminal") as SkillTerminal
	player.global_position = term.global_position + Vector3(0.0, 0.0, 1.9)
	if get_node_or_null("/root/Skills") != null:
		Skills.call(&"_set_open", true)
