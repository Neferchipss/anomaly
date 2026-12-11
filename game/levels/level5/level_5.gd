class_name Level5
extends Node3D
## Level 5 assembled from its pieces (#603): Breach Intake -> A1 Furnace Foundry -> Spine Catwalk -> the sealed
## boss hall door. Same approach as `Level1` / `Level2`: the pieces are instanced whole and, before they enter the
## tree, this node removes what only makes sense stand-alone (extra environments, their own Player + HUD, closet
## and end walls at the joints). Piece scene files are untouched; the patch nodes in `level_5.tscn`
## (`IntakeWalls`, `CatwalkPatch`) close the joints again around the openings.
##
## Level 5 has no `LevelExit`: the level ends when the boss dies. The boss task connects the boss's death to
## `complete_level()`, which emits `Events.level_completed(&"level_5", time_sec)` exactly once.

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"C5AIntake": [
		"PlayerSpawn",
		"Geometry/Walls/WallWest", "Geometry/Walls/WallEast", "Geometry/Walls/WallFoundryFar",
		"Geometry/Floors/FoundryCatchFloor", "Geometry/Floors/OverlookRail", "FoundryOverlookFrame",
	],
	&"A1Foundry": [
		"WorldEnvironment", "Player", "HUD", "PlayerSpawn",
		"Geometry/Entry/AlcoveBack", "Geometry/ExitStub/StubEnd",
	],
	&"C5BCatwalk": [
		"WorldEnvironment", "DirectionalLight3D", "PlayerSpawn",
		"Geometry/Walls/WallBack", "Geometry/Walls/WallFar",
		"Geometry/Floors/ExitRailBack", "BossHallEntryFrame",
	],
	&"BossHall": [
		"WorldEnvironment", "Player", "HUD", "PlayerSpawn",
	],
}

## Level id sent to `Events.level_completed`.
@export var level_id: StringName = &"level_5"

## Seconds of play since the level entered the tree (stops counting once completed).
var elapsed_s: float = 0.0
var _completed: bool = false
var _boss_dead: bool = false
var _player_died: bool = false


func _enter_tree() -> void:
	for piece_name: StringName in STRIP:
		var piece: Node = get_node_or_null(NodePath(String(piece_name)))
		if piece == null:
			continue
		for rel: String in STRIP[piece_name]:
			var victim: Node = piece.get_node_or_null(NodePath(rel))
			if victim != null:
				victim.get_parent().remove_child(victim)
				victim.free()
	_open_boss_tunnel()
	if not Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.connect(_on_boss_defeated)
	if not Events.player_died.is_connected(_on_player_died):
		Events.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.disconnect(_on_boss_defeated)
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)


## The Heart is dead: the cables go slack, silence, then the level ends (D-004). Real-time wait (the last
## phase may still be easing out of slow motion); a death inside the wait cancels it.
func _on_boss_defeated() -> void:
	if _boss_dead or _completed:
		return
	_boss_dead = true
	_player_died = false
	await get_tree().create_timer(Tune.data.boss_end_silence_s, true, false, true).timeout
	if not is_inside_tree() or _player_died:
		_boss_dead = false
		return
	complete_level()


func _on_player_died() -> void:
	_player_died = true


func _process(delta: float) -> void:
	if not _completed:
		elapsed_s += delta


## Ends the level: emits `Events.level_completed(level_id, time_sec)` once; later calls do nothing.
## Returns true on the call that emitted. The boss task calls this when the boss dies.
func complete_level() -> bool:
	if _completed:
		return false
	_completed = true
	Events.level_completed.emit(level_id, maxf(elapsed_s, 0.001))
	return true


func is_completed() -> bool:
	return _completed


## The boss hall's entry stub is closed by a 0.6 m cap on its outer end (it was built as a stand-alone
## spawn closet). Cut the cap away so the catwalk's top deck runs straight into the tunnel.
func _open_boss_tunnel() -> void:
	var hall: Node = get_node_or_null(^"BossHall/Geometry/Hall")
	if hall == null:
		return
	var cut := CSGBox3D.new()
	cut.name = &"EntryTunnelCap"
	cut.operation = CSGShape3D.OPERATION_SUBTRACTION
	cut.size = Vector3(2.4, 2.8, 1.4)
	cut.position = Vector3(0.0, 7.9, 32.7)
	hall.add_child(cut)
