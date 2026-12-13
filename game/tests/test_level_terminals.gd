extends RefCounted
## #1791: each of the three levels has one skill terminal, between the two named arenas (outside both
## lockdowns), on the floor, with a standable spot within 2 m from which the prompt works.

const SkillsScript := preload("res://autoload/skills.gd")
const TEST_PATH := "user://level_terminals_test.cfg"
## level -> [arena the terminal comes after, arena it comes before]
const LEVELS: Dictionary = {
	"res://levels/level1/level_1.tscn": ["A2WindmillBasin/Arena", "CrusherPit/Arena"],
	"res://levels/level2/level_2.tscn": ["A1SlantedBazaar/Arena", "A2OverpassPlaza/Arena"],
	"res://levels/level3/level_3.tscn": ["A1CheckpointRampart/Arena", "A2KillingYard/Arena"],
}
const REACH_M := 2.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_each_level_has_one_usable_terminal() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	DirAccess.remove_absolute(TEST_PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	tree.root.add_child(skills)
	var stand_in := Node3D.new()
	tree.root.add_child(stand_in)
	stand_in.add_to_group(&"player")

	for path: String in LEVELS:
		var level := (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(level)
		for i in 10:
			await tree.physics_frame
		await _check(tree, level, path.get_file(), LEVELS[path], skills, stand_in)
		tree.paused = false
		tree.root.remove_child(level)
		level.free()

	tree.root.remove_child(stand_in)
	stand_in.free()
	tree.root.remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(TEST_PATH)


func _check(tree: SceneTree, level: Node3D, label: String, between: Array, skills: Node, stand_in: Node3D) -> void:
	var found: Array[Node] = level.find_children("*", "Node3D", true, false).filter(
		func(n: Node) -> bool: return n is SkillTerminal)
	if found.size() != 1:
		fail("%s: expected one SkillTerminal, got %d" % [label, found.size()])
		return
	var term := found[0] as SkillTerminal
	var at: Vector3 = term.global_position
	if _along(level, between[0], at) <= 1.0:
		fail("%s: terminal at %s is not past %s" % [label, at, between[0]])
	if _along(level, between[1], at) >= 0.0:
		fail("%s: terminal at %s is not before %s" % [label, at, between[1]])
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	if not _has_floor(space, at):
		fail("%s: no floor under the terminal at %s" % [label, at])
	var spot: Vector3 = _standable_spot(space, at)
	if spot == Vector3.INF:
		fail("%s: nowhere to stand within %.0f m of %s" % [label, REACH_M, at])
		return
	term.skills = skills
	skills.call(&"_set_open", true)
	stand_in.global_position = spot
	await tree.process_frame
	await tree.process_frame
	if not (term.get_node("Prompt") as Label3D).visible or not term.can_use():
		fail("%s: no usable prompt from %s" % [label, spot])


## Where `at` lies on the arena's entrance -> exit line: < 0 is before the entrance, > 1 is past the exit.
func _along(level: Node3D, arena_path: String, at: Vector3) -> float:
	var arena: Node = level.get_node(arena_path)
	var from: Vector3 = (arena.get_node("Doors/EntranceDoor") as Node3D).global_position
	var line: Vector3 = (arena.get_node("Doors/ExitDoor") as Node3D).global_position - from
	line.y = 0.0
	return (at - from).dot(line) / line.length_squared()


func _has_floor(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.DOWN * 0.15)
	return not space.intersect_ray(query).is_empty()


## A spot in reach with floor under it where the player's capsule fits, or INF.
func _standable_spot(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	for i in 16:
		var spot: Vector3 = at + Vector3.BACK.rotated(Vector3.UP, TAU * float(i) / 16.0) * 1.5
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.95)
		if _has_floor(space, spot) and space.intersect_shape(query, 1).is_empty():
			return spot
	return Vector3.INF
