class_name SkillSfx
extends Node
## Plays the four skill-tree sounds (#525) on the `UI` bus: `play_buy()`, `play_refund()`,
## `play_point_earned()`, `play_denied()`. Wiring to the Upgrades screen is the UI task's job.
##
## Streams are the recorded takes `audio/sfx/ui/sfx_ui_skill_<id>_NN.ogg` (#889); a purchase is the
## weld, `sfx_ui_weld_NN.ogg` (#2066).

const AudioBusesScript := preload("res://audio/audio_buses.gd")

const SOUND_BUY := &"buy"
const SOUND_REFUND := &"refund"
const SOUND_POINT_EARNED := &"point_earned"
const SOUND_DENIED := &"denied"
const SOUND_IDS: Array[StringName] = [SOUND_BUY, SOUND_REFUND, SOUND_POINT_EARNED, SOUND_DENIED]

## Emitted whenever a sound starts, with the sound id and the player that carries it.
signal sound_played(sound_id: StringName, player: AudioStreamPlayer)

@export var volume_db: float = 0.0

var last_sound: StringName = &""
var play_counts: Dictionary = {}

var _streams: Dictionary = {}
var _players: Dictionary = {}


func _ready() -> void:
	AudioBusesScript.ensure_loaded()
	for sound_id: StringName in SOUND_IDS:
		_streams[sound_id] = _load_stream(sound_id)
		var player := AudioStreamPlayer.new()
		player.name = "Voice_%s" % String(sound_id)
		player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_UI)
		player.stream = _streams[sound_id]
		player.volume_db = volume_db
		add_child(player)
		_players[sound_id] = player
		play_counts[sound_id] = 0


func play_buy() -> void:
	_play(SOUND_BUY)


func play_refund() -> void:
	_play(SOUND_REFUND)


func play_point_earned() -> void:
	_play(SOUND_POINT_EARNED)


func play_denied() -> void:
	_play(SOUND_DENIED)


## The stream for a sound id (for tests and the proof); null before `_ready`.
func get_stream(sound_id: StringName) -> AudioStream:
	return _streams.get(sound_id) as AudioStream


func get_player(sound_id: StringName) -> AudioStreamPlayer:
	return _players.get(sound_id) as AudioStreamPlayer


func _play(sound_id: StringName) -> void:
	var player: AudioStreamPlayer = _players.get(sound_id) as AudioStreamPlayer
	if player == null:
		return
	var take_id: StringName = _take_id(sound_id)
	if sound_id == SOUND_BUY:
		UiSfx.hold_weld()
	var takes: Array = UiSfx.load_takes(take_id)
	if not takes.is_empty():
		player.stream = takes[0]
		player.volume_db = volume_db + UiSfx.VOLUME_DB[take_id]
		player.pitch_scale = 1.0 + randf_range(-0.03, 0.03)
	player.play()
	last_sound = sound_id
	play_counts[sound_id] = int(play_counts.get(sound_id, 0)) + 1
	sound_played.emit(sound_id, player)


static func _take_id(sound_id: StringName) -> StringName:
	return &"weld" if sound_id == SOUND_BUY else StringName("skill_%s" % sound_id)


static func _load_stream(sound_id: StringName) -> AudioStream:
	var takes: Array = UiSfx.load_takes(_take_id(sound_id))
	return takes[0] if not takes.is_empty() else null
