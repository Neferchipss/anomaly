extends RefCounted
## #890: Ledger finds and Mark, secrets, padlock, exit, checkpoint, respawn, supply and tool pickups and the
## Skyline / Marksman upgrade cues play the recorded ElevenLabs takes. Every id: its files exist and load as
## AudioStream; its trigger (the game's own scene, node or signal) plays a file-backed stream; two plays in a
## row pick different takes when there are 2 or more.

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const LedgerAudioScene := preload("res://audio/ledger_audio.tscn")

## id -> [takes shipped, longest take in seconds]
const IDS := {
	&"sfx_ledger_contraband": [1, 0.9], &"sfx_ledger_mark_complete": [1, 0.8], &"sfx_ledger_remnant": [1, 0.4],
	&"sfx_ledger_salvage": [3, 0.12], &"sfx_ledger_secret": [1, 0.6], &"sfx_pickup_supply_respawn": [1, 0.5],
	&"sfx_pickup_tool_unlock": [1, 1.5], &"sfx_player_respawn": [1, 0.8], &"sfx_skill_chain_feed": [1, 0.3],
	&"sfx_skill_hang_time": [1, 0.3], &"sfx_skill_return_charge": [1, 0.4], &"sfx_skill_scavenger_pull": [1, 0.5],
	&"sfx_world_checkpoint": [1, 0.5], &"sfx_world_exit_open": [1, 1.2], &"sfx_world_padlock_break": [1, 0.6],
	&"sfx_world_salvage_mark_break": [1, 0.5], &"sfx_world_secret_open": [1, 1.4],
}

var _failed: Array[String] = []
var _heard: Dictionary = {} # id -> Array[AudioStream], in play order


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_every_id_has_its_takes_and_they_load_as_audio_streams() -> void:
	for id: StringName in IDS:
		var takes: Array = WorldSfx.takes(id)
		_check(takes.size() == IDS[id][0], "%s: expected %d takes, found %d" % [id, IDS[id][0], takes.size()])
		for stream: AudioStream in takes:
			_check(stream is AudioStreamOggVorbis, "%s is not an Ogg stream" % id)
			_check(stream.get_length() > 0.03, "%s is empty" % id)
			_check(stream.get_length() <= float(IDS[id][1]) + 0.02, "%s too long (%.2f s)" % [id, stream.get_length()])


func test_ledger_events_play_recorded_takes() -> void:
	var audio: Node = LedgerAudioScene.instantiate()
	_tree().root.add_child(audio)
	await _frames(1)
	var kinds := {&"remnant": &"sfx_ledger_remnant", &"salvage": &"sfx_ledger_salvage",
			&"secret": &"sfx_ledger_secret", &"contraband": &"sfx_ledger_contraband"}
	_heard.clear()
	for i: int in 3:
		audio.call(&"step", 3.0)
		for kind: StringName in kinds:
			Events.ledger_item_found.emit(&"level_1", kind, &"x")
			_hear(audio.call(&"get_player", kind).stream, kinds[kind])
		Events.ledger_mark_completed.emit(&"level_1", &"salvage")
		_hear(audio.call(&"get_player", &"mark").stream, &"sfx_ledger_mark_complete")
	for id: StringName in kinds.values() + [&"sfx_ledger_mark_complete"]:
		_check_heard(id)
	audio.free()


func test_level_triggers_play_recorded_takes() -> void:
	_heard.clear()
	var level: Node = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	_tree().root.add_child(level)
	await _frames(3)
	var director: Node = _tree().get_nodes_in_group(&"world_sfx").back() if _tree().has_group(&"world_sfx") else null
	_check(director != null, "no WorldSfx in the tree: no level would play these")
	if director == null:
		level.free()
		return
	var on_played := func(id: StringName, player: Node) -> void:
		if IDS.has(id):
			_hear(player.get(&"stream"), id)
	director.connect(&"sound_played", on_played)

	for _i: int in 2:
		Events.player_respawned.emit()
		Events.tool_unlocked.emit(&"grapple")
	await _exit(level)
	await _checkpoint(level)
	await _secrets(level)
	await _salvage_marks(level)
	await _supply(level)
	await _skills(level)

	director.disconnect(&"sound_played", on_played)
	for id: StringName in IDS:
		if not String(id).begins_with("sfx_ledger_"):
			_check_heard(id)
	level.free()
	await _frames(2)


## The level's real exit: shut until its arenas clear, then it sounds once.
func _exit(level: Node) -> void:
	var exit: Node = level.find_child("LevelExit", true, false)
	_check(exit != null, "level_1 has no LevelExit")
	if exit == null:
		return
	var required: Array = exit.get(&"required_arena_ids")
	_check(not required.is_empty(), "level_1's exit needs arenas")
	for arena_id: StringName in required:
		Events.arena_cleared.emit(arena_id)
		await _frames(2)
	_check(_heard.get(&"sfx_world_exit_open", []).size() == 1, "exit opening should sound once")
	Events.arena_cleared.emit(required[-1])
	await _frames(2)
	_check(_heard.get(&"sfx_world_exit_open", []).size() == 1, "an open exit must not sound again")


func _checkpoint(level: Node) -> void:
	var arenas: Array[Node] = level.find_children("*", "Node3D", true, false).filter(
			func(n: Node) -> bool: return n is Arena)
	_check(not arenas.is_empty(), "level_1 has no arena")
	if arenas.is_empty():
		return
	for _i: int in 2:
		arenas[0].emit_signal(&"checkpoint_saved", null)


