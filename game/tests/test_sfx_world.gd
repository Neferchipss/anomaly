extends RefCounted
## #887: skill effects, arena doors and calls, shutters, chutes, vents, barricades, pickups and breakables
## play the recorded ElevenLabs takes. Every id: its files exist and load as AudioStream; its real trigger
## (the game's own scene and signal) plays a file-backed stream; two plays in a row pick different takes
## when there are 2 or more.

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const BreakFxScript := preload("res://vfx/comic_words/break_fx.gd")
const BreakableScript := preload("res://systems/breakable/breakable.gd")

## id -> [takes shipped (weak ones are left out), target seconds (0 = loop)]
const IDS := {
	&"sfx_break_cover_crate": [1, 0.8], &"sfx_break_glass_lamp": [2, 0.6], &"sfx_break_jar": [3, 0.5],
	&"sfx_break_junk": [3, 0.6], &"sfx_break_metal_drum": [1, 0.7], &"sfx_break_prop_hit": [3, 0.2],
	&"sfx_break_wood_crate": [1, 0.6], &"sfx_pickup_ammo_rifle": [2, 0.4], &"sfx_pickup_ammo_volley": [1, 0.45],
	&"sfx_pickup_health_large": [2, 0.7], &"sfx_pickup_health_small": [2, 0.45], &"sfx_pickup_satchel": [1, 0.5],
	&"sfx_skill_comet_slam": [2, 0.7], &"sfx_skill_deadeye_pierce": [2, 0.35], &"sfx_skill_deadeye_ready": [1, 0.4],
	&"sfx_skill_deadeye_tick": [1, 0.15], &"sfx_skill_domino_ripple": [1, 0.45],
	&"sfx_skill_second_round_load": [1, 0.6], &"sfx_world_arena_alarm": [1, 1.0], &"sfx_world_arena_clear": [1, 1.5],
	&"sfx_world_arena_door_lock": [2, 1.2], &"sfx_world_arena_door_unlock": [1, 1.0],
	&"sfx_world_barricade_break": [2, 1.5], &"sfx_world_chute_clang": [3, 0.5], &"sfx_world_chute_drop": [2, 0.5],
	&"sfx_world_shutter_close": [2, 0.8], &"sfx_world_shutter_open": [1, 0.8], &"sfx_world_vent_clang": [2, 0.5],
	&"sfx_world_vent_hiss_rise": [1, 1.5], &"sfx_world_vent_roar_loop": [1, 0.0], &"sfx_world_wave_incoming": [1, 0.8],
}

var _failed: Array[String] = []
var _heard: Dictionary = {} # id -> Array[AudioStream], in play order


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_every_id_has_its_takes_and_they_load_as_audio_streams() -> void:
	for id: StringName in IDS:
		var loop: bool = IDS[id][1] == 0.0
		var takes: Array = WorldSfx.takes(id, loop)
		_check(takes.size() == IDS[id][0], "%s: expected %d takes, found %d" % [id, IDS[id][0], takes.size()])
		for stream: AudioStream in takes:
			_check(stream is AudioStreamOggVorbis, "%s is not an Ogg stream" % id)
			_check(stream.get_length() > 0.05, "%s is empty" % id)
			if loop:
				_check((stream as AudioStreamOggVorbis).loop, "%s must loop" % id)
			else:
				_check(stream.get_length() <= float(IDS[id][1]) + 0.02, "%s too long (%.2f s)" % [id, stream.get_length()])


func test_every_trigger_plays_a_recorded_take_and_not_the_same_twice() -> void:
	_heard.clear()
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	world.name = "level_1"
	tree.root.add_child(world)
	await _frames(3)
	var director: Node = tree.get_nodes_in_group(&"world_sfx").back() if tree.has_group(&"world_sfx") else null
	_check(director != null, "combat_audio.tscn (CombatFx) mounts no WorldSfx: no level would play these")
	if director == null:
		world.free()
		return
	var on_played := func(id: StringName, player: Node) -> void: _hear(player.get(&"stream"), id)
	director.connect(&"sound_played", on_played)

	for _i: int in 2:
		Events.arena_started.emit(&"sfx_test")
		Events.wave_started.emit(&"sfx_test", 2)
		Events.arena_cleared.emit(&"sfx_test")
	await _pickups(world)
	await _props(world)
	_doors(world)
	await _breakables(world)
	_skills(world)

	director.disconnect(&"sound_played", on_played)
	for id: StringName in IDS:
		var heard: Array = _heard.get(id, [])
		_check(not heard.is_empty(), "%s: its trigger played nothing" % id)
		if IDS[id][0] >= 2:
			_check(heard.size() >= 2, "%s: played only %d time(s)" % [id, heard.size()])
			for i: int in range(1, heard.size()):
				_check(heard[i] != heard[i - 1], "%s: the same take twice in a row" % id)
	world.free()
	await _frames(2)


func _pickups(world: Node3D) -> void:
	for scene: String in ["health_small", "health_large", "ammo_rifle_pickup", "ammo_volley_pickup", "satchel_pickup"]:
		var pickup: Node = (load("res://pickups/%s.tscn" % scene) as PackedScene).instantiate()
		world.add_child(pickup)
		await _frames(1)
		for _i: int in 2:
			pickup.emit_signal(&"collected", 1.0)
		pickup.queue_free()


