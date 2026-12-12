class_name HeraldAudio
extends Node
## The Herald's voice (#474): a positional presence loop (piston stilts + loudspeaker hum) from spawn
## to death, an electric snap per cable attach, a slack fizz per cable removed (a Rage Burst snap
## reuses the attach snap pitched down), a rising feedback howl lasting the blast tell, the horn
## blast and a blown-speaker shriek when the crown breaks. A child of `herald.tscn`: it only listens
## to the Herald's signals and never changes it. A speaker crackle and ping plays when it is shot.
## Every sound is a recorded ElevenLabs take (#876): a random take, never the same twice in a row, pitch within +-3%
## (the per-Herald spread is on top). Nothing is synthesized in game.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
## Cue -> recorded sound id (`res://audio/sfx/enemies/<id>_NN.ogg`)
const SOUND_IDS: Dictionary = {
	&"presence": &"sfx_enemy_herald_presence_loop",
	&"attach": &"sfx_enemy_herald_cable_attach",
	&"removed": &"sfx_enemy_herald_cable_removed",
	&"tell": &"sfx_enemy_herald_blast_tell",
	&"blast": &"sfx_enemy_herald_blast",
	&"crown": &"sfx_enemy_herald_crown_break",
	&"pain": &"sfx_enemy_herald_pain",
}
## These cues repeat seamlessly: their streams are set to loop when loaded.
const LOOPS: Array[StringName] = [&"presence"]
const PAIN_DB := -2.0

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
var _crown_played: bool = false
var _takes := TakesScript.new()
var _streams: Dictionary = {} # cue -> Array[AudioStream]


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
	_make(&"pain", HORN_LOCAL, PAIN_DB)
	if _herald != null:
		_herald.connect(&"cable_attached", _on_cable_attached)
		_herald.connect(&"cable_removed", _on_cable_removed)
		_herald.connect(&"crown_broken", _on_crown_broken)
		_herald.connect(&"blast_tell_started", _on_blast_tell_started)
		_herald.connect(&"blast_fired", _on_blast_fired)
		_herald.connect(&"died", _on_died)
		_herald.connect(&"damaged", _on_damaged)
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
	_crown_played = true
	_start(&"crown")


func _on_blast_tell_started(duration_s: float) -> void:
	_start(&"tell", 1.0, duration_s)


func _on_blast_fired(_hit_target: bool) -> void:
	get_player(&"tell").stop()
	_start(&"blast")


## Speaker crackle and ping; not while one is still sounding, not once it is dying (`died` follows).
func _on_damaged(_amount: float, _source: Node, _is_weakpoint: bool) -> void:
	if _stopped or bool(_herald.get(&"is_dead")) or float(_herald.get(&"health")) <= 0.0 or get_player(&"pain").playing:
		return
	_start(&"pain")


## Dying blows the speaker: the crown sound, unless the crown already went.
func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	_stop_all()
	if not _crown_played:
		_crown_played = true
		var player: AudioStreamPlayer3D = get_player(&"crown")
		player.stream = _takes.pick(&"crown", _streams[&"crown"])
		player.pitch_scale = _pitch * _takes.pitch()
		player.play()
		sound_played.emit(&"crown", player)


## `fit_s` > 0 stretches the take (by pitch) to last that long, so the tell fills the real tell.
func _start(cue: StringName, pitch_mult: float = 1.0, fit_s: float = 0.0) -> void:
	if _stopped:
		return
	var player: AudioStreamPlayer3D = get_player(cue)
	player.stream = _takes.pick(cue, _streams[cue])
	if fit_s > 0.0:
		pitch_mult *= player.stream.get_length() / maxf(fit_s, 0.05)
	# the tell's pitch is what stretches it over the tell, so it takes no per-Herald spread
	player.pitch_scale = (1.0 if cue == &"tell" else _pitch) * pitch_mult * _takes.pitch()
	player.play()
	sound_played.emit(cue, player)


func _stop_all() -> void:
	_stopped = true
	for player: AudioStreamPlayer3D in _players.values():
		if player.playing:
			player.stop()


func _make(cue: StringName, local_pos: Vector3, volume_db: float, polyphony: int = 1) -> void:
	var player := AudioStreamPlayer3D.new()
	player.name = String(cue).capitalize()
	_streams[cue] = TakesScript.load_takes(SOUND_IDS[cue], cue in LOOPS)
	player.stream = _streams[cue][0] if not _streams[cue].is_empty() else null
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