func _secrets(level: Node) -> void:
	for i: int in 2:
		var pocket: Node3D = (load("res://systems/secret/secret_pocket.tscn") as PackedScene).instantiate()
		pocket.position = Vector3(80.0 + i * 8.0, 0.0, 0.0)
		level.add_child(pocket)
		var padlock: Node3D = (load("res://systems/secret/secret_padlock.tscn") as PackedScene).instantiate()
		level.add_child(padlock)
		padlock.set(&"pocket", padlock.get_path_to(pocket))
		await _frames(2)
		# a body hit does nothing, a weakpoint hit snaps the lock and opens the slab, a second one is silent
		var before: int = _heard.get(&"sfx_world_padlock_break", []).size()
		padlock.get_node(^"Damageable").call(&"apply_damage", 1.0, null, false)
		_check(_heard.get(&"sfx_world_padlock_break", []).size() == before, "a body hit snapped the padlock")
		for _j: int in 2:
			padlock.get_node(^"Damageable").call(&"apply_damage", 1.0, null, true)
		_check(_heard.get(&"sfx_world_padlock_break", []).size() == before + 1, "the padlock should snap once")


func _salvage_marks(level: Node) -> void:
	var script: GDScript = load("res://systems/breakable/breakable.gd")
	for i: int in 2:
		var prop: StaticBody3D = script.new()
		prop.set(&"kind", "jar")
		prop.set(&"use_kit_art", false)
		prop.set(&"hits_to_break", 1)
		prop.position = Vector3(60.0 + i * 3.0, 0.0, 60.0)
		level.add_child(prop)
		await _tree().physics_frame
		prop.call(&"apply_damage", 5.0, null)
	var plain: StaticBody3D = script.new()
	plain.set(&"kind", "cover_crate")
	plain.set(&"use_kit_art", false)
	plain.set(&"hits_to_break", 1)
	level.add_child(plain)
	await _tree().physics_frame
	var before: int = _heard.get(&"sfx_world_salvage_mark_break", []).size()
	plain.call(&"apply_damage", 5.0, null)
	_check(_heard.get(&"sfx_world_salvage_mark_break", []).size() == before, "an unmarked prop crackled")


func _supply(level: Node) -> void:
	var station: Node3D = SupplyStation.new()
	var scenes: Array[PackedScene] = [load("res://pickups/health_small.tscn")]
	station.set(&"pickup_scenes", scenes)
	level.add_child(station)
	await _frames(2)
	_check(not _heard.has(&"sfx_pickup_supply_respawn"), "a station's first pickup is not a restock")
	for _i: int in 2:
		var pickup: Node = station.call(&"get_pickup")
		pickup.emit_signal(&"collected", 1.0)
		pickup.free()
		station.call(&"restock_now")
		await _frames(1)


func _skills(level: Node) -> void:
	var player: Node = _tree().get_first_node_in_group(&"player")
	_check(player != null, "level_1 has no player")
	if player == null:
		return
	var skills: Node = _tree().root.get_node(^"Skills")
	var had: Variant = skills.get(&"_owned")
	skills.set(&"_owned", {&"hang_time": true, &"return_charge": true, &"chain_feed": true, &"scavenger": true})
	var limit: GDScript = load("res://player/skills/satchel_refund_limit.gd")
	var gun: Node = player.get_node(^"Camera/MultiF")
	for _i: int in 2:
		# Hang Time: a weakpoint hit while falling in the air
		player.set(&"_cause", &"jump")
		player.set(&"velocity", Vector3(0, -5, 0))
		player.get(&"air_actions_used").erase(&"hang_time")
		player.set(&"motion_locked", false)
		player.call(&"try_hang_time")
		# Return Charge: a weakpoint kill during a blast flight, with a satchel missing
		limit.call(&"reset")
		player.set(&"_blast_in_flight", true)
		player.get_node(^"Abilities/Satchel").call(&"set_satchel_count", 0)
		# Chain Feed: the same kill refills a magazine that is short
		var mode: StringName = gun.call(&"current_mode")
		var ammo: Object = gun.get(&"_ammo")[mode]
		ammo.set(&"in_mag", 1)
		Events.ammo_changed.emit(mode, 1, int(ammo.get(&"reserve"))) # what firing the magazine down announces
		Events.enemy_killed.emit(Node.new(), true)
		await _frames(2)
		# Scavenger: a drop that flies to the player
		var drop: Node3D = (load("res://pickups/ammo_rifle_pickup.tscn") as PackedScene).instantiate()
		drop.set(&"fly_to", player)
		drop.position = Vector3(40, 40, 40)
		level.add_child(drop)
		await _frames(1)
		drop.queue_free()
	skills.set(&"_owned", had)
	limit.call(&"reset")


func _check_heard(id: StringName) -> void:
	var heard: Array = _heard.get(id, [])
	_check(not heard.is_empty(), "%s: its trigger played nothing" % id)
	if IDS[id][0] >= 2:
		_check(heard.size() >= 2, "%s: played only %d time(s)" % [id, heard.size()])
		for i: int in range(1, heard.size()):
			_check(heard[i] != heard[i - 1], "%s: the same take twice in a row" % id)


## Notes a played stream under `id`, after checking it really is that id's shipped file (not a synth).
func _hear(stream: AudioStream, id: StringName) -> void:
	var path: String = stream.resource_path if stream != null else ""
	_check(path.begins_with("res://audio/sfx/") and path.get_file().begins_with(String(id) + "_"),
			"%s: not its recorded file ('%s')" % [id, path])
	if not _heard.has(id):
		_heard[id] = []
	_heard[id].append(stream)


func _frames(count: int) -> void:
	for _i: int in count:
		await _tree().process_frame
