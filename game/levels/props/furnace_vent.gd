class_name FurnaceVent
extends Node3D
## Level 5 Furnace Exhaust Vent (D-003 proposal C, Level 5 A1 + "Shared Logic Props"): a timed
## knockback trap the arena task can place anywhere. The origin is the centre of the vent mouth
## (floor level); the steam column rises along local +Y.
##
## Cycle: idle -> tell (1.5 s: shutter slam + rising hiss) -> active (2 s: white-hot steam column)
## -> cooldown -> idle. All timings are exported.
##
## Active column:
##  - an enemy that is inside it while carrying knockback velocity (satchel / Rage Burst launch) burns
##    up instantly (`burned_up`);
##  - an enemy that just walks in takes heavy damage over time instead;
##  - the player takes light damage and an upward push, never loses control (no `motion_locked`,
##    horizontal velocity untouched) and the vent never slows them: it is a tool, not a wall.
##
## Readable without colour: shutter silhouette (closed / half open and shuddering / wide open) and the
## steam silhouette (nothing / thin jets / fat column). Only white-hot + steel + ink are used; the
## reserved amber, cyan, red and acid green never appear.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PropSfxSynthScript := preload("res://levels/props/arena_prop_sfx_synth.gd")

enum Phase { IDLE, TELL, ACTIVE, COOLDOWN }

signal phase_changed(new_phase: int)
## Emitted when an enemy is incinerated by a knockback launch into the active column.
signal burned_up(enemy: Node)

const SAMPLE_RATE: int = 22050
const WHITE_HOT := Color(1.0, 0.985, 0.94, 1.0)
const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
## Half the width of the opening inside the model's frame (`Housing`, furnace_vent.tscn).
const OPENING_HALF_M: float = 1.05
const PLAYER_TICK_S: float = 0.25
const INSTANT_DAMAGE: float = 1.0e9
## Height above an enemy's feet where its damage number pops.
const NUMBER_HEIGHT_M: float = 1.0

@export_group("Cycle")
## Seconds the vent rests shut before its next tell.
@export_range(0.0, 30.0, 0.1) var idle_s: float = 3.0
## Seconds of warning: shutter slam, rising hiss, thin steam jets (the bold 1.5 s tell).
@export_range(0.1, 5.0, 0.05) var tell_s: float = 1.5
## Seconds the steam column is live.
@export_range(0.1, 10.0, 0.05) var active_s: float = 2.0
## Seconds the shutter takes to settle shut again before idle.
@export_range(0.0, 10.0, 0.1) var cooldown_s: float = 1.5
## Runs the cycle by itself. Off = stays in `start_phase` until `step()` / `set_phase()` drive it.
@export var auto_cycle: bool = true
## Phase the vent starts in.
@export var start_phase: Phase = Phase.IDLE
## Seconds already spent in `start_phase` (staggers several vents in one arena).
@export_range(0.0, 30.0, 0.1) var start_offset_s: float = 0.0
## Holds the phase forever (look-dev and proof scenes); damage and visuals still run.
@export var hold_phase: bool = false

@export_group("Column")
@export_range(0.3, 4.0, 0.05) var column_radius_m: float = 1.0
@export_range(1.0, 20.0, 0.5) var column_height_m: float = 6.0

@export_group("Enemies")
## An enemy in the active column carrying at least this much knockback speed (m/s) is incinerated.
@export_range(0.5, 30.0, 0.5) var kill_knockback_speed_mps: float = 3.0
## Damage per second to an enemy that walks into the active column.
@export_range(1.0, 500.0, 1.0) var enemy_burn_dps: float = 45.0
## Enemies with at least this `knockback_resistance` (the Brute) are never incinerated outright.
@export_range(0.0, 1.0, 0.05) var heavy_resistance: float = 0.5

@export_group("Player")
## Light damage per second while the player stands in the active column.
@export_range(0.0, 50.0, 0.5) var player_dps: float = 6.0
## Upward speed (m/s) the column pushes the player toward.
@export_range(0.0, 30.0, 0.5) var player_push_up_mps: float = 9.0
## How fast (m/s^2) the push reaches that speed.
@export_range(1.0, 200.0, 1.0) var player_push_accel: float = 70.0

