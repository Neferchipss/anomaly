class_name L1Onboarding
extends Node3D
## Level 1's opening path (#1508): move/sprint, a 1.1 m jump, 3 targets, a longer bank that
## runs the mag dry (reload), then 3 lone Jackal Claws one at a time (parry).
## The Claws spawn only once every target has been hit, so the shooting beat always comes first.

signal claws_spawned

const CLAW_SCENE: PackedScene = preload("res://enemies/jackal_claw/jackal_claw.tscn")

var claws_active: bool = false
var _claws: Array[Node] = []

@onready var _shoot: Node = $Targets/Shoot
@onready var _reload: Node = $Targets/Reload


func _physics_process(_delta: float) -> void:
	if claws_active:
		return
	if _all_hit(_shoot) and _all_hit(_reload):
		claws_active = true
		call_deferred(&"_spawn_claws")


func shoot_beat_done() -> bool:
	return _all_hit(_shoot)


func get_claws() -> Array[Node]:
	return _claws


func _all_hit(group: Node) -> bool:
	for t: Node in group.get_children():
		if int(t.get("hit_count")) <= 0:
			return false
	return true


func _spawn_claws() -> void:
	for spot: Node3D in $ClawSpots.get_children():
		var claw: Node3D = CLAW_SCENE.instantiate() as Node3D
		add_child(claw)
		claw.global_position = spot.global_position
		_claws.append(claw)
	claws_spawned.emit()
