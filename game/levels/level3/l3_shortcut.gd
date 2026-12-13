class_name L3Shortcut
extends Node3D
## One of Level 3's side tasks (#1516): a locked grapple line back up into the arena before. A `SecretPadlock`
## (its `pocket` is this node) on a detour shoots open the lock; the way back lights once the arena is also won
## (a locked arena has no way out). Locked: the hook is dark and `Locked` shows black-and-bone chevrons.
## Open: the hook is live, `Open` shows warm white, and the shutter hiss plays at the hook.

signal opened()

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PropSfxSynthScript := preload("res://levels/props/arena_prop_sfx_synth.gd")

## The arena this way back leads out of.
@export var arena_id: StringName = &""

var is_open: bool = false

var _shot: bool = false
var _cleared: bool = false

@onready var _hook: GrapplePoint = $Hook
@onready var _locked: Node3D = $Locked
@onready var _open_marks: Node3D = $Open
@onready var _padlock: Node3D = $Padlock


func _ready() -> void:
	Events.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)


## What the padlock calls. Safe to call twice.
func open() -> void:
	if _shot:
		return
	_shot = true
	# it hangs on the post, so it drops off (deferred: the shot is still being handled)
	_padlock.queue_free()
	_refresh()


func _on_arena_cleared(cleared_id: StringName) -> void:
	if cleared_id != arena_id:
		return
	_cleared = true
	_refresh()


func _refresh() -> void:
	if is_open or not (_shot and _cleared):
		return
	is_open = true
	_hook.enabled = true
	_locked.visible = false
	_open_marks.visible = true
	_play_hiss()
	opened.emit()


func _play_hiss() -> void:
	var audio := AudioStreamPlayer3D.new()
	audio.stream = PropSfxSynthScript.get_shutter_hiss_stream()
	audio.volume_db = Tune.data.blast_shutter_hiss_volume_db
	audio.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_hook.add_child(audio)
	audio.play()