static var _cached_hiss: AudioStreamWAV = null
static var _cached_roar: AudioStreamWAV = null

var phase: int = Phase.IDLE
var phase_time_s: float = 0.0

var _player_tick_left: float = PLAYER_TICK_S
## Burn damage not yet shown, per enemy instance id: {enemy, amount, point, time}.
var _burn_pending: Dictionary = {}
var _burn_count: int = 0
var _kill_count: int = 0
var _time_s: float = 0.0

var _shutter_l: MeshInstance3D
var _shutter_r: MeshInstance3D
var _glow_slit: MeshInstance3D
var _column: MeshInstance3D
var _column_core: MeshInstance3D
var _jets: MeshInstance3D
var _steam: CPUParticles3D
var _light: OmniLight3D
var _hiss_audio: AudioStreamPlayer3D
var _roar_audio: AudioStreamPlayer3D
var _clang_audio: AudioStreamPlayer3D
var _player_cache: Node3D


func _ready() -> void:
	_build_visuals()
	_build_audio()
	set_phase(start_phase, start_offset_s)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	step(delta)


## Duration of one phase in seconds.
func phase_duration(p: int) -> float:
	match p:
		Phase.IDLE:
			return idle_s
		Phase.TELL:
			return tell_s
		Phase.ACTIVE:
			return active_s
		_:
			return cooldown_s


func is_active() -> bool:
	return phase == Phase.ACTIVE


func is_telling() -> bool:
	return phase == Phase.TELL


## Total seconds for one full cycle.
func cycle_length_s() -> float:
	return idle_s + tell_s + active_s + cooldown_s


func get_burn_count() -> int:
	return _burn_count


func get_kill_count() -> int:
	return _kill_count


## True when `world_point` lies inside the steam column (whether or not it is live).
func column_contains(world_point: Vector3) -> bool:
	var p: Vector3 = to_local(world_point)
	return Vector2(p.x, p.z).length() <= column_radius_m and p.y >= -0.3 and p.y <= column_height_m


## Jumps to `new_phase`, `elapsed_s` seconds in.
func set_phase(new_phase: int, elapsed_s: float = 0.0) -> void:
	phase = new_phase
	phase_time_s = elapsed_s
	_on_phase_entered()
	phase_changed.emit(phase)
	_update_visuals(0.0)


## Advances the cycle and applies the column's effects for `delta` seconds. Called every physics
## frame; tests can call it directly with the vent's physics processing off.
func step(delta: float) -> void:
	_time_s += delta
	if auto_cycle and not hold_phase:
		phase_time_s += delta
		var guard: int = 0
		while phase_time_s >= phase_duration(phase) and guard < 8:
			guard += 1
			# a fully zero-length cycle would spin forever: bail out after one lap
			phase_time_s -= phase_duration(phase)
			phase = (phase + 1) % 4
			_on_phase_entered()
			phase_changed.emit(phase)
			if cycle_length_s() <= 0.0:
				break
	if phase == Phase.ACTIVE:
		_affect_enemies(delta)
		_affect_player(delta)
	else:
		_player_tick_left = PLAYER_TICK_S
		for id: int in _burn_pending.keys():
			_show_burn(id)
	_update_visuals(delta)


func _affect_enemies(delta: float) -> void:
	var burning: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		if not column_contains(enemy.global_position + Vector3(0.0, 0.2, 0.0)):
			continue
		if not enemy.has_method(&"apply_damage"):
			continue
		var kb: Variant = enemy.get("knockback_velocity")
		var speed: float = (kb as Vector3).length() if kb is Vector3 else 0.0
		var resistance: float = float(enemy.get("knockback_resistance")) if enemy.get("knockback_resistance") != null else 0.0
		var id: int = enemy.get_instance_id()
		var point: Vector3 = enemy.global_position + Vector3.UP * NUMBER_HEIGHT_M
		if speed >= kill_knockback_speed_mps and resistance < heavy_resistance:
			var burnt: float = _damage(enemy, INSTANT_DAMAGE)
			_add_burn(id, enemy, point, burnt)
			_show_burn(id)
			_kill_count += 1
			burned_up.emit(enemy)
		else:
			_add_burn(id, enemy, point, _damage(enemy, enemy_burn_dps * delta))
			_burn_count += 1
			burning[id] = true
			_burn_pending[id]["time"] += delta
			# the small margin keeps float error from adding a frame to every tick
			if enemy.get("is_dead") == true or _burn_pending[id]["time"] >= PLAYER_TICK_S - 0.0001:
				_show_burn(id)
	# whoever left the column (or died to something else) gets the rest of their number
	for id: int in _burn_pending.keys():
		if not burning.has(id):
			_show_burn(id)