func _props(world: Node3D) -> void:
	var chute: Node = (load("res://levels/props/spawn_chute.tscn") as PackedScene).instantiate()
	var shutter: Node = (load("res://levels/props/blast_shutter.tscn") as PackedScene).instantiate()
	var vent: Node = (load("res://levels/props/furnace_vent.tscn") as PackedScene).instantiate()
	vent.set(&"auto_cycle", false)
	for node: Node in [chute, shutter, vent]:
		world.add_child(node)
	await _frames(2)
	_check(not _heard.has(&"sfx_world_shutter_close"), "a shutter that starts closed must not slam on load")
	for i: int in 3:
		chute.call(&"trigger_tell_preview", true)
		chute.emit_signal(&"spawned", null)
		shutter.call(&"unlock", true)
		shutter.call(&"_on_unlock_started")
		shutter.call(&"lock", true)
		vent.call(&"set_phase", 1) # tell
		vent.call(&"set_phase", 2) # live
		vent.call(&"set_phase", 3) # cooldown
	var barricade_script: GDScript = load("res://levels/level3/l3_cracked_barricade.gd")
	for i: int in 2:
		var barricade: StaticBody3D = barricade_script.new()
		var shape := CollisionShape3D.new()
		shape.name = "Collision"
		shape.shape = BoxShape3D.new()
		barricade.add_child(shape)
		var panels := Node3D.new()
		panels.name = "Panels"
		barricade.add_child(panels)
		world.add_child(barricade)
		await _frames(1)
		barricade.call(&"open")


func _doors(world: Node3D) -> void:
	var door: Node = (load("res://levels/arena/arena_door.tscn") as PackedScene).instantiate()
	world.add_child(door)
	var audio: Node = door.get_node(^"DoorAudio")
	audio.connect(&"sound_played", func(kind: StringName, _d: Node3D, player: AudioStreamPlayer3D) -> void:
		_hear(player.stream, &"sfx_world_arena_door_%s" % kind))
	for i: int in 2:
		door.call(&"lock", true)
		Events.arena_started.emit(&"door_test")
		door.call(&"unlock", true)
		Events.arena_cleared.emit(&"door_test")


func _breakables(world: Node3D) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for kind: String in ["cover_crate", "lamp", "jar", "junk", "drum", "crate"]:
		for i: int in 2:
			var prop: StaticBody3D = BreakableScript.new()
			prop.set(&"kind", kind)
			prop.set(&"use_kit_art", false)
			prop.set(&"marked", false)
			prop.set(&"hits_to_break", 3 if kind == "cover_crate" else 1)
			prop.position = Vector3(60.0 + i * 3.0, 0.0, 60.0)
			world.add_child(prop)
			await tree.physics_frame
			var before: Array = _playing_streams()
			for hit: int in (3 if kind == "cover_crate" else 1):
				prop.call(&"apply_damage", 5.0, null)
				for stream: AudioStream in _playing_streams():
					if not before.has(stream) or String(stream.resource_path).contains("prop_hit"):
						_hear(stream)
				before = _playing_streams()
				for player: Node in _break_players():
					player.free()
				before = []
				await tree.physics_frame
				await tree.physics_frame


func _skills(world: Node3D) -> void:
	var plays: Dictionary = {
		"deadeye_streak": func(fx: Node) -> void: fx.call(&"show_streak", 3),
		"deadeye_pierce": func(fx: Node) -> void: fx.call(&"play", Vector3.ZERO, Vector3(0, 0, -8)),
		"domino_ripple": func(fx: Node) -> void: fx.call(&"play", Vector3.ZERO),
		"comet_shockwave": func(fx: Node) -> void: fx.call(&"play", Vector3.ZERO),
		"second_round_glint": func(fx: Node) -> void: fx.call(&"play"),
	}
	for name: String in plays:
		for i: int in 2:
			var fx: Node = (load("res://vfx/skills/%s.tscn" % name) as PackedScene).instantiate()
			world.add_child(fx)
			(plays[name] as Callable).call(fx)
			for child: Node in fx.get_children():
				if child is AudioStreamPlayer3D:
					_hear((child as AudioStreamPlayer3D).stream)
			fx.free()


func _break_players() -> Array:
	var out: Array = []
	for fx: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(BreakFxScript.GROUP):
		for child: Node in fx.get_children():
			if child is AudioStreamPlayer3D and not child.is_queued_for_deletion():
				out.append(child)
	return out


func _playing_streams() -> Array:
	return _break_players().map(func(p: AudioStreamPlayer3D) -> AudioStream: return p.stream)


## Notes a played stream under the id in its file name, after checking it really is a shipped file.
func _hear(stream: AudioStream, expected: StringName = &"") -> void:
	var path: String = stream.resource_path if stream != null else ""
	_check(path.begins_with("res://audio/sfx/world/") or path.begins_with("res://audio/sfx/skills/"),
			"%s: a stream that is not a recorded file was played (%s)" % [expected, path])
	var id := StringName(path.get_file().get_basename().left(-3))
	if expected != &"":
		_check(id == expected, "expected %s, heard %s" % [expected, path.get_file()])
	if not _heard.has(id):
		_heard[id] = []
	_heard[id].append(stream)


func _frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.process_frame
