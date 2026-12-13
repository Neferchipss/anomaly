class_name BossStage
extends Node3D
## The boss fight as its own stage after Level 3 (#1512, DESIGN "Levels: 3 levels + the boss"). The Heart hall
## (`l5_boss_heart.tscn`, untouched: it has the Player, HUD, boss music and checkpoints) stays at the world origin,
## since its slag ring is measured from there. This node adds the screens and ambience and hands out the full kit.
## Killing the Heart emits `Events.level_completed(&"boss", t)` once, after the silence.

const START_TOOLS: Array[StringName] = [&"grapple", &"volley", &"satchel"]

## Level id sent to `Events.level_completed`.
@export var level_id: StringName = &"boss"

## Seconds of play since the stage entered the tree (stops counting once completed).
var elapsed_s: float = 0.0
var _completed: bool = false
var _boss_dead: bool = false
var _player_died: bool = false


func _enter_tree() -> void:
	if not Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.connect(_on_boss_defeated)
	if not Events.player_died.is_connected(_on_player_died):
		Events.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.disconnect(_on_boss_defeated)
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)


func _ready() -> void:
	var unlocks := get_node_or_null(^"BossHall/Player/ToolUnlocks") as ToolUnlocks
	if unlocks != null:
		unlocks.start_with(START_TOOLS)


func _process(delta: float) -> void:
	if not _completed:
		elapsed_s += delta


## The Heart is dead: silence, then the stage ends (D-004). The wait stops while paused; a death inside it
## cancels the ending.
func _on_boss_defeated() -> void:
	if _boss_dead or _completed:
		return
	_boss_dead = true
	_player_died = false
	await get_tree().create_timer(Tune.data.boss_end_silence_s, false, false, true).timeout
	if not is_inside_tree() or _player_died:
		_boss_dead = false
		return
	_completed = true
	Events.level_completed.emit(level_id, maxf(elapsed_s, 0.001))


func _on_player_died() -> void:
	_player_died = true
