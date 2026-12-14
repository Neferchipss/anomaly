class_name AudioBuses
extends RefCounted
## Named audio bus helpers for `lane:feel` (`Master` -> `Music`, `SFX`, `UI`).
## Loads `res://audio/bus_layout.tres` (which includes Master safety limiting and SFX glue
## compression + limiting) when the active `AudioServer` does not yet expose `Music` and `SFX`,
## and ensures required named buses and SFX anti-clipping dynamics exist even before
## `project.godot` (`lane:core`) points `audio/buses/default_bus_layout` at it.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"
## Traversal ambience (#328). Sends to `SFX`, so the effects volume covers it.
const BUS_AMBIENCE := &"Ambience"
const REQUIRED_BUSES: Array[StringName] = [BUS_MUSIC, BUS_SFX, BUS_UI]
const MASTER_CEILING_DB := -2.5
## Traversal ambience sits this far up, so a quiet connector is near the menus' loudness (#2118).
const AMBIENCE_DB := 8.0
const LAYOUT_PATH := "res://audio/bus_layout.tres"
const DUCK_NAME := "Duck"


## Loads `res://audio/bus_layout.tres` when `AudioServer` does not yet expose `Music` and `SFX`,
## ensures `Music`/`SFX`/`UI` exist, and guarantees SFX anti-clipping dynamics are active.
## Safe to call repeatedly across scene transitions and tests.
static func ensure_loaded() -> bool:
	if find_bus_index(BUS_SFX) == -1 or find_bus_index(BUS_MUSIC) == -1:
		var layout: AudioBusLayout = ResourceLoader.load(LAYOUT_PATH) as AudioBusLayout
		if layout != null:
			AudioServer.set_bus_layout(layout)

	for bus_name: StringName in REQUIRED_BUSES:
		_ensure_bus_fallback(bus_name)

	_ensure_master_limiter()
	_ensure_sfx_dynamics()
	if find_bus_index(BUS_AMBIENCE) == -1:
		var ambience: int = _ensure_bus_fallback(BUS_AMBIENCE)
		AudioServer.set_bus_send(ambience, BUS_SFX)
		AudioServer.set_bus_volume_db(ambience, AMBIENCE_DB)
	return find_bus_index(BUS_SFX) != -1


## Alias matching `CombatMusic` (#244): guarantees named buses and layout dynamics are active.
static func ensure_buses() -> void:
	ensure_loaded()


## Case-insensitive lookup so both `"Music"` and `"music"` match any configured layout.
static func find_bus_index(bus_name: StringName) -> int:
	var exact: int = AudioServer.get_bus_index(String(bus_name))
	if exact != -1:
		return exact
	var target_lower: String = String(bus_name).to_lower()
	for i: int in range(AudioServer.bus_count):
		if AudioServer.get_bus_name(i).to_lower() == target_lower:
			return i
	return -1


static func resolve_bus_name(preferred: StringName) -> StringName:
	ensure_buses()
	var idx: int = find_bus_index(preferred)
	if idx != -1:
		return StringName(AudioServer.get_bus_name(idx))
	return BUS_MASTER


## The `Music` bus's own gain for short ducks (0 dB at rest); the bus volume belongs to Options.
static func music_duck() -> AudioEffectAmplify:
	var idx: int = find_bus_index(BUS_MUSIC)
	if idx == -1:
		return null
	for i: int in range(AudioServer.get_bus_effect_count(idx)):
		var found := AudioServer.get_bus_effect(idx, i) as AudioEffectAmplify
		if found != null and found.resource_name == DUCK_NAME:
			return found
	var duck := AudioEffectAmplify.new()
	duck.resource_name = DUCK_NAME
	AudioServer.add_bus_effect(idx, duck)
	return duck


## Returns true when `bus_name` exists and has an enabled `AudioEffectLimiter`.
static func bus_has_limiter(bus_name: StringName) -> bool:
	var idx: int = find_bus_index(bus_name)
	if idx == -1:
		return false
	for i: int in range(AudioServer.get_bus_effect_count(idx)):
		if not AudioServer.is_bus_effect_enabled(idx, i):
			continue
		if AudioServer.get_bus_effect(idx, i) is AudioEffectLimiter \
				or AudioServer.get_bus_effect(idx, i) is AudioEffectHardLimiter:
			return true
	return false


static func _ensure_bus_fallback(bus_name: StringName) -> int:
	var idx: int = find_bus_index(bus_name)
	if idx != -1:
		return idx
	idx = AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, String(bus_name))
	AudioServer.set_bus_send(idx, String(BUS_MASTER))
	return idx


static func _ensure_master_limiter() -> void:
	if bus_has_limiter(BUS_MASTER):
		return
	var master_idx: int = find_bus_index(BUS_MASTER)
	if master_idx == -1:
		return
	var lim := AudioEffectHardLimiter.new()
	# #2118: true peak stays under -1 dBFS
	lim.ceiling_db = MASTER_CEILING_DB
	AudioServer.add_bus_effect(master_idx, lim)


static func _ensure_sfx_dynamics() -> void:
	var sfx_idx: int = find_bus_index(BUS_SFX)
	if sfx_idx == -1:
		return
	var has_comp: bool = false
	var has_lim: bool = false
	for i: int in range(AudioServer.get_bus_effect_count(sfx_idx)):
		if not AudioServer.is_bus_effect_enabled(sfx_idx, i):
			continue
		var fx: AudioEffect = AudioServer.get_bus_effect(sfx_idx, i)
		if fx is AudioEffectCompressor:
			has_comp = true
		elif fx is AudioEffectLimiter:
			has_lim = true
	if not has_comp:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -6.0
		comp.ratio = 3.0
		comp.attack_us = 2000.0
		comp.release_ms = 60.0
		AudioServer.add_bus_effect(sfx_idx, comp)
	if not has_lim:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		lim.threshold_db = -2.0
		lim.soft_clip_db = 1.5
		AudioServer.add_bus_effect(sfx_idx, lim)
