class_name DoorAudio
extends Node
## Arena door sounds (#693). Add one `DoorAudio` node anywhere in a level: it listens to
## `Events.arena_started` / `Events.arena_cleared` and plays at every door in group `arena_door`.
## Lock: a heavy grind that lands in a thud as the slab closes. Unlock: a light clang of the latch
## and a rising servo whine. Recorded takes (#887, `audio/sfx/world/`), on the `SFX` bus, 3D with max 40 m.
## It never edits the door.
## Mounted: `arena_door.tscn` has one `DoorAudio` child and `ArenaDoor` joins group `arena_door`. A
## `DoorAudio` whose parent is such a door is "local": it plays only on that door, and only when the
## door really changed (lock after the arena locked it, open only after it had been locked), so
## several arenas in one level never grind each other's doors.

const AudioBusesScript := preload("res://audio/audio_buses.gd")

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")

const DOOR_GROUP := &"arena_door"
const MAX_DISTANCE_M := 40.0
const LOCK_DB := 0.0
const UNLOCK_DB := -4.0

## Fired for each door a sound starts on. `kind` is `&"lock"` or `&"unlock"`.
signal sound_played(kind: StringName, door: Node3D, player: AudioStreamPlayer3D)

var _players: Dictionary = {} # door instance id -> {lock, unlock}
var _local_door: Node3D = null
var _sounded_locked := false


func _ready() -> void:
	AudioBusesScript.ensure_loaded()
	var parent: Node = get_parent()
	# A child's _ready runs before its parent's, so the door is not in the group yet: test the methods.
	if parent is Node3D and parent.has_method(&"is_locked") and parent.has_method(&"unlock"):
		_local_door = parent as Node3D
		_sounded_locked = bool(_local_door.get(&"start_locked"))
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)


func _on_arena_started(_arena_id: StringName) -> void:
	if _local_door != null:
		if bool(_local_door.call(&"is_locked")) and not _sounded_locked:
			_sounded_locked = true
			_play_at(&"lock", _local_door)
		return
	_play_all(&"lock")


func _on_arena_cleared(_arena_id: StringName) -> void:
	var restored := bool(SaveSlots.get(&"_resuming"))  # a loaded save, not a fight (#2356)
	if _local_door != null:
		if _sounded_locked and not bool(_local_door.call(&"is_locked")):
			_sounded_locked = false
			if not restored:
				_play_at(&"unlock", _local_door)
		return
	if not restored:
		_play_all(&"unlock")


func _play_all(kind: StringName) -> void:
	for node: Node in get_tree().get_nodes_in_group(DOOR_GROUP):
		var door := node as Node3D
		if door != null and door.is_inside_tree():
			_play_at(kind, door)


func _play_at(kind: StringName, door: Node3D) -> void:
	var slots: Dictionary = _players.get(door.get_instance_id(), {})
	var player: AudioStreamPlayer3D = slots.get(kind)
	if player == null or not is_instance_valid(player):
		player = AudioStreamPlayer3D.new()
		player.name = "DoorAudio_%s" % kind
		player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
		player.max_distance = MAX_DISTANCE_M
		player.volume_db = LOCK_DB if kind == &"lock" else UNLOCK_DB
		door.add_child(player)
		player.position = Vector3(0.0, 1.6, 0.0) # middle of the slab
		slots[kind] = player
		_players[door.get_instance_id()] = slots
	WorldSfx.play(player, &"sfx_world_arena_door_lock" if kind == &"lock" else &"sfx_world_arena_door_unlock")
	sound_played.emit(kind, door, player)
