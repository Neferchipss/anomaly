extends Node
## Domino (D-005 A §3, #530): a fodder weakpoint kill staggers other fodder within
## `skill_domino_radius_m` for `skill_domino_stagger_s`. Fodder = Jackal Claw and Pouncer only.
## Level geometry between the killed enemy and another blocks it.
## Asks `Skills.owns(&"domino")` at the moment of the kill, never earlier.

const RIPPLE_SCENE := "res://vfx/skills/domino_ripple.tscn"
const FODDER_GROUPS: Array[StringName] = [&"jackal_claw", &"jackal_pouncer"]
## Fodder staggered by Domino get no extra weakpoint bonus (Rage's stagger does the same).
const STAGGER_WP_MULT := 1.0
## The sight ray runs from this far above the killed enemy's feet to this far above the other's.
const SIGHT_HEIGHT_M := 1.0
const BlastSightScript := preload("res://combat/blast_sight.gd")


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)


static func is_fodder(node: Node) -> bool:
	for group: StringName in FODDER_GROUPS:
		if node.is_in_group(group):
			return true
	return false


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	if not by_weakpoint or not is_instance_valid(enemy) or not (enemy is Node3D):
		return
	if not Skills.owns(&"domino") or not is_fodder(enemy):
		return
	var centre: Vector3 = (enemy as Node3D).global_position
	var radius: float = Tune.data.skill_domino_radius_m
	for group: StringName in FODDER_GROUPS:
		for other: Node in get_tree().get_nodes_in_group(group):
			var other_3d := other as Node3D
			if other == enemy or other_3d == null or not other.has_method(&"apply_stagger"):
				continue
			if other.get(&"is_dead") == true:
				continue
			if other_3d.global_position.distance_to(centre) <= radius and _can_reach(centre, other_3d):
				other.call(&"apply_stagger", Tune.data.skill_domino_stagger_s, STAGGER_WP_MULT)
	_play_ripple(centre, radius)


func _can_reach(from: Vector3, enemy: Node3D) -> bool:
	# BlastSight lifts the ray start by ORIGIN_LIFT_M itself.
	var origin: Vector3 = from + Vector3.UP * (SIGHT_HEIGHT_M - BlastSightScript.ORIGIN_LIFT_M)
	var chest: Vector3 = enemy.global_position + Vector3.UP * SIGHT_HEIGHT_M
	return BlastSightScript.has_clear_line(origin, enemy, chest)


func _play_ripple(at: Vector3, radius: float) -> void:
	if not ResourceLoader.exists(RIPPLE_SCENE):
		return
	var fx: Node = (load(RIPPLE_SCENE) as PackedScene).instantiate()
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent.add_child(fx)
	if fx.has_method(&"play"):
		fx.call(&"play", at, radius)
