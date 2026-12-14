class_name EnemyCounter
extends Control
## Arena fight progress (top right): `LEFT: N` enemies alive and `WAVE 2/3`.
## Shown from `Events.arena_started` to `arena_cleared`, and never during the boss fight
## (`BossPips` owns that). The bus carries neither the wave size nor the wave total, so both are
## read from the `Arena` with the matching id; without one (a hand-driven fight) the enemies are
## counted from their groups and only the wave number is shown.

const ArenaScript := preload("res://levels/arena/arena.gd")
## `EnemyBase` joins `enemy`; the Jackal Claw, Brute and Herald also use `enemies`.
const ENEMY_GROUPS: Array[StringName] = [&"enemy", &"enemies"]

var _arena_id: StringName = &""
var _arena: ArenaScript = null
var _wave: int = 0
var _boss: bool = false
## Instance ids reported by `enemy_killed`; a dying body can stay in its group for a while.
var _killed: Dictionary[int, bool] = {}

@onready var _left_label: Label = %LeftLabel
@onready var _wave_label: Label = %WaveLabel


func _ready() -> void:
	HudPlate.behind($Panel, &"steel", Vector4(24, 6, 24, 8), false, 6)
	visible = false
	set_process(false)
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.wave_started.connect(_on_wave_started)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_defeated.connect(_on_boss_defeated)


## The arena can drop an enemy without `enemy_killed` (it left the tree), so keep reading.
func _process(_delta: float) -> void:
	_refresh()


func enemies_left() -> int:
	if is_instance_valid(_arena):
		return _arena.get_alive_enemy_count()
	var alive: Dictionary[int, bool] = {}
	for group: StringName in ENEMY_GROUPS:
		for enemy: Node in get_tree().get_nodes_in_group(group):
			var id: int = enemy.get_instance_id()
			if not _killed.has(id) and not enemy.is_queued_for_deletion():
				alive[id] = true
	return alive.size()


func _on_arena_started(arena_id: StringName) -> void:
	_arena_id = arena_id
	_arena = _find_arena(arena_id)
	_wave = 1
	_killed.clear()
	_update_visibility()


func _on_arena_cleared(arena_id: StringName) -> void:
	if arena_id != _arena_id:
		return
	_arena_id = &""
	_arena = null
	_update_visibility()


func _on_wave_started(arena_id: StringName, wave: int) -> void:
	if arena_id != _arena_id:
		return
	_wave = wave
	_refresh()


func _on_enemy_killed(enemy: Node, _by_weakpoint: bool) -> void:
	if _arena_id == &"" or not is_instance_valid(enemy):
		return
	_killed[enemy.get_instance_id()] = true
	_refresh()


func _on_boss_started(_weakpoints_per_phase: Array[int]) -> void:
	_boss = true
	_update_visibility()


func _on_boss_defeated() -> void:
	_boss = false
	_update_visibility()


func _update_visibility() -> void:
	visible = _arena_id != &"" and not _boss
	set_process(visible)
	_refresh()


func _refresh() -> void:
	if not visible:
		return
	_left_label.text = "LEFT: %d" % enemies_left()
	if is_instance_valid(_arena):
		_wave_label.text = "WAVE %d/%d" % [_wave, _arena.get_wave_count()]
	else:
		_wave_label.text = "WAVE %d" % _wave


func _find_arena(arena_id: StringName) -> ArenaScript:
	for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if node is ArenaScript and (node as ArenaScript).resolved_arena_id() == arena_id:
			return node as ArenaScript
	return null
