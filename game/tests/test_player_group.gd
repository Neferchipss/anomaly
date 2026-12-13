extends RefCounted
## #1682: the real Player is in group "player", so the things that look it up by group (the skill
## terminals, Level 3's Blast Breach) find it in the real game. No group is added by hand here.

const PLAYER_SCENE := "res://player/player.tscn"
const TERMINAL_SCENE := "res://levels/props/skill_terminal.tscn"


class OpenTree extends Node:
	func is_open() -> bool:
		return true


var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_real_player_is_found_by_the_skill_terminal() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(player)
	if not player.is_in_group(&"player"):
		fail("the Player root of player.tscn is not in group 'player'")
	var skills := OpenTree.new()
	tree.root.add_child(skills)
	var term := (load(TERMINAL_SCENE) as PackedScene).instantiate() as SkillTerminal
	term.skills = skills
	tree.root.add_child(term)
	player.global_position = Vector3.ZERO
	term.global_position = Vector3(0.0, 0.0, -1.0)
	if not term.can_use():
		fail("can_use() is false with the real player 1 m away")
	term.global_position = Vector3(0.0, 0.0, -5.0)
	if term.can_use():
		fail("can_use() is true with the real player 5 m away")
	for node: Node in [term, skills, player]:
		tree.root.remove_child(node)
		node.free()


func test_a_trail_mesh_freed_by_something_else_is_dropped() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var fx := RageDashFx.new()
	tree.root.add_child(fx)
	var mesh := MeshInstance3D.new()
	fx._trails.append({"node": mesh, "mat": ShaderMaterial.new(), "age": 10.0, "fading": false, "fade_age": 0.0})
	mesh.free()
	fx._step_trails(0.1)
	if fx.get_trail_count() != 0:
		fail("the trail whose mesh was freed is still listed (%d)" % fx.get_trail_count())
	tree.root.remove_child(fx)
	fx.free()
