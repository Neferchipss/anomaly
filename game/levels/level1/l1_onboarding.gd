class_name L1Onboarding
extends Node3D
## Level 1's opening path (#1508): move/sprint, a 1.1 m jump, 3 dummies, a bank of 10 drums
## (13 targets outrun the 12-round pistol magazine: reload), then 3 lone Jackal Claws (parry).
## The first Claw spawns only once every target is down; each next one when the last dies.

const CLAW_SCENE: PackedScene = preload("res://enemies/jackal_claw/jackal_claw.tscn")

var claws_active: bool = false
var _claws: Array[Node] = []

@onready var _shoot: Node = $Targets/Shoot
@onready var _reload: Node = $Targets/Reload


func _physics_process(_delta: float) -> void:
	if claws_active:
		return
	if shoot_beat_done() and _all_down(_reload):
		claws_active = true
		_spawn_next_claw.call_deferred()


func shoot_beat_done() -> bool:
	return _all_down(_shoot)


func get_claws() -> Array[Node]:
	return _claws


## Dummies count a hit; breakable props break (and leave debris nodes beside them).
func _all_down(group: Node) -> bool:
	for t: Node in group.get_children():
		if t is Breakable and not (t as Breakable).is_broken:
			return false
		var hits: Variant = t.get("hit_count")
		if hits != null and int(hits) <= 0:
			return false
	return true


func _spawn_next_claw() -> void:
	var spots: Array[Node] = $ClawSpots.get_children()
	if _claws.size() >= spots.size():
		return
	var claw := CLAW_SCENE.instantiate() as EnemyBase
	add_child(claw)
	claw.global_position = (spots[_claws.size()] as Node3D).global_position
	claw.died.connect(_on_claw_died)
	_claws.append(claw)


func _on_claw_died(_source: Node, _by_weakpoint: bool) -> void:
	_spawn_next_claw.call_deferred()
