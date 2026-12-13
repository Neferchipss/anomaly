class_name LowHealthHeartbeat
extends Node
## Low-health heartbeat (#692): a recorded "lub-dub" (#886) on the `SFX` bus, one per warning pulse.
## `build_stream()` is the old synth, no longer played.
## `LowHealthWarning` calls `beat(strength)` once per pulse; the level does NOT follow
## `impact_feel_intensity` (that option only scales the screen pulse).

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const MoveSfx := preload("res://audio/sfx/move_sfx.gd")
const TAKE_ID := &"sfx_player_heartbeat_low_health"
const SAMPLE_RATE := 22050
const LENGTH_S := 0.45

static var _stream: AudioStreamWAV

var play_count: int = 0
var last_volume_db: float = 0.0
var resolved_bus: StringName = &"SFX"

var _player: AudioStreamPlayer


static func build_stream() -> AudioStreamWAV:
	if _stream != null:
		return _stream
	var n: int = int(LENGTH_S * SAMPLE_RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var s: float = _thump(t, 0.0, 58.0, 1.0) + _thump(t, 0.17, 48.0, 0.7)
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 0.85 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	_stream = wav
	return wav


static func _thump(t: float, start: float, hz: float, gain: float) -> float:
	var u: float = t - start
	if u < 0.0:
		return 0.0
	var env: float = (1.0 - exp(-u * 400.0)) * exp(-u * 24.0)
	return sin(TAU * hz * u) * env * gain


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
