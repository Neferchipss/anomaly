class_name BossMusic
extends Node
## The final boss's own music (#1686), row by row from the Layer plan in
## `audio/music/SUNO-PROMPTS.md`, driven only by the `boss_*` events on `Events`. It replaces
## `CombatMusic` on the boss stage (`CombatMusic` goes silent on `boss_started`).
##
## Each file is `audio/music/boss_heart/<layer>.ogg` when it exists, else an `arena_l1` stand-in.
## Loops and one-shots are set here, so dropping NEFER's files in needs no other change.
## The clock is `advance()` in real seconds: hit-stop slows the game, not the music.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const ARENA_SET: MusicTrackSet = preload("res://audio/music/arena_l1/arena_l1.tres")

const REAL_DIR := "res://audio/music/boss_heart/"
const STAND_IN_DIR := "res://audio/music/arena_l1/"

const HORN := &"boss_p1_horn"
const LOW := &"boss_p1_low"
const GTR := &"boss_p1_gtr"
const P2 := &"boss_p2"
const P3 := &"boss_p3"
const FINISHER := &"boss_finisher"
const HIT := &"boss_finisher_hit"
const END := &"boss_end"
const LAYERS: Array[StringName] = [HORN, LOW, GTR, P2, P3, FINISHER, HIT, END]
## The three Phase 1 stems share one synchronized player, so they never drift apart.
const P1_LAYERS: Array[StringName] = [HORN, LOW, GTR]
const ONE_SHOTS: Array[StringName] = [FINISHER, HIT]
## `arena_l1` files standing in for each layer. Phase 2 is `wave3` over `wave1`.
const STAND_INS: Dictionary = {
	HORN: ["ambience"], LOW: ["wave1"], GTR: ["wave2"], P2: ["wave3", "wave1"],
	P3: ["rage"], FINISHER: ["rage"], HIT: [], END: ["ambience"],
}

const SILENT_DB: float = -60.0
## Length of a fade that is meant to be a hit (the Phase 1 drop): short, but no click.
const HIT_FADE_S: float = 0.02
## The window's duck of Phase 2 gets this long before the fade to silence.
const DUCK_FADE_S: float = 0.2

## Off in tests, which call `advance()` themselves.
@export var auto_advance: bool = true

var _players: Dictionary = {} # player key -> AudioStreamPlayer
var _paths: Dictionary = {} # layer -> Array[String]
var _gain: Dictionary = {} # layer -> float
var _queue: Dictionary = {} # layer -> Array of [target gain, seconds for the fade]

var _fighting: bool = false
var _defeated: bool = false
var _phase: int = 0
## The layer whose tempo the bar lines follow, and how long it has run.
var _bed: StringName = HORN
var _bed_time_s: float = 0.0
## A switch waiting for its bar line.
var _pending: Callable = Callable()
var _pending_s: float = 0.0
var _iris_open: bool = false
var _finisher_left_s: float = 0.0
## Counts down the hit plus the true silence before `boss_end`.
var _silence_left_s: float = 0.0


func _ready() -> void:
	for layer: StringName in LAYERS:
		_gain[layer] = 0.0
		_queue[layer] = []
		_paths[layer] = _resolve_paths(layer)
	_add_player(&"boss_p1", _sync_of(P1_LAYERS.map(func(l: StringName) -> String: return _paths[l][0])))
	_add_player(P2, _sync_of(_paths[P2]))
	for layer: StringName in [P3, FINISHER, HIT, END]:
		if not _paths[layer].is_empty():
			_add_player(layer, _load_stream(_paths[layer][0], layer not in ONE_SHOTS))
	Events.boss_started.connect(_on_boss_started)
	Events.boss_phase_changed.connect(_on_boss_phase_changed)
	Events.boss_window.connect(_on_boss_window)
	Events.boss_weakpoint_destroyed.connect(_on_boss_weakpoint_destroyed)
	Events.boss_defeated.connect(_on_boss_defeated)


func _exit_tree() -> void:
	Events.boss_started.disconnect(_on_boss_started)
	Events.boss_phase_changed.disconnect(_on_boss_phase_changed)
	Events.boss_window.disconnect(_on_boss_window)
	Events.boss_weakpoint_destroyed.disconnect(_on_boss_weakpoint_destroyed)
	Events.boss_defeated.disconnect(_on_boss_defeated)


func _process(delta: float) -> void:
	if auto_advance and Engine.time_scale > 0.0:
		advance(delta / Engine.time_scale)


## Moves fades and the bar clock on by `delta` real seconds.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	_bed_time_s += delta
	_advance_fades(delta)
	if _pending.is_valid():
		_pending_s -= delta
		if _pending_s <= 0.0:
			var switch: Callable = _pending
			_pending = Callable()
			switch.call()
	if _finisher_left_s > 0.0:
		_finisher_left_s -= delta
		if _finisher_left_s <= 0.0:
			# the finisher ran out and the boss is still alive
			_enter_p3(Tune.data.music_boss_fade_s)
	if _silence_left_s > 0.0:
		_silence_left_s -= delta
		if _silence_left_s <= Tune.data.music_boss_silence_s + 0.0001 and _final_target(HIT) > 0.0:
			_stop_all() # the hit is over: nothing may be left of it in the silence
		if _silence_left_s <= 0.0:
			_stop_all()
			_start(END)
			_fade(END, 1.0, Tune.data.music_boss_end_fade_s)


