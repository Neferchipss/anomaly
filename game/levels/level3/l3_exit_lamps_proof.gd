extends Node3D
## Proof-only (#830): loads both Level 3 arenas (A2 offset 200 m east so they don't
## overlap), then fires their `arena_cleared` so the exit lamps light up while the
## screenshot rig settles.

const A1 := "l3_a1_slanted_bazaar"
const A2 := "l3_a2_overpass_plaza"


func _ready() -> void:
	for id: String in [A1, A2]:
		var arena := (load("res://levels/level3/%s.tscn" % id) as PackedScene).instantiate() as Node3D
		if id == A2:
			arena.position = Vector3(200, 0, 0)
		add_child(arena)
		# Two players in one tree log engine errors (each FeatTracker watches the other
		# arena), and the shot rig brings its own camera.
		for n: String in ["Player", "HUD"]:
			var node: Node = arena.get_node_or_null(n)
			if node != null:
				arena.remove_child(node)
				node.free()
	await get_tree().create_timer(0.4).timeout
	# A real clear also opens the exit door (arena.gd), so the proof does too.
	for arena: Node in get_children():
		(arena.get_node("Arena/Doors/ExitDoor") as ArenaDoor).unlock(true)
	Events.arena_cleared.emit(StringName(A1))
	Events.arena_cleared.emit(StringName(A2))
