class_name BlastShutter
extends "res://levels/arena/arena_door.gd"
## Reusable 2.4 m wide corrugated steel arena exit shutter (D-003 §3, §4.3, §5).
## Extends `ArenaDoor` so `Arena` discovers and controls it automatically without duplicating
## Arena logic, and also listens directly to `Events.arena_cleared` so standalone exit shutters
## open upward over `Tune.data.blast_shutter_open_time_s` with a hydraulic hiss on the `SFX` bus.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PropSfxSynthScript := preload("res://levels/props/arena_prop_sfx_synth.gd")

signal hiss_played()

## Clear opening width in metres (2.4 m per art bible & D-003 §4.3).
const CLEAR_WIDTH_M: float = 2.4
## Clear opening height in metres.
const CLEAR_HEIGHT_M: float = 2.8

## Optional arena identifier to match against `Events.arena_cleared`.
## When empty, auto-resolves from an ancestor `Arena` (`resolved_arena_id()`); if no ancestor
## `Arena` exists, reacts to any `Events.arena_cleared` event.
@export var arena_id: StringName = &""
## When true, listens to `Events.arena_cleared` in addition to direct `ArenaDoor` calls.
@export var listen_to_arena_events: bool = true

var _hiss_play_count: int = 0

@onready var _hiss_audio: AudioStreamPlayer3D = %HissAudio
@onready var _open_dust_puff: CPUParticles3D = %OpenDustPuff


func _init() -> void:
	start_locked = true
	open_offset = Vector3(0.0, 2.85, 0.0)


func _ready() -> void:
	_setup_hiss_audio()
	super._ready()
	if listen_to_arena_events and not Events.arena_cleared.is_connected(_on_events_arena_cleared):
		Events.arena_cleared.connect(_on_events_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_cleared.is_connected(_on_events_arena_cleared):
		Events.arena_cleared.disconnect(_on_events_arena_cleared)


## Resolves which `arena_id` this shutter reacts to on `Events.arena_cleared`.
func resolved_arena_id() -> StringName:
	if arena_id != &"":
		return arena_id
	var cur: Node = get_parent()
	while cur != null:
		if cur.has_method(&"resolved_arena_id"):
			return cur.call(&"resolved_arena_id") as StringName
		cur = cur.get_parent()
	return &""


func get_hiss_play_count() -> int:
	return _hiss_play_count


func get_hiss_audio_bus() -> StringName:
	return _hiss_audio.bus if _hiss_audio != null else &""


func get_hiss_stream() -> AudioStream:
	return _hiss_audio.stream if _hiss_audio != null else null


func _get_open_duration() -> float:
	return maxf(Tune.data.blast_shutter_open_time_s, 0.05)


func _on_unlock_started() -> void:
	_play_hiss()
	_emit_open_dust()


func _setup_hiss_audio() -> void:
	if _hiss_audio == null:
		return
	_hiss_audio.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_hiss_audio.stream = PropSfxSynthScript.get_shutter_hiss_stream()
	_hiss_audio.volume_db = Tune.data.blast_shutter_hiss_volume_db


func _play_hiss() -> void:
	if _hiss_audio == null:
		return
	if _hiss_audio.stream == null:
		_setup_hiss_audio()
	_hiss_audio.volume_db = Tune.data.blast_shutter_hiss_volume_db
	_hiss_audio.play()
	_hiss_play_count += 1
	hiss_played.emit()


func _emit_open_dust() -> void:
	if _open_dust_puff == null:
		return
	_open_dust_puff.emitting = false
	_open_dust_puff.restart()
	_open_dust_puff.emitting = true


func _on_events_arena_cleared(cleared_id: StringName) -> void:
	if not listen_to_arena_events:
		return
	var target_id: StringName = resolved_arena_id()
	if target_id == &"" or cleared_id == target_id:
		unlock()