## Damages `enemy` and returns what it actually lost (never more than the health it had).
func _damage(enemy: Node, amount: float) -> float:
	var before: Variant = enemy.get("health")
	var result: Variant = enemy.call(&"apply_damage", amount, self)
	var dealt: float = float(result) if result is float else 0.0
	return minf(dealt, float(before)) if before is float else dealt


func _add_burn(id: int, enemy: Node, point: Vector3, dealt: float) -> void:
	if not _burn_pending.has(id):
		_burn_pending[id] = {"enemy": enemy, "amount": 0.0, "time": 0.0}
	_burn_pending[id]["amount"] += dealt
	_burn_pending[id]["point"] = point


## Sends one damage number for what `id` has burnt since its last one, and forgets it.
func _show_burn(id: int) -> void:
	if not _burn_pending.has(id):
		return
	var pending: Dictionary = _burn_pending[id]
	_burn_pending.erase(id)
	var enemy: Variant = pending["enemy"]
	if pending["amount"] > 0.0 and is_instance_valid(enemy):
		# not a weakpoint hit, so no Rage
		Events.hit_landed.emit(enemy, pending["point"], Vector3.UP, pending["amount"], false, false)


func _affect_player(delta: float) -> void:
	var player: Node3D = _find_player()
	if player == null or not column_contains(player.global_position + Vector3(0.0, 0.2, 0.0)):
		_player_tick_left = PLAYER_TICK_S
		return
	# Lift only: horizontal velocity, input and motion lock are never touched, so the player can
	# steer out (or onward) the instant they like.
	if player is CharacterBody3D and player_push_up_mps > 0.0:
		var body := player as CharacterBody3D
		var up: float = move_toward(body.velocity.y, player_push_up_mps, player_push_accel * delta)
		if up > body.velocity.y:
			if body.has_method(&"launch"):
				body.call(&"launch", Vector3(body.velocity.x, up, body.velocity.z))
			else:
				body.velocity.y = up
	_player_tick_left -= delta
	while _player_tick_left <= 0.0:
		_player_tick_left += PLAYER_TICK_S
		if player.has_method(&"apply_damage") and player_dps > 0.0:
			player.call(&"apply_damage", player_dps * PLAYER_TICK_S, self)


func _find_player() -> Node3D:
	if _player_cache != null and is_instance_valid(_player_cache) and _player_cache.is_inside_tree():
		return _player_cache
	var tree: SceneTree = get_tree()
	var found: Node3D = tree.get_first_node_in_group(&"player") as Node3D
	if found == null and tree.current_scene != null:
		found = tree.current_scene.find_child("Player", true, false) as Node3D
	_player_cache = found
	return found


# --- visuals & audio ------------------------------------------------------------------------

func _on_phase_entered() -> void:
	if _hiss_audio == null:
		return
	_hiss_audio.stop()
	_roar_audio.stop()
	match phase:
		Phase.TELL:
			_clang_audio.play()
			_hiss_audio.play()
			_steam.amount = 14
			_steam.emitting = true
		Phase.ACTIVE:
			_roar_audio.play()
			_steam.amount = 60
			_steam.emitting = true
		Phase.COOLDOWN:
			_clang_audio.play()
			_steam.emitting = false
		_:
			_steam.emitting = false


## Shutter opening 0 (shut) .. 1 (fully open), plus the steam column / jet scale, per phase.
func _openness() -> float:
	var f: float = clampf(phase_time_s / maxf(phase_duration(phase), 0.001), 0.0, 1.0)
	match phase:
		Phase.TELL:
			# slam: snaps to 35% in the first 12% of the tell, then stays shuddering there
			return 0.35 * clampf(f / 0.12, 0.0, 1.0)
		Phase.ACTIVE:
			return lerpf(0.35, 1.0, clampf(f / 0.1, 0.0, 1.0))
		Phase.COOLDOWN:
			return lerpf(1.0, 0.0, clampf(f / 0.35, 0.0, 1.0))
	return 0.0


