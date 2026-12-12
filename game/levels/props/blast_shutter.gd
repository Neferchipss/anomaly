class_name BlastShutter
extends "res://levels/arena/arena_door.gd"
## Reusable 2.4 m wide corrugated steel arena exit shutter (D-003 §3, §4.3, §5).
## Extends `ArenaDoor` so `Arena` discovers and controls it automatically without duplicating
## Arena logic, and also listens directly to `Events.arena_cleared` so standalone exit shutters
## open upward over `Tune.data.blast_shutter_open_time_s` with a hydraulic hiss on the `SFX` bus.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PropSfxSynthScript := preload("res://levels/props/arena_prop_sfx_synth.gd")
const PropWeld := preload("res://levels/props/prop_weld.gd")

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

## When true the frame is the base08 kit gate arch (`b08_gate_arch_frame`, with `b08_gate_arch_hall` as the
## housing behind it) instead of the modelled steel frame. For Levels 4 and 5, whose arenas are built from the kit.
## Visual only: the collision, slab and opening are the same either way.
@export var frame_kit: bool = false

const KIT_FRAME_PATH := "res://art/env/kit_base08/b08_gate_arch_frame.glb"
const KIT_HALL_PATH := "res://art/env/kit_base08/b08_gate_arch_hall.glb"
const KIT_TRIM_PATH := "res://art/env/kit_base08/b08_trim.tres"
## The kit arch runs along its Z (8.9 m between outer legs, 1.9 m deep, 6.4 m tall). Turned a quarter turn and
## scaled so the inner opening is the 2.4 m x 2.8 m doorway.
const KIT_FRAME_SCALE := Vector3(0.39, 0.72, 0.39)

var _hiss_play_count: int = 0

@onready var _hiss_audio: AudioStreamPlayer3D = %HissAudio
@onready var _open_dust_puff: CPUParticles3D = %OpenDustPuff


func _init() -> void:
	start_locked = true
	open_offset = Vector3(0.0, 2.85, 0.0)


func _ready() -> void:
	_attach_model()
	PropWeld.weld(get_node_or_null("Model/shutter_frame") as MeshInstance3D, 0.25)
	PropWeld.weld(get_node_or_null("Slab/shutter_slab/shutter_slab_body") as MeshInstance3D, 0.27)
	if frame_kit:
		_use_kit_frame()
	_setup_hiss_audio()
	super._ready()
	if listen_to_arena_events and not Events.arena_cleared.is_connected(_on_events_arena_cleared):
		Events.arena_cleared.connect(_on_events_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_cleared.is_connected(_on_events_arena_cleared):
		Events.arena_cleared.disconnect(_on_events_arena_cleared)


## The modelled glb holds the static frame and the slab; the slab part rides on the `Slab` body.
func _attach_model() -> void:
	var slab_part: Node = get_node_or_null("Model/shutter_slab")
	var slab_body: Node = get_node_or_null("Slab")
	if slab_part != null and slab_body != null:
		slab_part.reparent(slab_body, false)


func _use_kit_frame() -> void:
	var model_frame: Node3D = get_node_or_null("Model/shutter_frame") as Node3D
	if model_frame == null:
		return
	model_frame.visible = false
	var trim: Material = load(KIT_TRIM_PATH) as Material
	var housing: Node3D = _instantiate_kit(KIT_HALL_PATH, trim)
	if housing != null:
		housing.name = "KitHall"
		housing.position = Vector3(0.0, 0.0, 0.0)
		housing.rotation_degrees.y = 90.0
		housing.scale = KIT_FRAME_SCALE
		add_child(housing)
	var arch: Node3D = _instantiate_kit(KIT_FRAME_PATH, trim)
	if arch != null:
		arch.name = "KitFrame"
		arch.rotation_degrees.y = 90.0
		arch.scale = KIT_FRAME_SCALE
		add_child(arch)


func _instantiate_kit(path: String, trim: Material) -> Node3D:
	var inst: Node = null
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			inst = packed.instantiate()
	if inst == null:
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			return null
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_buffer(bytes, path.get_base_dir(), state) != OK:
			return null
		inst = doc.generate_scene(state)
	var root := inst as Node3D
	if root != null and trim != null:
		_override_material(root, trim)
	return root


func _override_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c: Node in node.get_children():
		_override_material(c, mat)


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
	# A shutter with no arena of its own must not open for someone else's clear.
	if target_id != &"" and cleared_id == target_id:
		unlock()
