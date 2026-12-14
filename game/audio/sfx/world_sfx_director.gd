extends Node
## Recorded sounds for arena calls, pickups and level props (#887). A child of `combat_audio.tscn`, so
## `CombatFx` runs it in every level. It only listens: `Events` for the arena alarm, next-wave warning and
## all-clear; each `Pickup`'s `collected`; and the signals of spawn chutes, blast shutters, furnace vents,
## cracked barricades and L3 shortcuts. The props still own their players (bus, volume, position): this
## node puts a recorded take into them in the same frame they start. With several copies in the tree only
## the last in tree order answers. Arena doors (`DoorAudio`), breakables (`BreakFx`) and skill effects
## (`skill_fx.gd`) play their own.
##
## Also (#890): respawn, checkpoint, level exit, secrets and padlocks, the crackle on a marked (Salvage)
## prop, supply restocks, tool unlocks and the Hang Time / Return Charge / Chain Feed / Scavenger cues.

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PickupScript := preload("res://pickups/pickup.gd")
const ChuteScript := preload("res://levels/props/spawn_chute.gd")
const ShutterScript := preload("res://levels/props/blast_shutter.gd")
const VentScript := preload("res://levels/props/furnace_vent.gd")
const BarricadeScript := preload("res://levels/level3/l3_cracked_barricade.gd")
const ShortcutScript := preload("res://levels/level3/l3_shortcut.gd")
const ToolUnlocksScript := preload("res://player/tool_unlocks.gd")

const GROUP := &"world_sfx"
## Levels per id in dB (weapons stay the loudest; no `Tune` key: core file).
const DB := {
	&"sfx_world_arena_alarm": -4.0, &"sfx_world_wave_incoming": -5.0, &"sfx_world_arena_clear": -4.0,
	&"sfx_pickup_health_small": -6.0, &"sfx_pickup_health_large": -5.0, &"sfx_pickup_ammo_rifle": -6.0,
	&"sfx_pickup_ammo_volley": -6.0, &"sfx_pickup_satchel": -6.0, &"sfx_world_shutter_close": -2.0,
	&"sfx_world_chute_drop": -2.0, &"sfx_world_barricade_break": 0.0,
	&"sfx_player_respawn": -4.0, &"sfx_world_checkpoint": -8.0, &"sfx_world_exit_open": -3.0,
	&"sfx_world_secret_open": -2.0, &"sfx_world_padlock_break": -1.0, &"sfx_world_salvage_mark_break": -6.0,
	&"sfx_pickup_supply_respawn": -6.0, &"sfx_pickup_tool_unlock": -3.0, &"sfx_skill_hang_time": -6.0,
	&"sfx_skill_return_charge": -7.0, &"sfx_skill_chain_feed": -8.0, &"sfx_skill_scavenger_pull": -8.0,
}

## Fired whenever a recorded sound starts. `player` is an `AudioStreamPlayer` or `AudioStreamPlayer3D`.
signal sound_played(id: StringName, player: Node)

var _players: Dictionary = {} # id -> AudioStreamPlayer or AudioStreamPlayer3D
var _exits: Array[WeakRef] = []
var _mags: Dictionary = {} # weapon mode -> rounds in the magazine
var _refill_frame: int = -1


func _ready() -> void:
	AudioBusesScript.ensure_loaded()
	add_to_group(GROUP)
	Events.arena_started.connect(_on_arena_started)
	Events.wave_started.connect(_on_wave_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.player_respawned.connect(_play_flat.bind(&"sfx_player_respawn"))
	Events.tool_unlocked.connect(_on_tool_unlocked)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.enemy_killed.connect(_on_enemy_killed)
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "Node", true, false):
		_on_node_added(node)


func get_player(id: StringName) -> Node:
	return _players.get(id)


func _active() -> bool:
	# `CombatFx` parks its copy outside the tree while a local `combat_audio` exists
	return is_inside_tree() and get_tree().get_nodes_in_group(GROUP).back() == self


func _on_arena_started(_arena_id: StringName) -> void:
	_play_flat(&"sfx_world_arena_alarm")


func _on_wave_started(_arena_id: StringName, wave: int) -> void:
	if wave > 1: # wave 1 starts with the alarm
		_play_flat(&"sfx_world_wave_incoming")


func _on_arena_cleared(_arena_id: StringName) -> void:
	var restored := bool(SaveSlots.get(&"_resuming"))  # a loaded save, not a fight (#2356)
	if not restored:
		_play_flat(&"sfx_world_arena_clear")
	_check_exits.call_deferred(restored) # after the exits have heard it too


