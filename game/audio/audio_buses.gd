class_name AudioBuses
extends RefCounted
## Named audio bus helpers for `lane:feel` (`Master` -> `Music`, `SFX`, `UI`).
## Ensures the project's named buses exist on `AudioServer` even before `project.godot`
## (`lane:core`) points `audio/buses/default_bus_layout` at `res://audio/bus_layout.tres`.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"

const REQUIRED_BUSES: Array[StringName] = [BUS_MUSIC, BUS_SFX, BUS_UI]


static func ensure_buses() -> void:
	for bus_name: StringName in REQUIRED_BUSES:
		if find_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, String(bus_name))
			AudioServer.set_bus_send(idx, String(BUS_MASTER))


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
