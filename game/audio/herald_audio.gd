class_name HeraldAudio
extends Node
## The Herald's voice (#474): a positional presence loop (piston stilts + loudspeaker hum) from spawn
## to death, an electric snap per cable attach, a slack fizz per cable removed (a Rage Burst snap
## reuses the attach snap pitched down), a rising feedback howl lasting the blast tell, the horn
## blast and a blown-speaker shriek when the crown breaks. A child of `herald.tscn`: it only listens
## to the Herald's signals and never changes it. Sounds are baked WAVs
## (written by `audio/sfx/herald/bake.gd`), preloaded: nothing is synthesized in game.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
## Cue -> baked WAV: the one place to point at other files (the ElevenLabs pass, #732, swaps them here).
const STREAMS: Dictionary = {
	&"presence": preload("res://audio/sfx/herald/presence.wav"),
	&"attach": preload("res://audio/sfx/herald/attach.wav"),
	&"removed": preload("res://audio/sfx/herald/removed.wav"),
	&"tell": preload("res://audio/sfx/herald/tell.wav"),
	&"blast": preload("res://audio/sfx/herald/blast.wav"),
	&"crown": preload("res://audio/sfx/herald/crown.wav"),
}
## A WAV stores no loop settings: these cues repeat seamlessly and are set to loop in code.
const LOOPS: Array[StringName] = [&"presence"]

const BODY_LOCAL := Vector3(0.0, 2.0, 0.0)
const HORN_LOCAL := Vector3(0.0, 3.4, 0.0)
const PANNING_STRENGTH := 1.25
const BURST_PITCH := 0.7

## Emitted when any cue (or the loop) starts. `cue` is a synth cue name.
signal sound_played(cue: StringName, player: AudioStreamPlayer3D)

var _herald: Node3D
var _players: Dictionary = {}
var _pitch: float = 1.0
var _stopped: bool = false


func _ready() -> void:
	_herald = get_parent() as Node3D
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var spread: float = Tune.data.herald_audio_pitch_spread
	_pitch = 1.0 + rng.randf_range(-spread, spread)
	_make(&"presence", BODY_LOCAL, Tune.data.herald_audio_presence_db)
	_make(&"attach", HORN_LOCAL, Tune.data.herald_audio_cable_db, 3)
	_make(&"removed", HORN_LOCAL, Tune.data.herald_audio_cable_db, 3)
	_make(&"tell", HORN_LOCAL, Tune.data.herald_audio_tell_db)
	_make(&"blast", HORN_LOCAL, Tune.data.herald_audio_blast_db)
	_make(&"crown", HORN_LOCAL, Tune.data.herald_audio_crown_db)
	if _herald != null:
		_herald.connect(&"cable_attached", _on_cable_attached)
		_herald.connect(&"cable_removed", _on_cable_removed)
		_herald.connect(&"crown_broken", _on_crown_broken)
		_herald.connect(&"blast_tell_started", _on_blast_tell_started)
		_herald.connect(&"blast_fired", _on_blast_fired)
		_herald.connect(&"died", _on_died)
		if bool(_herald.get(&"is_dead")) or bool(_herald.call(&"is_rejected_duplicate")):
			_stopped = true
	if not _stopped:
		_start(&"presence")


func _exit_tree() -> void:
	_stop_all()


func is_presence_playing() -> bool:
	return get_player(&"presence").playing


func get_player(cue: StringName) -> AudioStreamPlayer3D:
	return _players.get(cue)


func _on_cable_attached(_ally: Node) -> void:
	_start(&"attach")


func _on_cable_removed(_ally: Node, reason: StringName) -> void:
	if reason == &"burst":
		_start(&"attach", BURST_PITCH)
	else:
		_start(&"removed")


func _on_crown_broken() -> void:
	get_player(&"tell").stop() # the horns are blown: no blast howl, just the shriek
	_start(&"crown")


func _on_blast_tell_started(duration_s: float) -> void:
	var length: float = _stream_for(&"tell").get_length()
	_start(&"tell", length / maxf(duration_s, 0.05))


func _on_blast_fired(_hit_target: bool) -> void:
	get_player(&"tell").stop()
	_start(&"blast")


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	_stop_all()


func _start(cue: StringName, pitch_mult: float = 1.0) -> void:
	if _stopped:
		return
	var player: AudioStreamPlayer3D = get_player(cue)
	# the tell's pitch is what stretches it over the tell, so it takes no per-Herald spread
	player.pitch_scale = pitch_mult if cue == &"tell" else _pitch * pitch_mult
	player.play()
	sound_played.emit(cue, player)


func _stop_all() -> void:
	_stopped = true
	for player: AudioStreamPlayer3D in _players.values():
		if player.playing:
			player.stop()


## The baked stream for `cue`, with its loop mode set (shared, so set once).
static func _stream_for(cue: StringName) -> AudioStreamWAV:
	var wav: AudioStreamWAV = STREAMS[cue]
	if cue in LOOPS and wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2
	return wav


func _make(cue: StringName, local_pos: Vector3, volume_db: float, polyphony: int = 1) -> void:
	var player := AudioStreamPlayer3D.new()
	player.name = String(cue).capitalize()
	player.stream = _stream_for(cue)
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	player.volume_db = volume_db
	player.max_db = volume_db # up close, 3D gain would push past the cue's own level
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.panning_strength = PANNING_STRENGTH
	player.unit_size = Tune.data.herald_audio_unit_size_m
	player.max_distance = Tune.data.herald_audio_max_distance_m
	player.max_polyphony = polyphony
	player.position = local_pos
	add_child(player)
	_players[cue] = player
