class_name M2ArenaController
extends Node3D
## Thin M2 arena scene helper for placeholder `target_dummy` wave testing.
## Labels spawned `target_dummy` placeholders with their intended enemy role (`jackal_claw` / `jackal_pouncer`)
## and bridges lethal hitscan damage (`Tune.data.arena_standin_enemy_health`) into `Events.enemy_killed`
## so all 3 waves can be shot through and cleared in live play.
## Automatically stays inert once real enemies with finite-health `Damageable` or `died` replace the placeholders.

var _dying_dummy_ids: Dictionary[int, bool] = {}

@onready var _enemies_container: Node = get_node_or_null("Arena/Enemies")
@onready var _spawn_points_container: Node = get_node_or_null("Arena/SpawnPoints")


func _ready() -> void:
	if _enemies_container != null and not _enemies_container.child_entered_tree.is_connected(_on_enemy_entered):
		_enemies_container.child_entered_tree.connect(_on_enemy_entered)
	if not Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.connect(_on_hit_landed)


func _exit_tree() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)


func _is_placeholder_dummy(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if not ("damage_taken" in node) or node.has_signal(&"died"):
		return false
	var dmg: Node = node.get_node_or_null("Damageable")
	if dmg != null:
		var max_hp: float = float(dmg.get("max_health"))
		if max_hp > 0.0 and is_finite(max_hp):
			return false
	return true


func _on_enemy_entered(child: Node) -> void:
	if not _is_placeholder_dummy(child):
		return
	call_deferred(&"_label_placeholder", child)


func _label_placeholder(dummy: Node) -> void:
	if not _is_placeholder_dummy(dummy) or not dummy is Node3D:
		return
	var role: String = _nearest_spawn_role((dummy as Node3D).global_position)
	var label: Label3D = dummy.get_node_or_null("Label") as Label3D
	if label != null and role != "":
		label.text = role


func _nearest_spawn_role(pos: Vector3) -> String:
	if _spawn_points_container == null:
		return ""
	var best_dist: float = INF
	var best_name: String = ""
	for child: Node in _spawn_points_container.get_children():
		if not child is Marker3D:
			continue
		var d: float = (child as Marker3D).global_position.distance_squared_to(pos)
		if d < best_dist:
			best_dist = d
			best_name = String(child.name)
	if best_name.begins_with("jackal_pouncer"):
		return "jackal_pouncer"
	if best_name.begins_with("jackal_claw"):
		return "jackal_claw"
	return best_name


func _on_hit_landed(target: Node, _point: Vector3, _normal: Vector3, damage: float, is_weakpoint: bool, _is_rage_shot: bool) -> void:
	if damage <= 0.0 or _enemies_container == null:
		return
	if not _is_placeholder_dummy(target) or target.get_parent() != _enemies_container:
		return
	var target_id: int = target.get_instance_id()
	if _dying_dummy_ids.has(target_id):
		return
	var projected_damage: float = float(target.get("damage_taken")) + damage
	if projected_damage >= Tune.data.arena_standin_enemy_health:
		_dying_dummy_ids[target_id] = true
		call_deferred(&"_kill_placeholder_dummy", target, is_weakpoint)


func _kill_placeholder_dummy(target: Node, by_weakpoint: bool) -> void:
	if target == null or not is_instance_valid(target):
		return
	Events.enemy_killed.emit(target, by_weakpoint)
	target.queue_free()
