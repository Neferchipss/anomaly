extends Node
## The sound of Rage (#1172). Child of `Player`. From `Events.rage_activated` to `rage_ended` it
## repeats the low-health "lub-dub" (`LowHealthHeartbeat.build_stream()`), louder and faster; on
## `Events.rage_ending` the beat doubles in speed and rises in pitch. Stops on death too.
## Numbers are `Tune.data.rage_audio_*`.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const HeartbeatScript := preload("res://audio/player/low_health_heartbeat.gd")

## Beats started since this node was created.
var beat_count: int = 0

var _beating: bool = false
var _warning: bool = false
var _until_next_s: float = 0.0
var _voice: AudioStreamPlayer


## Built in `_init` so it works the moment it is created.
func _init() -> void:
	_voice = AudioStreamPlayer.new()
	_voice.stream = HeartbeatScript.build_stream()
	_voice.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	add_child(_voice)


func _ready() -> void:
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ending.connect(_on_rage_ending)
	Events.rage_ended.connect(_stop)
	Events.player_died.connect(_stop)


func _physics_process(delta: float) -> void:
	step(delta)


## Advances the beat by `delta` seconds.
func step(delta: float) -> void:
	if not _beating:
		return
	_until_next_s -= delta
	# summed deltas can stop a hair above zero
	if _until_next_s <= 0.0001:
		_beat()


func is_beating() -> bool:
	return _beating


func is_warning() -> bool:
	return _warning


func get_voice() -> AudioStreamPlayer:
	return _voice


func _beat() -> void:
	var interval: float = Tune.data.rage_audio_beat_interval_s
	_until_next_s = interval * 0.5 if _warning else interval
	_voice.volume_db = Tune.data.rage_audio_db
	_voice.pitch_scale = Tune.data.rage_audio_warning_pitch if _warning else 1.0
	if _voice.is_inside_tree():
		_voice.play()
	beat_count += 1


func _on_rage_activated() -> void:
	_beating = true
	_warning = false
	_beat()


## Beats at once, so the change is heard exactly when the warning goes out.
func _on_rage_ending() -> void:
	if not _beating:
		return
	_warning = true
	_beat()


func _stop() -> void:
	_beating = false
	_warning = false
	_voice.stop()
