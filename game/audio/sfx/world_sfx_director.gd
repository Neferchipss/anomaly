extends Node
## Recorded sounds for arena calls, pickups and level props (#887). A child of `combat_audio.tscn`, so
## `CombatFx` runs it in every level. It only listens: `Events` for the arena alarm, next-wave warning and
## all-clear; each `Pickup`'s `collected`; and the signals of spawn chutes, blast shutters, furnace vents,
## cracked barricades and L3 shortcuts. The props still own their players (bus, volume, position): this
## node puts a recorded take into them in the same frame they start. With several copies in the tree only
## the last in tree order answers. Arena doors (`DoorAudio`), breakables (`BreakFx`) and skill effects
## (`skill_fx.gd`) play their own.

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PickupScript := preload("res://pickups/pickup.gd")
const ChuteScript := preload("res://levels/props/spawn_chute.gd")
const ShutterScript := preload("res://levels/props/blast_shutter.gd")
const VentScript := preload("res://levels/props/furnace_vent.gd")
const BarricadeScript := preload("res://levels/level3/l3_cracked_barricade.gd")
const ShortcutScript := preload("res://levels/level3/l3_shortcut.gd")

const GROUP := &"world_sfx"
## Levels per id in dB (weapons stay the loudest; no `Tune` key: core file).
const DB := {
	&"sfx_world_arena_alarm": -4.0, &"sfx_world_wave_incoming": -5.0, &"sfx_world_arena_clear": -4.0,
	&"sfx_pickup_health_small": -6.0, &"sfx_pickup_health_large": -5.0, &"sfx_pickup_ammo_rifle": -6.0,
	&"sfx_pickup_ammo_volley": -6.0, &"sfx_pickup_satchel": -6.0, &"sfx_world_shutter_close": -2.0,
	&"sfx_world_chute_drop": -2.0, &"sfx_world_barricade_break": 0.0,
}
const VENT_HISS_DB := -4.0

## Fired whenever a recorded sound starts. `player` is an `AudioStreamPlayer` or `AudioStreamPlayer3D`.
signal sound_played(id: StringName, player: Node)

var _players: Dictionary = {} # id -> AudioStreamPlayer or AudioStreamPlayer3D


func _ready() -> void:
	AudioBusesScript.ensure_loaded()
	add_to_group(GROUP)
	Events.arena_started.connect(_on_arena_started)
	Events.wave_started.connect(_on_wave_started)
	Events.arena_cleared.connect(_on_arena_cleared)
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
	_play_flat(&"sfx_world_arena_clear")


func _on_node_added(node: Node) -> void:
	if not (node is PickupScript or node is ChuteScript or node is ShutterScript or node is VentScript
			or node is BarricadeScript or node is ShortcutScript):
		return
	# hooked only once ready, so a shutter that starts closed does not slam while the level loads
	if node.is_node_ready():
		_hook(node)
	elif not node.ready.is_connected(_hook):
		node.ready.connect(_hook.bind(node), CONNECT_ONE_SHOT)


func _hook(node: Node) -> void:
	if node is PickupScript:
		_connect(node, &"collected", _on_collected.bind(node))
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
			hiss.volume_db = VENT_HISS_DB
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