func _update_visuals(_delta: float) -> void:
	if _shutter_l == null:
		return
	var open: float = _openness()
	var rattle: float = 0.0
	if phase == Phase.TELL:
		rattle = sin(_time_s * 62.0) * 0.035 * (0.5 + phase_time_s / maxf(tell_s, 0.001))
	# the leaves draw back into the frame: their outer edges stay put and they narrow
	var shut: float = maxf(1.0 - open, 0.05)
	var centre_x: float = OPENING_HALF_M * (1.0 - shut * 0.5)
	_shutter_l.scale.x = shut
	_shutter_r.scale.x = shut
	_shutter_l.position = Vector3(-centre_x + rattle, 0.08, 0.0)
	_shutter_r.position = Vector3(centre_x - rattle, 0.08, 0.0)

	var glow_w: float = open * OPENING_HALF_M * 2.0
	_glow_slit.visible = open > 0.01
	_glow_slit.scale = Vector3(maxf(glow_w, 0.01), 1.0, 1.0)

	var tell_f: float = clampf(phase_time_s / maxf(tell_s, 0.001), 0.0, 1.0)
	_jets.visible = phase == Phase.TELL
	if _jets.visible:
		# thin jets rise and grow through the tell: a silhouette far thinner than the live column
		var jet_h: float = lerpf(0.8, 2.4, tell_f)
		_jets.scale = Vector3(1.0, jet_h, 1.0)
		_jets.position.y = 0.3 + jet_h * 0.5

	var col_h: float = 0.0
	if phase == Phase.ACTIVE:
		col_h = clampf(phase_time_s / 0.12, 0.0, 1.0)
	elif phase == Phase.COOLDOWN:
		col_h = clampf(1.0 - phase_time_s / 0.25, 0.0, 1.0) * 0.2
	_column.visible = col_h > 0.01
	_column_core.visible = _column.visible
	var wob: float = 1.0 + sin(_time_s * 24.0) * 0.04
	_column.scale = Vector3(wob, maxf(col_h, 0.01) * column_height_m, wob)
	_column.position.y = 0.3 + _column.scale.y * 0.5
	_column_core.scale = Vector3(wob, maxf(col_h, 0.01) * column_height_m * 0.92, wob)
	_column_core.position.y = 0.3 + _column_core.scale.y * 0.5

	var energy: float = 0.0
	if phase == Phase.ACTIVE:
		energy = 5.0
	elif phase == Phase.TELL:
		energy = 0.8 + 1.6 * tell_f
	_set_heat_light(energy)

	if phase == Phase.TELL:
		# the hiss rises through the tell
		_hiss_audio.volume_db = lerpf(-16.0, 2.0, tell_f)
		_hiss_audio.pitch_scale = lerpf(0.8, 1.5, tell_f)