## `quiet`: the exits found open are only marked, so they are not announced later either.
func _check_exits(quiet: bool) -> void:
	if not is_inside_tree():
		return
	for ref: WeakRef in _exits:
		var exit := ref.get_ref() as Node3D
		if exit == null or exit.has_meta(&"sfx_opened") or (exit.get(&"required_arena_ids") as Array).is_empty() \
				or not bool(exit.call(&"is_open")):
			continue
		if _active():
			exit.set_meta(&"sfx_opened", true)
			if not quiet:
				_play_at(&"sfx_world_exit_open", exit.global_position + Vector3.UP * 1.5)


func _on_tool_unlocked(_tool: StringName) -> void:
	if ToolUnlocksScript.restoring:  # a loaded save, not a pickup (#2342)
		return
	_play_flat(&"sfx_pickup_tool_unlock")


func _on_ammo_changed(mode: StringName, in_mag: int, _reserve: int) -> void:
	if in_mag > int(_mags.get(mode, in_mag)):
		_refill_frame = Engine.get_process_frames()
	_mags[mode] = in_mag


## Chain Feed refills inside a weakpoint kill: deferred, so it does not matter who heard the kill first.
func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	if by_weakpoint:
		_check_chain_feed.call_deferred(Engine.get_process_frames())


func _check_chain_feed(kill_frame: int) -> void:
	if _refill_frame == kill_frame and Skills.owns(&"chain_feed"):
		_play_flat(&"sfx_skill_chain_feed")


func _on_node_added(node: Node) -> void:
	if not (node is PickupScript or node is ChuteScript or node is ShutterScript or node is VentScript
			or node is BarricadeScript or node is ShortcutScript or _is_cue_source(node)):
		return
	# hooked only once ready, so a shutter that starts closed does not slam while the level loads
	if node.is_node_ready():
		_hook(node)
	elif not node.ready.is_connected(_hook):
		node.ready.connect(_hook.bind(node), CONNECT_ONE_SHOT)


## #890: found by what they emit, so this autoload child need not preload arenas, levels or the player.
func _is_cue_source(node: Node) -> bool:
	return node.has_signal(&"checkpoint_saved") or node.has_signal(&"level_finished") \
			or node.has_signal(&"snapped") or node.has_signal(&"hit_held") \
			or node.has_signal(&"hang_time_started") or node.has_signal(&"satchel_returned") \
			or (node.has_signal(&"opened") and &"secret_id" in node)


func _hook(node: Node) -> void:
	if node is PickupScript:
		_connect(node, &"collected", _on_collected.bind(node))
		_on_pickup_placed(node)
	elif node.has_signal(&"checkpoint_saved"):
		_connect(node, &"checkpoint_saved", _on_checkpoint_saved)
	elif node.has_signal(&"level_finished"):
		_exits.append(weakref(node))
	elif node.has_signal(&"snapped"):
		_connect(node, &"snapped", _on_padlock_snapped.bind(node))
	elif node.has_signal(&"hit_held"):
		_connect(node, &"broken", _on_prop_broken)
	elif node.has_signal(&"hang_time_started"):
		_connect(node, &"hang_time_started", _play_flat.bind(&"sfx_skill_hang_time"))
	elif node.has_signal(&"satchel_returned"):
		_connect(node, &"satchel_returned", _play_flat.bind(&"sfx_skill_return_charge"))
	elif node.has_signal(&"opened") and &"secret_id" in node:
		_connect(node, &"opened", _on_secret_opened.bind(node))
	elif node is ChuteScript:
		_connect(node, &"tell_started", _on_tell_started.bind(node))
		_connect(node, &"spawned", _on_spawned.bind(node))
	elif node is ShutterScript:
		_connect(node, &"hiss_played", _on_shutter_open.bind(node))
		_connect(node, &"locked", _on_shutter_closed.bind(node))
	elif node is VentScript:
		_connect(node, &"phase_changed", _on_vent_phase.bind(node))
	elif node is BarricadeScript:
		_connect(node, &"opened", _on_barricade_opened.bind(node))
	elif node is ShortcutScript:
		_connect(node, &"opened", _on_shortcut_opened.bind(node))


func _connect(node: Node, signal_name: StringName, to: Callable) -> void:
	if not node.is_connected(signal_name, to):
		node.connect(signal_name, to)


func _on_collected(_amount: float, pickup: Node) -> void:
	var kind: StringName = pickup.get(&"pickup_kind")
	var id := StringName("sfx_pickup_%s" % kind)
	if kind == &"health":
		id = &"sfx_pickup_health_large" if pickup.scene_file_path.ends_with("health_large.tscn") \
				else &"sfx_pickup_health_small"
	if DB.has(id):
		_play_flat(id)
	var station: Node = _station_of(pickup)
	if station != null:
		station.set_meta(&"sfx_taken", true)


