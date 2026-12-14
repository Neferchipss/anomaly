class_name BossDeathSequence
extends Node
## #2297: the Heart's death on screen, 7.5 s, driven from outside the boss's own files. The last shot cracks the
## eye (the slow motion is `BossFeel`'s), the cables snap one after another, the machine shakes and bursts from
## inside, the shell sinks into the slag and the lamps go out. The gun and every input are off: the player watches.
## Sounds are the boss's recorded takes (`audio/sfx/boss/`), played here a little over the music, which is ducked.
## `step(dt)` advances it by hand in a test; in play `_process` feeds it real seconds.

signal finished()

const DURATION_S := 7.5
const CABLES_FROM_S := 1.3
const CABLE_GAP_S := 0.55
const SHAKE_FROM_S := 3.2
const BURST_GAP_S := 0.42
const BIG_BURST_S := 5.4
const SINK_FROM_S := 5.4
const SINK_M := 0.9
const LIGHTS_OUT_S := 6.4
const MUSIC_DUCK_DB := -9.0
const SFX_BOOST_DB := 6.0
const SFX_DIR := "res://audio/sfx/boss/"
const BURST_CUES: Array[StringName] = [&"burst_a", &"tear", &"burst_b", &"roar"]
## Cue -> take file (existing takes only).
const TAKES: Dictionary = {
	&"crack": "sfx_boss_core_hurt_03.ogg",
	&"snap_a": "sfx_boss_cable_cut_01.ogg",
	&"snap_b": "sfx_boss_cable_cut_02.ogg",
	&"burst_a": "sfx_boss_geyser_erupt_01.ogg",
	&"burst_b": "sfx_boss_geyser_erupt_02.ogg",
	&"tear": "sfx_boss_arm_tear_01.ogg",
	&"roar": "sfx_boss_flame_roar_01.ogg",
	&"crash": "sfx_boss_core_crash_01.ogg",
}

var elapsed_s: float = 0.0
var is_running: bool = false
## Cues played, in order (for the test).
var played: Array[StringName] = []
var _hall: Node
var _player: Node
var _core: Node3D
var _cables: Array = []
var _camera_feel: CameraFeel
var _next_cable: int = 0
var _next_burst_s: float = SHAKE_FROM_S
var _burst_count: int = 0
var _next_shake_s: float = SHAKE_FROM_S
var _cracked: bool = false
var _big_done: bool = false
var _sink_from_y: float = 0.0
var _core_body: Node3D
var _lights: Array = []
var _ducked: bool = false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 2297
	set_process(false)


## Starts the death: `stage` is the boss stage, which holds the hall (`BossHall`).
func begin(stage: Node) -> void:
	_hall = stage.get_node_or_null(^"BossHall")
	_player = stage.get_node_or_null(^"BossHall/Player")
	var heart: Node = null
	if _hall != null and _hall.has_method(&"get_heart"):
		heart = _hall.call(&"get_heart") as Node
	if heart != null:
		_core = heart.get(&"core") as Node3D
		for cable: Variant in heart.get(&"cables"):
			_cables.append(cable)
	if _core != null:
		_core_body = _core.get(&"_body") as Node3D
		if _core_body != null:
			_sink_from_y = _core_body.position.y
	for node: Node in stage.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if light.light_energy > 0.0:
			_lights.append([light, light.light_energy])
	_lock_player()
	_duck_music(true)
	is_running = true
	set_process(true)


func _process(delta: float) -> void:
	# real seconds: the slow motion at the kill must not stretch the sequence
	step(delta / maxf(Engine.time_scale, 0.05))


