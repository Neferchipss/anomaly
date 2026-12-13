extends AudioStreamPlayer3D
## A recorded ambience loop at a place in a level (#891): windmill, floodlights, conduits, turbine fins.
## Set `sound_id` and `follow_path` (the prop it sits on) in the level scene.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const Ambience := preload("res://audio/ambience/traversal_ambience.gd")

@export var sound_id: StringName = &""
@export var follow_path: NodePath


func _ready() -> void:
	bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_AMBIENCE)
	var target := get_node_or_null(follow_path) as Node3D
	if target != null:
		global_position = target.global_position
	var takes: Array = Ambience.load_takes(sound_id)
	if takes.is_empty():
		return
	(takes[0] as AudioStreamOggVorbis).loop = true
	stream = takes[0]
	pitch_scale = 1.0 + randf_range(-Ambience.PITCH_SPREAD, Ambience.PITCH_SPREAD)
	play()
