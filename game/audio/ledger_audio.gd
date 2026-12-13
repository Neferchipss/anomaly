class_name LedgerAudio
extends Node
## Sounds for the Ledger (#660): a tick for each find, a latch click for a secret, a low stinger for
## contraband, an ink stamp when a Mark completes. Listens only to `Events.ledger_item_found` and
## `Events.ledger_mark_completed`; `ledger_first_mark` has no sound (the skill point sound, #525, covers it).
## Layered under the smash sounds (#631); it stays quiet on purpose (`*_db` below, set per sound).
##
## Silent while the death screen is up (`player_died` .. `player_respawned`) and for `boss_stinger_hold_s`
## after `boss_phase_changed`, so it never talks over a boss phase stinger. There is no combat music
## ducking bus yet, so the sounds just sit at a low level instead.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const WorldSfx := preload("res://audio/sfx/world_sfx.gd")

const SOUND_REMNANT := &"remnant"
const SOUND_SALVAGE := &"salvage"
const SOUND_SECRET := &"secret"
const SOUND_CONTRABAND := &"contraband"
const SOUND_MARK := &"mark"
## Sound id -> recorded takes (`res://audio/sfx/ledger/`, #890).
const TAKE_IDS := {
	SOUND_REMNANT: &"sfx_ledger_remnant", SOUND_SALVAGE: &"sfx_ledger_salvage",
	SOUND_SECRET: &"sfx_ledger_secret", SOUND_CONTRABAND: &"sfx_ledger_contraband",
	SOUND_MARK: &"sfx_ledger_mark_complete",
}

## Emitted whenever a sound actually starts.
signal sound_played(sound_id: StringName, player: AudioStreamPlayer)

## Level (dB, SFX bus) per sound. Low by default: finding things should not get loud.
@export var remnant_db: float = -10.0
@export var salvage_db: float = -18.0
@export var secret_db: float = -8.0
@export var contraband_db: float = -8.0
@export var mark_db: float = -6.0
## Salvage pieces closer together than this are skipped (a chain of breaks must not stack).
@export_range(0.0, 1.0, 0.01) var salvage_min_gap_s: float = 0.15
## How long after a boss phase change nothing plays.
@export_range(0.0, 5.0, 0.1) var boss_stinger_hold_s: float = 2.5

var last_sound: StringName = &""
var play_counts: Dictionary = {}
var suppressed_count: int = 0
var death_screen_active: bool = false

var _players: Dictionary = {}
var _clock_s: float = 0.0
var _last_ticks_usec: int = 0
var _last_salvage_s: float = -100.0
var _boss_quiet_until_s: float = -100.0


func _ready() -> void:
	AudioBusesScript.ensure_loaded()
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	for id: StringName in TAKE_IDS:
		var player := AudioStreamPlayer.new()
		player.name = "Voice_%s" % String(id)
		player.bus = bus
		player.stream = WorldSfx.next(TAKE_IDS[id])
		add_child(player)
		_players[id] = player
		play_counts[id] = 0
	_last_ticks_usec = Time.get_ticks_usec()
	var events: Node = _events()
	if events == null:
		return
	events.ledger_item_found.connect(_on_item_found)
	events.ledger_mark_completed.connect(_on_mark_completed)
	events.player_died.connect(_on_player_died)
	events.player_respawned.connect(_on_player_respawned)
	events.boss_phase_changed.connect(_on_boss_phase_changed)


func _exit_tree() -> void:
	var events: Node = _events()
	if events == null:
		return
	for pair: Array in [
		[events.ledger_item_found, _on_item_found], [events.ledger_mark_completed, _on_mark_completed],
		[events.player_died, _on_player_died], [events.player_respawned, _on_player_respawned],
		[events.boss_phase_changed, _on_boss_phase_changed],
	]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	_clock_s += clampf(float(now - _last_ticks_usec) / 1_000_000.0, 0.0, 0.25)
	_last_ticks_usec = now


## Advances the clock by hand (headless tests).
func step(dt: float) -> void:
	_clock_s += maxf(dt, 0.0)


## The sound an item kind plays, or `&""` for an unknown kind.
static func sound_for_kind(kind: StringName) -> StringName:
	match kind:
		&"remnant", &"salvage", &"secret", &"contraband":
			return kind
		_:
			return &""


func get_player(sound_id: StringName) -> AudioStreamPlayer:
	return _players.get(sound_id) as AudioStreamPlayer


func get_stream(sound_id: StringName) -> AudioStream:
	var p: AudioStreamPlayer = get_player(sound_id)
	return p.stream if p != null else null


func _on_item_found(level_id: StringName, kind: StringName, _item_id: StringName) -> void:
	if level_id == &"":
		return
	var id: StringName = sound_for_kind(kind)
	if id == &"":
		return
	if id == SOUND_SALVAGE:
		if _clock_s - _last_salvage_s < salvage_min_gap_s:
			suppressed_count += 1
			return
		if _play(id):
			_last_salvage_s = _clock_s
		return
	_play(id)


func _on_mark_completed(level_id: StringName, _mark: StringName) -> void:
	if level_id == &"":
		return
	_play(SOUND_MARK)


func _on_player_died() -> void:
	death_screen_active = true


func _on_player_respawned() -> void:
	death_screen_active = false


func _on_boss_phase_changed(_phase: int) -> void:
	_boss_quiet_until_s = _clock_s + boss_stinger_hold_s


func _allowed() -> bool:
	if death_screen_active or _clock_s < _boss_quiet_until_s:
		suppressed_count += 1
		return false
	return true


func _play(id: StringName) -> bool:
	if not _allowed():
		return false
	var player: AudioStreamPlayer = _players.get(id) as AudioStreamPlayer
	if player == null:
		return false
	player.volume_db = _db_for(id)
	WorldSfx.play(player, TAKE_IDS[id])
	last_sound = id
	play_counts[id] = int(play_counts.get(id, 0)) + 1
	sound_played.emit(id, player)
	return true


func _db_for(id: StringName) -> float:
	match id:
		SOUND_REMNANT: return remnant_db
		SOUND_SALVAGE: return salvage_db
		SOUND_SECRET: return secret_db
		SOUND_CONTRABAND: return contraband_db
		_: return mark_db


func _events() -> Node:
	var tree := get_tree()
	return tree.root.get_node_or_null("Events") if tree != null else null
