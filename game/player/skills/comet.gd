extends Node
## Comet (D-005 A §3, #532): landing from a grapple or blast jump knocks down fodder within
## `skill_comet_radius_m` for `skill_comet_knockdown_s`. No damage; `skill_comet_cooldown_s` cooldown.
## Fodder = Jackal Claw and Pouncer only. Level geometry between the landing and an enemy blocks it.
## Asks `Skills.owns(&"comet")` at the moment of landing.

const SHOCKWAVE_SCENE := "res://vfx/skills/comet_shockwave.tscn"
const FODDER_GROUPS: Array[StringName] = [&"jackal_claw", &"jackal_pouncer"]
const KNOCKDOWN_WP_MULT := 1.0
## The sight ray runs from this far above the landing to this far above the enemy's feet.
const SIGHT_HEIGHT_M := 1.0
const BlastSightScript := preload("res://combat/blast_sight.gd")

## Seconds until Comet can trigger again.
var cooldown_left_s: float = 0.0


func _ready() -> void:
	Events.player_landed.connect(_on_player_landed)


func _process(delta: float) -> void:
	if cooldown_left_s > 0.0:
		cooldown_left_s = maxf(cooldown_left_s - delta, 0.0)


func _on_player_landed(cause: StringName, at: Vector3, _air_time_s: float) -> void:
	if cause != &"grapple" and cause != &"blast":
		return
	if cooldown_left_s > 0.0 or not Skills.owns(&"comet"):
		return
	cooldown_left_s = Tune.data.skill_comet_cooldown_s
	var radius: float = Tune.data.skill_comet_radius_m
	for group: StringName in FODDER_GROUPS:
		for enemy: Node in get_tree().get_nodes_in_group(group):
			var enemy_3d := enemy as Node3D
			if enemy_3d == null or not enemy.has_method(&"apply_stagger") or enemy.get(&"is_dead") == true:
				continue
			if enemy_3d.global_position.distance_to(at) <= radius and _can_reach(at, enemy_3d):
				enemy.call(&"apply_stagger", Tune.data.skill_comet_knockdown_s, KNOCKDOWN_WP_MULT)
	_play_shockwave(at, radius)


func _can_reach(at: Vector3, enemy: Node3D) -> bool:
	# BlastSight lifts the ray start by ORIGIN_LIFT_M itself.
	var origin: Vector3 = at + Vector3.UP * (SIGHT_HEIGHT_M - BlastSightScript.ORIGIN_LIFT_M)
	var chest: Vector3 = enemy.global_position + Vector3.UP * SIGHT_HEIGHT_M
	return BlastSightScript.has_clear_line(origin, enemy, chest)


func _play_shockwave(at: Vector3, radius: float) -> void:
	if not ResourceLoader.exists(SHOCKWAVE_SCENE):
		return
	var fx: Node = (load(SHOCKWAVE_SCENE) as PackedScene).instantiate()
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent.add_child(fx)
	if fx.has_method(&"play"):
		fx.call(&"play", at, radius)