## Layers that are on or fading in (their last queued target is above zero), in `LAYERS` order.
func get_active_layers() -> Array[StringName]:
	var active: Array[StringName] = []
	for layer: StringName in LAYERS:
		if _final_target(layer) > 0.0:
			active.append(layer)
	return active


func get_audible_layers(threshold_gain: float = 0.05) -> Array[StringName]:
	var audible: Array[StringName] = []
	for layer: StringName in LAYERS:
		if _gain[layer] >= threshold_gain:
			audible.append(layer)
	return audible


func get_layer_gain(layer: StringName) -> float:
	return _gain.get(layer, 0.0)


func get_layer_volume_db(layer: StringName) -> float:
	if layer in P1_LAYERS:
		var sync := _players[&"boss_p1"].stream as AudioStreamSynchronized
		return sync.get_sync_stream_volume(P1_LAYERS.find(layer))
	return (_players[layer] as AudioStreamPlayer).volume_db if _players.has(layer) else SILENT_DB


## The files `layer` plays: one, two for the Phase 2 stand-in, or none.
func get_stem_paths(layer: StringName) -> Array:
	return (_paths.get(layer, []) as Array).duplicate()


## Seconds per bar: the plan's 128 BPM bar for NEFER's files, the arena loop's tempo for stand-ins.
func get_bar_s() -> float:
	if (_paths[_bed][0] as String).begins_with(REAL_DIR):
		return Tune.data.music_boss_bar_s
	return ARENA_SET.get_bar_duration_s()


## Seconds since the current bed (horn, Phase 2 or Phase 3 file) started from its bar 1.
func get_bed_time_s() -> float:
	return _bed_time_s


func get_music_bus() -> StringName:
	return (_players[&"boss_p1"] as AudioStreamPlayer).bus


func is_any_player_playing() -> bool:
	return _players.values().any(func(p: AudioStreamPlayer) -> bool: return p.playing)


# ---------------------------------------------------------------- events

func _on_boss_started(_weakpoints_per_phase: Array) -> void:
	_reset()
	_fighting = true
	_start(HORN)
	_fade(HORN, 1.0, Tune.data.music_boss_intro_fade_s)


func _on_boss_phase_changed(phase: int) -> void:
	if phase < 1 or phase > 3:
		return # 4 is the kill, `boss_defeated` follows
	# the same phase again is the controller resuming its checkpoint after a death
	var restart: bool = _fighting and phase <= _phase
	if not _fighting:
		_reset()
		_fighting = true
	_phase = phase
	_pending = Callable()
	if restart:
		_iris_open = false
		_restart_phase(phase)
		return
	match phase:
		1:
			if not _is_running(HORN):
				_on_boss_started([])
				_phase = 1
			_at_next_bar(_drop_phase_1)
		2:
			_at_next_bar(func() -> void: _enter_p2(get_bar_s()))
		3:
			if _iris_open:
				_enter_finisher()
			else:
				_at_next_bar(func() -> void: _enter_p3(Tune.data.music_boss_fade_s))


func _on_boss_window(seconds: float) -> void:
	if not _fighting:
		return
	_pending = Callable()
	if _phase == 1:
		var fade_s: float = Tune.data.music_boss_fade_s
		_fade(LOW, 0.0, fade_s)
		_fade(GTR, 0.0, fade_s)
		_fade(HORN, db_to_linear(Tune.data.music_boss_window_horn_db), fade_s)
		return
	# no stem split after Phase 2: duck, then fade to silence over the window
	for layer: StringName in get_active_layers():
		_queue[layer] = [
			[db_to_linear(Tune.data.music_boss_duck_db), DUCK_FADE_S],
			[0.0, maxf(seconds - DUCK_FADE_S, HIT_FADE_S)],
		]


func _on_boss_weakpoint_destroyed(part_id: StringName, remaining_in_phase: int) -> void:
	if not _fighting or remaining_in_phase > 0 or not String(part_id).begins_with("anchor_"):
		return
	if _phase == 3:
		_enter_finisher()
	else:
		_iris_open = true # cut during the window: the finisher starts with Phase 3


func _on_boss_defeated() -> void:
	if _defeated:
		return
	_reset()
	_defeated = true
	var hit_s: float = 0.0
	if _players.has(HIT):
		_start(HIT)
		_set_gain(HIT, 1.0)
		hit_s = (_players[HIT] as AudioStreamPlayer).stream.get_length()
		_queue[HIT] = [[1.0, HIT_FADE_S]]
	_silence_left_s = hit_s + Tune.data.music_boss_silence_s


# ---------------------------------------------------------------- switches

func _at_next_bar(switch: Callable) -> void:
	var bar_s: float = get_bar_s()
	_pending = switch
	_pending_s = bar_s - fposmod(_bed_time_s, bar_s)


