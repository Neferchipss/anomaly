class_name MusicMix
extends Node
## #2118: one loudness for the whole game. A single gain on the `Music` bus (an effect, so the player's
## volume slider still works): up in quiet stretches and menus, unity in a fight, down under the boss,
## and ducked while a sound that has to cut through is playing. Child of `combat_audio.tscn` (CombatFx).

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const QUIET_DB := 7.0
const FIGHT_DB := 0.0
const BOSS_DB := -9.0
const DUCK_DB := -5.0
## The boss's own effects run hot: the whole `SFX` bus comes down a little with the music.
const BOSS_SFX_DB := -2.0
const DUCK_IN_S := 0.08
const DUCK_OUT_S := 0.25
## Down as fast as the combat layers come in, up as slowly as they leave.
const DOWN_DB_PER_S := 20.0
const UP_DB_PER_S := 8.0
const EFFECT_NAME := "MusicMix"
const SFX_EFFECT_NAME := "BossTrim"
## Parts of a stream's file name: the parry sounds, the low-health heartbeat, voice lines.
## The perfect-parry bell is not here: CombatAudio ducks for it (`AudioBuses.music_duck`).
const CUT_THROUGH: Array[String] = [
	"combat_parry_chime", "combat_parry_clang", "heartbeat_low_health", "voice_",
]

var state_db: float = QUIET_DB
var duck_db: float = 0.0

var _arena: bool = false
var _boss: bool = false
var _dead: bool = false
var _voices: Array[Node] = []
var _effect: AudioEffectCompressor
var _sfx_trim: AudioEffectAmplify


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBusesScript.ensure_loaded()
	_effect = _find_or_add_gain()
	_sfx_trim = _find_or_add_effect(AudioBusesScript.BUS_SFX, SFX_EFFECT_NAME)
	_sfx_trim.volume_db = 0.0
	_apply()
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(reset)
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(_on_player_respawned)


## Back to a quiet stretch (a new scene: the menu, the next level).
func reset() -> void:
	_arena = false
	_boss = false
	_dead = false


func target_db() -> float:
	if _dead:
		return QUIET_DB
	if _boss:
		return BOSS_DB
	return FIGHT_DB if _arena else QUIET_DB


func is_cut_through(stream: AudioStream) -> bool:
	if stream == null:
		return false
	var file: String = stream.resource_path.get_file()
	for part: String in CUT_THROUGH:
		if file.contains(part):
			return true
	return false


func advance(delta: float) -> void:
	var target: float = target_db()
	var rate: float = DOWN_DB_PER_S if target < state_db else UP_DB_PER_S
	state_db = move_toward(state_db, target, rate * delta)
	var ducking: bool = _something_cuts_through()
	duck_db = move_toward(duck_db, DUCK_DB if ducking else 0.0,
			absf(DUCK_DB) / (DUCK_IN_S if ducking else DUCK_OUT_S) * delta)
	if _sfx_trim != null:
		_sfx_trim.volume_db = move_toward(_sfx_trim.volume_db,
				BOSS_SFX_DB if _boss and not _dead else 0.0, DOWN_DB_PER_S * delta)
	_apply()


func _process(delta: float) -> void:
	# real time: hit-stop must not stretch the duck
	advance(delta / maxf(Engine.time_scale, 0.001))


func _apply() -> void:
	if _effect != null:
		_effect.gain = state_db + duck_db


func _something_cuts_through() -> bool:
	var found: bool = false
	for i: int in range(_voices.size() - 1, -1, -1):
		var voice: Node = _voices[i]
		if not is_instance_valid(voice):
			_voices.remove_at(i)
		elif voice.is_inside_tree() and voice.get(&"playing") and is_cut_through(voice.get(&"stream")):
			found = true
	return found


## A compressor at ratio 1 is a plain gain. Not an `AudioEffectAmplify`: the `Music` bus's Amplify is the
## short duck (`AudioBuses.music_duck`), which must read 0 dB at rest.
func _find_or_add_gain() -> AudioEffectCompressor:
	var bus: int = AudioBusesScript.find_bus_index(AudioBusesScript.BUS_MUSIC)
	for i: int in range(AudioServer.get_bus_effect_count(bus)):
		var found: AudioEffect = AudioServer.get_bus_effect(bus, i)
		if found.resource_name == EFFECT_NAME:
			return found as AudioEffectCompressor
	var effect := AudioEffectCompressor.new()
	effect.resource_name = EFFECT_NAME
	effect.ratio = 1.0
	effect.threshold = 0.0
	AudioServer.add_bus_effect(bus, effect)
	return effect


func _find_or_add_effect(bus_name: StringName, effect_name: String) -> AudioEffectAmplify:
	var bus: int = AudioBusesScript.find_bus_index(bus_name)
	for i: int in range(AudioServer.get_bus_effect_count(bus)):
		var found: AudioEffect = AudioServer.get_bus_effect(bus, i)
		if found.resource_name == effect_name:
			return found as AudioEffectAmplify
	var effect := AudioEffectAmplify.new()
	effect.resource_name = effect_name
	AudioServer.add_bus_effect(bus, effect)
	return effect


func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D:
		_voices.append(node)


func _on_arena_started(_arena_id: StringName) -> void:
	_arena = true
	_dead = false


func _on_arena_cleared(_arena_id: StringName) -> void:
	_arena = false


func _on_boss_started(_weakpoints_per_phase: Array) -> void:
	_boss = true
	_dead = false


func _on_boss_defeated() -> void:
	_boss = false
	_arena = false


func _on_player_died() -> void:
	_dead = true


func _on_player_respawned() -> void:
	_dead = false
