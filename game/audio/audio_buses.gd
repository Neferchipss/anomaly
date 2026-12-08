class_name AudioBuses
extends RefCounted
## Ensures Anomaly's named audio bus layout (`Master`, `Music`, `SFX`, `UI`) is active.
## Respects an existing bus layout on `main` if `Music` and `SFX` are already present;
## otherwise loads `res://audio/default_bus_layout.tres` with SFX compression and limiting.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"
const LAYOUT_PATH := "res://audio/default_bus_layout.tres"


## Loads `res://audio/default_bus_layout.tres` when the active `AudioServer` does not yet
## expose `Music` and `SFX` buses. Safe to call repeatedly across scene transitions and tests.
static func ensure_loaded() -> bool:
	if AudioServer.get_bus_index(BUS_SFX) != -1 and AudioServer.get_bus_index(BUS_MUSIC) != -1:
		return true
	var layout: AudioBusLayout = ResourceLoader.load(LAYOUT_PATH) as AudioBusLayout
	if layout != null:
		AudioServer.set_bus_layout(layout)
	if AudioServer.get_bus_index(BUS_SFX) == -1:
		_ensure_bus_fallback(BUS_MUSIC)
		var sfx_idx: int = _ensure_bus_fallback(BUS_SFX)
		var comp := AudioEffectCompressor.new()
		comp.threshold = -6.0
		comp.ratio = 3.0
		comp.attack_us = 2000.0
		comp.release_ms = 60.0
		AudioServer.add_bus_effect(sfx_idx, comp)
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		lim.threshold_db = -2.0
		lim.soft_clip_db = 1.5
		AudioServer.add_bus_effect(sfx_idx, lim)
		_ensure_bus_fallback(BUS_UI)
	return AudioServer.get_bus_index(BUS_SFX) != -1


## Returns true when `bus_name` exists and has an enabled `AudioEffectLimiter`.
static func bus_has_limiter(bus_name: StringName) -> bool:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return false
	for i: int in range(AudioServer.get_bus_effect_count(idx)):
		if not AudioServer.is_bus_effect_enabled(idx, i):
			continue
		if AudioServer.get_bus_effect(idx, i) is AudioEffectLimiter:
			return true
	return false


static func _ensure_bus_fallback(bus_name: StringName) -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx != -1:
		return idx
	idx = AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, BUS_MASTER)
	return idx
