extends Node
## The Rage ending warning. Child of `Player`. DESIGN → Decided 2026-12-11, "Rage audio": no stinger
## and no heartbeat; the "2 s left" warning replays the existing Rage cue
## (`audio/sfx/combat/sfx_combat_hit_weakpoint_rage_01.ogg`) once, pitched down. No new or synthesised audio.
## `Events.rage_ending` (sent `Tune.data.rage_end_warning_s` before the end) plays it; `rage_ended`
## and a death cut it off. Volume and pitch are `Tune.data.rage_audio_db` / `rage_audio_warning_pitch`.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
## The existing Rage cue, reused (no new file).
const WARNING_STREAM: AudioStream = preload("res://audio/sfx/combat/sfx_combat_hit_weakpoint_rage_01.ogg")

## Warnings played since this node was created.
var play_count: int = 0

var _voice: AudioStreamPlayer


## Built in `_init` so it works the moment it is created.
func _init() -> void:
	_voice = AudioStreamPlayer.new()
	_voice.name = "WarningVoice"
	_voice.stream = WARNING_STREAM
	_voice.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	add_child(_voice)


func _ready() -> void:
	Events.rage_ending.connect(_on_rage_ending)
	Events.rage_ended.connect(_stop)
	Events.player_died.connect(_stop)


func _exit_tree() -> void:
	if Events.rage_ending.is_connected(_on_rage_ending):
		Events.rage_ending.disconnect(_on_rage_ending)
	if Events.rage_ended.is_connected(_stop):
		Events.rage_ended.disconnect(_stop)
	if Events.player_died.is_connected(_stop):
		Events.player_died.disconnect(_stop)


func get_voice() -> AudioStreamPlayer:
	return _voice


func _on_rage_ending() -> void:
	_voice.volume_db = Tune.data.rage_audio_db
	_voice.pitch_scale = Tune.data.rage_audio_warning_pitch
	if _voice.is_inside_tree():
		_voice.play()
	play_count += 1


func _stop() -> void:
	_voice.stop()