func step(dt: float) -> void:
	if not is_running:
		return
	elapsed_s = minf(elapsed_s + dt, DURATION_S)
	var t: float = elapsed_s
	if not _cracked:
		_cracked = true
		_crack()
	while _next_cable < _cables.size() and t >= CABLES_FROM_S + CABLE_GAP_S * _next_cable:
		_snap(_cables[_next_cable], _next_cable)
		_next_cable += 1
	while t >= _next_burst_s and _next_burst_s < BIG_BURST_S:
		_burst()
		_next_burst_s += BURST_GAP_S
	if not _big_done and t >= BIG_BURST_S:
		_big_done = true
		_big_burst()
	while t >= _next_shake_s:
		_shake(0.35)
		_next_shake_s += 0.25
	if t >= SINK_FROM_S and _core_body != null:
		_core_body.position.y = _sink_from_y - SINK_M * smoothstep(SINK_FROM_S, DURATION_S - 0.4, t)
	var dark: float = smoothstep(LIGHTS_OUT_S, DURATION_S - 0.2, t)
	if dark > 0.0:
		for pair: Array in _lights:
			if is_instance_valid(pair[0]):
				(pair[0] as Light3D).light_energy = float(pair[1]) * (1.0 - dark)
	if t >= DURATION_S:
		is_running = false
		set_process(false)
		_duck_music(false)
		finished.emit()


func _exit_tree() -> void:
	if _ducked:
		_duck_music(false)


func _lock_player() -> void:
	if _player == null:
		return
	# No gun, no move, no look: the player's own scripts stop with it.
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	# The right-stick look runs even so (it tracks the device in menus); it only honours this.
	_player.set(&"input_enabled", false)
	# The camera's shake must go on, or the death does not shake; it still stops in pause.
	_camera_feel = _player.get_node_or_null(^"Camera/CameraFeel") as CameraFeel
	if _camera_feel != null:
		_camera_feel.process_mode = Node.PROCESS_MODE_PAUSABLE


func _duck_music(on: bool) -> void:
	var duck: AudioEffectAmplify = AudioBuses.music_duck()
	if duck == null:
		return
	duck.volume_db = MUSIC_DUCK_DB if on else 0.0
	_ducked = on


func _core_point() -> Vector3:
	return _core.global_position + Vector3(0.0, 4.5, 0.0) if _core != null else Vector3.ZERO


func _crack() -> void:
	_shake(1.0)
	_cue(&"crack", _core_point(), 4.0)
	_explode(_core_point(), 2.0)


func _snap(cable: Variant, index: int) -> void:
	if not is_instance_valid(cable):
		return
	var node := cable as Node3D
	# The fight has already cut or retired it: hang it again so it is seen to snap.
	node.call(&"reset")
	node.call(&"retire")
	var tip: Vector3 = node.call(&"get_tip_position")
	_cue(&"snap_a" if index % 2 == 0 else &"snap_b", tip, 3.0)
	_shake(0.5)
	_explode(tip, 1.4)


func _burst() -> void:
	_burst_count += 1
	var around := Vector3(_rng.randf_range(-2.8, 2.8), _rng.randf_range(-1.5, 3.0), _rng.randf_range(-2.8, 2.8))
	var at: Vector3 = _core_point() + around
	_explode(at, _rng.randf_range(2.2, 3.4))
	_shake(0.55)
	_cue(BURST_CUES[_burst_count % BURST_CUES.size()], at, 3.0)


func _big_burst() -> void:
	_explode(_core_point(), 7.0)
	_shake(1.0)
	_cue(&"crash", _core_point(), 6.0)
	_cue(&"burst_a", _core_point(), 4.0)


func _explode(at: Vector3, radius: float) -> void:
	# force 0: the picture only; nothing in the hall is pushed.
	Events.explosion.emit(at, radius, 0.0, null)


func _shake(trauma: float) -> void:
	# Full strength wherever the player stands: with distance falloff the far side of the hall felt nothing.
	# `add_trauma` does nothing when the shake option is off.
	if _camera_feel != null:
		_camera_feel.add_trauma(trauma)


func _cue(cue: StringName, at: Vector3, boost_db: float) -> void:
	played.append(cue)
	var path: String = SFX_DIR + String(TAKES[cue])
	if not ResourceLoader.exists(path) or not is_inside_tree():
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = load(path) as AudioStream
	player.bus = AudioBuses.resolve_bus_name(AudioBuses.BUS_SFX)
	player.volume_db = SFX_BOOST_DB + boost_db
	player.max_distance = 0.0
	player.unit_size = 30.0
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()