func _drop_phase_1() -> void:
	for layer: StringName in P1_LAYERS:
		_fade(layer, 1.0, HIT_FADE_S)


func _enter_p2(fade_s: float) -> void:
	_cross_to(P2, fade_s)


func _enter_p3(fade_s: float) -> void:
	_finisher_left_s = 0.0
	_iris_open = false
	_cross_to(P3, fade_s)


func _enter_finisher() -> void:
	_pending = Callable()
	_iris_open = true
	_cross_to(FINISHER, Tune.data.music_boss_fade_s)
	_finisher_left_s = (_players[FINISHER] as AudioStreamPlayer).stream.get_length()


## Starts `layer` at its bar 1 and fades everything else out over the same time.
func _cross_to(layer: StringName, fade_s: float) -> void:
	for other: StringName in LAYERS:
		if other != layer:
			_fade(other, 0.0, fade_s)
	_start(layer)
	_fade(layer, 1.0, fade_s)


func _restart_phase(phase: int) -> void:
	_stop_all()
	_finisher_left_s = 0.0
	var fade_s: float = Tune.data.music_boss_fade_s
	match phase:
		1:
			_start(HORN)
			for layer: StringName in P1_LAYERS:
				_fade(layer, 1.0, fade_s)
		2:
			_enter_p2(fade_s)
		3:
			_enter_p3(fade_s)


# ---------------------------------------------------------------- players and fades

func _reset() -> void:
	_stop_all()
	_fighting = false
	_defeated = false
	_phase = 0
	_pending = Callable()
	_iris_open = false
	_finisher_left_s = 0.0
	_silence_left_s = 0.0


## Starts the player of `layer` from the top. A new bed restarts the bar clock.
func _start(layer: StringName) -> void:
	var key: StringName = _player_key(layer)
	(_players[key] as AudioStreamPlayer).play()
	if layer != END:
		_bed = layer
		_bed_time_s = 0.0


func _stop_all() -> void:
	for layer: StringName in LAYERS:
		_queue[layer] = []
		_set_gain(layer, 0.0)
	for player: AudioStreamPlayer in _players.values():
		player.stop()


func _is_running(layer: StringName) -> bool:
	return (_players[_player_key(layer)] as AudioStreamPlayer).playing


func _player_key(layer: StringName) -> StringName:
	return &"boss_p1" if layer in P1_LAYERS else layer


func _fade(layer: StringName, target: float, seconds: float) -> void:
	_queue[layer] = [[target, seconds]]


func _final_target(layer: StringName) -> float:
	var queue: Array = _queue[layer]
	return _gain[layer] if queue.is_empty() else queue.back()[0]


func _advance_fades(delta: float) -> void:
	var faded_out: Array[StringName] = []
	for layer: StringName in LAYERS:
		var queue: Array = _queue[layer]
		if queue.is_empty():
			continue
		var target: float = queue[0][0]
		var seconds: float = queue[0][1]
		var left: float = maxf(seconds - delta, 0.0)
		# linear from where the gain is now to the target, arriving when the time is up
		var gain: float = target if left <= 0.0001 else lerpf(_gain[layer], target, delta / seconds)
		_set_gain(layer, gain)
		queue[0][1] = left
		if left <= 0.0001:
			queue.pop_front()
			if queue.is_empty() and target <= 0.0:
				faded_out.append(layer)
	for layer: StringName in faded_out:
		var key: StringName = _player_key(layer)
		if key != &"boss_p1" and _players.has(key):
			(_players[key] as AudioStreamPlayer).stop()


func _set_gain(layer: StringName, gain: float) -> void:
	_gain[layer] = gain
	var db: float = SILENT_DB
	if gain > 0.001:
		db = maxf(SILENT_DB, linear_to_db(gain) + Tune.data.music_boss_db)
	if layer in P1_LAYERS:
		var sync := (_players[&"boss_p1"] as AudioStreamPlayer).stream as AudioStreamSynchronized
		sync.set_sync_stream_volume(P1_LAYERS.find(layer), db)
	elif _players.has(layer):
		(_players[layer] as AudioStreamPlayer).volume_db = db


func _resolve_paths(layer: StringName) -> Array[String]:
	var real: String = REAL_DIR + "%s.ogg" % layer
	if ResourceLoader.exists(real):
		return [real]
	var paths: Array[String] = []
	for stem: String in STAND_INS[layer]:
		paths.append(STAND_IN_DIR + stem + ".ogg")
	return paths


## A copy of the file's stream, so setting `loop` never changes the arena's own.
func _load_stream(path: String, loop: bool) -> AudioStream:
	var stream := (load(path) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	stream.loop = loop
	return stream


func _sync_of(paths: Array) -> AudioStreamSynchronized:
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = paths.size()
	for i: int in paths.size():
		sync.set_sync_stream(i, _load_stream(paths[i], true))
	return sync


func _add_player(key: StringName, stream: AudioStream) -> void:
	var player := AudioStreamPlayer.new()
	player.name = String(key)
	player.stream = stream
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_MUSIC)
	player.volume_db = 0.0 if key == &"boss_p1" else SILENT_DB
	add_child(player)
	_players[key] = player
