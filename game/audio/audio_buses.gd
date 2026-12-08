class_name AudioBuses
extends RefCounted
## Ensures Anomaly's named audio buses (`Master`, `music`, `sfx`, `ui` per `swarm/lanes/feel.md`)
## exist on `AudioServer` so every audio controller routes cleanly even before a project-wide
## bus layout is added in `project.godot`.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"music"
const BUS_SFX := &"sfx"
const BUS_UI := &"ui"

const REQUIRED_CHILD_BUSES: Array[StringName] = [
	BUS_MUSIC,
	BUS_SFX,
	BUS_UI,
]


## Ensures `music`, `sfx`, and `ui` buses exist on `AudioServer`, routed to `Master`.
## Matches existing buses case-insensitively so it never duplicates a pre-configured bus layout.
static func ensure_buses() -> void:
	for bus_name: StringName in REQUIRED_CHILD_BUSES:
		if _find_bus_index_ci(bus_name) != -1:
			continue
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, String(bus_name))
		AudioServer.set_bus_send(idx, String(BUS_MASTER))


## Resolves the exact registered bus name matching `preferred` (case-insensitively),
## creating Anomaly's required buses first if absent.
static func resolve_bus(preferred: StringName) -> StringName:
	ensure_buses()
	var idx: int = _find_bus_index_ci(preferred)
	if idx != -1:
		return StringName(AudioServer.get_bus_name(idx))
	return BUS_MASTER


static func _find_bus_index_ci(target: StringName) -> int:
	var exact: int = AudioServer.get_bus_index(target)
	if exact != -1:
		return exact
	var lowered: String = String(target).to_lower()
	for i: int in AudioServer.bus_count:
		if AudioServer.get_bus_name(i).to_lower() == lowered:
			return i
	return -1