func _mat_unshaded(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mat_steel(color: Color) -> StandardMaterial3D:
	var outline := StandardMaterial3D.new()
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.albedo_color = INK
	outline.grow = true
	outline.grow_amount = 0.022
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	m.next_pass = outline
	return m


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat is StandardMaterial3D and (mat as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _add_cylinder(node_name: String, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.8
	cm.bottom_radius = radius
	cm.height = 1.0
	cm.radial_segments = 20
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_visuals() -> void:
	# the frame and grate bars are the `Housing` model; everything here sits under the bars
	var dark: StandardMaterial3D = _mat_steel(Color(0.12, 0.115, 0.13, 1.0))
	_add_box(self, "Pit", Vector3(2.3, 0.02, 2.3), Vector3(0.0, 0.01, 0.0), dark)

	# two shutter leaves
	var leaf: StandardMaterial3D = _mat_steel(Color(0.33, 0.32, 0.35, 1.0))
	var leaf_size := Vector3(OPENING_HALF_M, 0.05, OPENING_HALF_M * 2.0)
	_shutter_l = _add_box(self, "ShutterL", leaf_size, Vector3(-OPENING_HALF_M * 0.5, 0.08, 0.0), leaf)
	_shutter_r = _add_box(self, "ShutterR", leaf_size, Vector3(OPENING_HALF_M * 0.5, 0.08, 0.0), leaf)

	# white-hot slit between the leaves (1 m wide, scaled to the opening)
	_glow_slit = _add_box(self, "GlowSlit", Vector3(1.0, 0.02, 2.0), Vector3(0.0, 0.04, 0.0), _mat_unshaded(WHITE_HOT))

	# tell jets: thin pale plume
	_jets = _add_cylinder("TellJets", 0.22, _mat_unshaded(WHITE_HOT, 0.6))
	# live column: broad pale shell + brighter core
	_column = _add_cylinder("SteamColumn", column_radius_m, _mat_unshaded(Color(0.93, 0.94, 0.96, 1.0), 0.42))
	_column_core = _add_cylinder("SteamCore", column_radius_m * 0.55, _mat_unshaded(WHITE_HOT, 0.8))

	_steam = CPUParticles3D.new()
	_steam.name = "SteamPuffs"
	_steam.amount = 20
	_steam.lifetime = 1.1
	_steam.emitting = false
	_steam.local_coords = false
	_steam.direction = Vector3.UP
	_steam.spread = 12.0
	_steam.initial_velocity_min = 3.0
	_steam.initial_velocity_max = 7.0
	_steam.gravity = Vector3(0.0, 1.0, 0.0)
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_steam.emission_sphere_radius = column_radius_m * 0.6
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	sm.radial_segments = 8
	sm.rings = 4
	_steam.mesh = sm
	_steam.material_override = _mat_unshaded(WHITE_HOT, 0.5)
	_steam.position.y = 0.4
	_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_steam)


## The heat lamp exists only while the vent tells or blows (#798: idle lamps count against the light budget).
func _set_heat_light(energy: float) -> void:
	if energy <= 0.0:
		if _light != null:
			remove_child(_light)
			_light.queue_free()
			_light = null
		return
	if _light == null:
		_light = OmniLight3D.new()
		_light.name = "HeatLight"
		_light.add_to_group(&"effect_light")
		_light.light_color = WHITE_HOT
		_light.omni_range = 9.0
		_light.shadow_enabled = false
		_light.position.y = 1.2
		add_child(_light)
	_light.light_energy = energy


func _build_audio() -> void:
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_hiss_audio = _make_audio("HissAudio", get_hiss_stream(), bus, -16.0)
	_roar_audio = _make_audio("RoarAudio", get_roar_stream(), bus, -2.0)
	_clang_audio = _make_audio("ClangAudio", PropSfxSynthScript.get_chute_clang_stream(), bus, 2.0)


func _make_audio(node_name: String, stream: AudioStream, bus: StringName, volume_db: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.name = node_name
	a.stream = stream
	a.bus = bus
	a.volume_db = volume_db
	a.unit_size = 10.0
	a.max_distance = 60.0
	a.position.y = 0.5
	add_child(a)
	return a


## Rising steam hiss played through the tell: filtered noise whose bandwidth and level climb.
static func get_hiss_stream() -> AudioStreamWAV:
	if _cached_hiss == null:
		_cached_hiss = _build_noise_stream(1.5, true)
	return _cached_hiss


## Looping white-hot steam roar played while the column is live.
static func get_roar_stream() -> AudioStreamWAV:
	if _cached_roar == null:
		_cached_roar = _build_noise_stream(1.0, false)
	return _cached_roar


static func _build_noise_stream(duration_s: float, rising: bool) -> AudioStreamWAV:
	var count: int = int(duration_s * SAMPLE_RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 447 if rising else 448
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var white: float = rng.randf_range(-1.0, 1.0)
		var coef: float = lerpf(0.12, 0.7, t) if rising else 0.32
		lp = lerpf(lp, white, coef)
		lp2 = lerpf(lp2, lp, 0.6)
		var env: float = (0.15 + 0.85 * t * t) if rising else 1.0
		if not rising:
			# slow rumble so the loop is not flat hiss
			env *= 0.8 + 0.2 * sin(TAU * 7.0 * t)
		var s: float = clampf(lp2 * 2.2 * env * 0.7, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(s * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if not rising:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav
