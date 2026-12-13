extends Node
## Recorded sounds for the player's death, gore gibs and abilities (#886). A child of
## `combat_audio.tscn`, so `CombatFx` runs it in every level. It only listens: `Events`, the satchel's
## `thrown`, the live charge arming and the Rage dash's `started`. One player per sound id. With
## several copies in the tree only the last in tree order answers. Jump, landings, heartbeat, grapple,
## blast, mag refill and Rage shot are played by their own owners.
##
## DESIGN → Decided 2026-12-11, "Rage audio": no stinger, no heartbeat, no new audio. So the four
## Rage-state takes (activate, loop, ready, end) are wired but silent until `RAGE_STATE_SOUNDS` is true.
## Rage Burst and Rage dash are ability sounds and play.

const MoveSfx := preload("res://audio/sfx/move_sfx.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SatchelScript := preload("res://player/abilities/satchel.gd")
const DashScript := preload("res://player/abilities/rage_dash.gd")

const RAGE_STATE_SOUNDS := false
const GROUP := &"move_sfx"
## Levels per id in dB: blasts near the weapons, the rest under them (no `Tune` key: core file).
const DB := {
	&"sfx_player_death": -2.0, &"sfx_combat_gore_gib": -5.0, &"sfx_grapple_lock_on": -10.0,
	&"sfx_satchel_throw": -6.0, &"sfx_satchel_arm_beep": -8.0, &"sfx_rage_dash": -3.0,
	&"sfx_rage_burst": 0.0, &"sfx_rage_activate": -3.0, &"sfx_rage_loop": -12.0,
	&"sfx_rage_ready": -5.0, &"sfx_rage_end": -5.0,
}
## The crosshair can flicker over a hook: one tick per this long.
const LOCK_ON_GAP_S := 0.15
## Several enemies dying at once make one splat.
const GIB_GAP_S := 0.08

## Set false by tests that check the held Rage-state takes.
var rage_state_sounds: bool = RAGE_STATE_SOUNDS

## Fired whenever a recorded sound starts.
signal sound_played(id: StringName, stream: AudioStream)

var _players: Dictionary = {} # id -> AudioStreamPlayer
var _charges: Array = [] # thrown satchels still to beep (untyped: a freed one must be erasable)
var _last_s: Dictionary = {} # id -> time of the last play
var _rage_full: bool = false


func _ready() -> void:
	# a death stops the tree: the death sound must still be heard
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBusesScript.ensure_loaded()
	add_to_group(GROUP)
	Events.player_died.connect(_on_player_died)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.grapple_target_changed.connect(_on_grapple_target_changed)
	Events.rage_burst.connect(_on_rage_burst)
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.rage_changed.connect(_on_rage_changed)
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "Node", true, false):
		_on_node_added(node)


func get_player(id: StringName) -> AudioStreamPlayer:
	return _players.get(id)


func _physics_process(_delta: float) -> void:
	for charge: Variant in _charges.duplicate():
		if not is_instance_valid(charge):
			_charges.erase(charge)
		elif (charge as Node).call(&"is_armed"):
			_charges.erase(charge)
			_play(&"sfx_satchel_arm_beep")


func _active() -> bool:
	# `CombatFx` parks its copy outside the tree while a local `combat_audio` exists
	return is_inside_tree() and get_tree().get_nodes_in_group(GROUP).back() == self


func _on_node_added(node: Node) -> void:
	if node is SatchelScript:
		if not node.is_connected(&"thrown", _on_satchel_thrown):
			node.connect(&"thrown", _on_satchel_thrown)
	elif node is DashScript:
		if not node.is_connected(&"started", _on_dash_started):
			node.connect(&"started", _on_dash_started)


func _on_satchel_thrown(charge: Node3D) -> void:
	_play(&"sfx_satchel_throw")
	if _active():
		_charges.append(charge)


func _on_dash_started(_direction: Vector3) -> void:
	_play(&"sfx_rage_dash")


func _on_player_died() -> void:
	_stop(&"sfx_rage_loop")
	_play(&"sfx_player_death")


func _on_enemy_killed(_enemy: Node, _by_weakpoint: bool) -> void:
	if Tune.data.gore_enabled:
		_play(&"sfx_combat_gore_gib", GIB_GAP_S)


func _on_grapple_target_changed(target: Node3D) -> void:
	if target != null:
		_play(&"sfx_grapple_lock_on", LOCK_ON_GAP_S)


func _on_rage_burst(_position: Vector3, _radius: float) -> void:
	_play(&"sfx_rage_burst")


func _on_rage_activated() -> void:
	if rage_state_sounds:
		_play(&"sfx_rage_activate")
		_play(&"sfx_rage_loop", 0.0, true)


func _on_rage_ended() -> void:
	_stop(&"sfx_rage_loop")
	if rage_state_sounds:
		_play(&"sfx_rage_end")


func _on_rage_changed(value: float) -> void:
	var full: bool = value >= Tune.data.rage_max - 0.001
	if full and not _rage_full and rage_state_sounds:
		_play(&"sfx_rage_ready")
	_rage_full = full


func _play(id: StringName, gap_s: float = 0.0, loop: bool = false) -> void:
	if not _active():
		return
	var now_s: float = Time.get_ticks_msec() / 1000.0
	if gap_s > 0.0 and now_s - float(_last_s.get(id, -100.0)) < gap_s:
		return
	_last_s[id] = now_s
	var player: AudioStreamPlayer = _players.get(id)
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = String(id)
		player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
		player.volume_db = DB[id]
		if not loop:
			player.max_polyphony = 3
		add_child(player)
		_players[id] = player
	MoveSfx.play(player, id, loop)
	sound_played.emit(id, player.stream)


func _stop(id: StringName) -> void:
	var player: AudioStreamPlayer = _players.get(id)
	if player != null:
		player.stop()
