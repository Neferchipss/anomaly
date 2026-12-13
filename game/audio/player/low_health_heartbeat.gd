class_name LowHealthHeartbeat
extends Node
## Low-health heartbeat (#692): a recorded "lub-dub" (#886) on the `SFX` bus, one per warning pulse.
## `LowHealthWarning` calls `beat(strength)` once per pulse; the level does NOT follow
## `impact_feel_intensity` (that option only scales the screen pulse).

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const MoveSfx := preload("res://audio/sfx/move_sfx.gd")
const TAKE_ID := &"sfx_player_heartbeat_low_health"
var play_count: int = 0
var last_volume_db: float = 0.0
var resolved_bus: StringName = &"SFX"

var _player: AudioStreamPlayer


func _init() -> void:
	resolved_bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_player = AudioStreamPlayer.new()
	_player.stream = MoveSfx.next(TAKE_ID)
	_player.bus = resolved_bus
	add_child(_player)


## Plays one heartbeat. `strength` 0..1 only fades it in/out with the warning; at 1 it sits at 0 dB
## on the SFX bus.
func beat(strength: float = 1.0) -> void:
	last_volume_db = linear_to_db(clampf(strength, 0.001, 1.0))
	_player.volume_db = last_volume_db
	MoveSfx.play(_player, TAKE_ID)
	play_count += 1


func get_player() -> AudioStreamPlayer:
	return _player


func stop() -> void:
	if _player != null:
		_player.stop()