## A Scavenger drop flies to the player; a pickup on a supply station that was emptied is a restock.
func _on_pickup_placed(pickup: Node) -> void:
	if is_instance_valid(pickup.get(&"fly_to")):
		_play_flat(&"sfx_skill_scavenger_pull")
	var station: Node = _station_of(pickup)
	if station != null and station.has_meta(&"sfx_taken") and _active():
		station.remove_meta(&"sfx_taken")
		_play_at(&"sfx_pickup_supply_respawn", (pickup as Node3D).global_position)


## The `SupplyStation` whose pedestal (itself or its `Slot`) holds `pickup`, or null.
func _station_of(pickup: Node) -> Node:
	var node: Node = pickup.get_parent()
	for _i: int in 2:
		if node == null:
			return null
		if node.has_method(&"restock_now"):
			return node
		node = node.get_parent()
	return null


func _on_checkpoint_saved(_checkpoint: Resource) -> void:
	_play_flat(&"sfx_world_checkpoint")


func _on_padlock_snapped(padlock: Node) -> void:
	_play_at(&"sfx_world_padlock_break", (padlock as Node3D).global_position)


func _on_secret_opened(pocket: Node) -> void:
	_play_at(&"sfx_world_secret_open", (pocket as Node3D).global_position + Vector3.UP * 1.2)


## A marked (Salvage) prop adds a papery ink crackle to its break.
func _on_prop_broken(prop: Node) -> void:
	if bool(prop.get(&"marked")):
		_play_at(&"sfx_world_salvage_mark_break", (prop as Node3D).global_position)


func _on_tell_started(_duration_s: float, chute: Node) -> void:
	var player := chute.get_node_or_null(^"%ClangAudio") as AudioStreamPlayer3D
	# a silent preview never started the clang
	if _active() and player != null and player.playing:
		_start(player, &"sfx_world_chute_clang")


func _on_spawned(spawned: Node3D, chute: Node) -> void:
	var at: Vector3 = (spawned if spawned != null else chute as Node3D).global_position
	_play_at(&"sfx_world_chute_drop", at)


func _on_shutter_open(shutter: Node) -> void:
	var player := shutter.get_node_or_null(^"%HissAudio") as AudioStreamPlayer3D
	if _active() and player != null:
		_start(player, &"sfx_world_shutter_open")


func _on_shutter_closed(shutter: Node) -> void:
	_play_at(&"sfx_world_shutter_close", (shutter as Node3D).global_position + Vector3.UP * 1.4)


func _on_vent_phase(phase: int, vent: Node) -> void:
	if not _active():
		return
	var clang := vent.get_node_or_null(^"ClangAudio") as AudioStreamPlayer3D
	var hiss := vent.get_node_or_null(^"HissAudio") as AudioStreamPlayer3D
	var roar := vent.get_node_or_null(^"RoarAudio") as AudioStreamPlayer3D
	if clang == null or hiss == null or roar == null:
		return
	match phase:
		VentScript.Phase.TELL:
			_start(clang, &"sfx_world_vent_clang")
			_start(hiss, &"sfx_world_vent_hiss_rise")
		VentScript.Phase.ACTIVE:
			_start(roar, &"sfx_world_vent_roar_loop", true)
		VentScript.Phase.COOLDOWN:
			_start(clang, &"sfx_world_vent_clang")


func _on_barricade_opened(barricade: Node) -> void:
	_play_at(&"sfx_world_barricade_break", (barricade as Node3D).global_position + Vector3.UP * 1.2)


## The shortcut adds its own hiss player under the grapple hook just before `opened`.
func _on_shortcut_opened(shortcut: Node) -> void:
	if not _active():
		return
	for player: Node in shortcut.find_children("*", "AudioStreamPlayer3D", true, false):
		if (player as AudioStreamPlayer3D).playing:
			_start(player, &"sfx_world_shutter_open")


func _start(player: Node, id: StringName, loop: bool = false) -> void:
	WorldSfx.play(player, id, loop)
	sound_played.emit(id, player)


func _play_flat(id: StringName) -> void:
	if not _active():
		return
	var player: AudioStreamPlayer = _players.get(id)
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = String(id)
		player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
		player.volume_db = DB[id]
		player.max_polyphony = 2
		add_child(player)
		_players[id] = player
	_start(player, id)


func _play_at(id: StringName, at: Vector3) -> void:
	if not _active():
		return
	var player: AudioStreamPlayer3D = _players.get(id)
	if player == null:
		player = AudioStreamPlayer3D.new()
		player.name = String(id)
		player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
		player.volume_db = DB[id]
		player.max_db = DB[id]
		player.unit_size = 10.0
		player.max_distance = 60.0
		player.max_polyphony = 3
		add_child(player)
		_players[id] = player
	player.global_position = at
	_start(player, id)
