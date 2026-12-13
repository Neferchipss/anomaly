class_name BossFeel
extends Node
## The D-004 boss feel layer (#564): the weight of the fight comes from the hall, not a giant mesh.
## Listens only (never changes the boss): `Events.boss_*` plus the parts' signals
## (`BossArm.attack_started(kind)`, `BossCable.cut`).
## - phase end: 1 s of slow motion (time scale ~0.3, eased, real time). Phases 1 and 2 end on
##   `boss_window` (the killing blow, not the next phase's start); Phase 3 on `boss_phase_changed(4)`.
## - hall lights: every Light3D in group `boss_hall_light` shifts toward crimson, more each phase;
##   `boss_defeated` kills the crimson, fades the lamps and the plinth's glow ring
##   (`PlinthGlowRing`, found by name) to dark and mutes the Music bus (silence); a restart of the
##   fight (`boss_started`, or a phase below 4) lights them again (#1577).
## - hall motion: Node3Ds in group `boss_rib` shift slowly (with a dust puff) while the boss lives;
##   `boss_girder` nodes sway while the core hangs (Phase 3). Visual nodes only: collision bodies
##   in these groups are ignored, so no gameplay collision moves.
## - camera shake on arm slams and cable cuts, scaled by distance, through `CameraFeel` (group
##   `camera_feel`). It follows the existing Options slider `Tune.data.impact_feel_intensity`:
##   0 % = no shake.
## The horn is `BossAudio`'s `phase_horn` (#559); this node does not duplicate it.
## All time runs through `step(real_dt)`; tests call it by hand (`auto_step = false`).

const GROUP_LIGHT := &"boss_hall_light"
const GROUP_RIB := &"boss_rib"
const GROUP_GIRDER := &"boss_girder"
const GROUP_CAMERA_FEEL := &"camera_feel"

const SLOWMO_SCALE := 0.3
const SLOWMO_S := 1.0
const SLOWMO_EASE_IN_S := 0.12
const SLOWMO_EASE_OUT_S := 0.35
## Crimson strength after phase 0..4 (intro, Strip, Climb, Cut, defeated).
const CRIMSON_BY_PHASE: Array[float] = [0.0, 0.3, 0.6, 1.0, 0.0]
const CRIMSON := Color(0.78, 0.04, 0.09)
const CRIMSON_FADE_PER_S := 1.2
## The dark after the kill (#1577): lamps and the plinth ring fade out over about 2 s.
const DARK_FADE_PER_S := 0.5
const PLINTH_RING_NAME := "PlinthGlowRing"
const BAKED_RING_PATTERN := "BakedMesh_*_m_core_glow"
const RIB_SHIFT_M := 0.6
const RIB_PERIOD_S := 14.0
const GIRDER_SWAY_DEG := 1.6
const GIRDER_PERIOD_S := 5.0
const SLAM_TRAUMA := 0.8
const CUT_TRAUMA := 0.45
const SHAKE_RANGE_M := 40.0
const SHAKE_FALLOFF_EXP := 1.5
const DUST_LIFETIME_S := 2.5
## Wake beat (boss_started): rib shudder, fast crimson, one trauma pulse.
const WAKE_S := 1.0
const WAKE_RIB_JITTER_M := 0.05
const WAKE_RIB_JITTER_HZ := 22.0
const WAKE_CRIMSON_S := 0.4
const WAKE_TRAUMA := 0.55
## Phase 3 lamp swing: damped pendulum offset, then settled.
const LAMP_SWING_M := 0.9
const LAMP_SWING_PERIOD_S := 2.6
const LAMP_SWING_DECAY_S := 2.5
const LAMP_SWING_TOTAL_S := 9.0

@export var auto_step: bool = true

var slowmo_left_s: float = 0.0
var crimson: float = 0.0
var crimson_target: float = 0.0
## 0 = the hall's own light, 1 = dark (the boss is dead).
var dark: float = 0.0
var dark_target: float = 0.0
var phase: int = 0
var boss_alive: bool = false
var last_trauma: float = 0.0
var trauma_sent_count: int = 0
var dust_count: int = 0

var _owns_time_scale: bool = false
var _clock_s: float = 0.0
var _pending_slams: Array[Dictionary] = [] # {at_s, source}
var _music_muted: bool = false
var wake_left_s: float = 0.0
var lamp_swing_t: float = -1.0 # seconds since the swing began; < 0 = at rest
var _light_pos_base: Dictionary = {} # instance id -> position
var _light_base: Dictionary = {} # Light3D instance id -> {color, energy}
var _rib_base: Dictionary = {} # instance id -> position
var _girder_base: Dictionary = {} # instance id -> rotation
var _ring_mat: BaseMaterial3D = null
var _ring_energy: float = 0.0


func _ready() -> void:
	Events.boss_started.connect(_on_boss_started)
	Events.boss_phase_changed.connect(_on_phase_changed)
	Events.boss_window.connect(_on_window)
	Events.boss_defeated.connect(_on_defeated)
	var host: Node = get_parent()
	if host != null:
		attach_parts(host)


func _exit_tree() -> void:
	if Events.boss_started.is_connected(_on_boss_started):
		Events.boss_started.disconnect(_on_boss_started)
	if Events.boss_phase_changed.is_connected(_on_phase_changed):
		Events.boss_phase_changed.disconnect(_on_phase_changed)
	if Events.boss_window.is_connected(_on_window):
		Events.boss_window.disconnect(_on_window)
	if Events.boss_defeated.is_connected(_on_defeated):
		Events.boss_defeated.disconnect(_on_defeated)
	_restore_time_scale()
	_unmute_music()
	_relight()
	_apply_crimson(0.0)
	_reset_lamps()


func _process(delta: float) -> void:
	if auto_step:
		# real time: the slow motion must not stretch its own clock
		step(delta / maxf(Engine.time_scale, 0.05))


## Finds the arms and cables under `root` and listens to them.
func attach_parts(root: Node) -> void:
	for child: Node in root.get_children():
		if child == self:
			continue
		attach_part(child)
		attach_parts(child)


func attach_part(part: Node) -> void:
	if part.has_meta(&"boss_feel_bound"):
		return
	if part is BossArm:
		part.set_meta(&"boss_feel_bound", true)
		(part as BossArm).attack_started.connect(_on_attack_started.bind(part))
	elif part is BossCable:
		part.set_meta(&"boss_feel_bound", true)
		(part as BossCable).cut.connect(_on_cable_cut.bind(part))


## True while camera shake is on (the Options "Camera shake and hit-stop" slider above 0).
func shake_enabled() -> bool:
	return Tune.data.impact_feel_intensity > 0.0


## Advances the slow motion, crimson fade, delayed slam shakes and hall motion by `real_dt`.
func step(real_dt: float) -> void:
	_clock_s += real_dt
	_step_slowmo(real_dt)
	var fade: float = CRIMSON_FADE_PER_S
	if wake_left_s > 0.0:
		fade = maxf(fade, CRIMSON_BY_PHASE[1] / WAKE_CRIMSON_S)
		wake_left_s = maxf(wake_left_s - real_dt, 0.0)
	crimson = move_toward(crimson, crimson_target, fade * real_dt)
	dark = move_toward(dark, dark_target, DARK_FADE_PER_S * real_dt)
	_apply_crimson(crimson)
	var i: int = 0
	while i < _pending_slams.size():
		if _pending_slams[i]["at_s"] <= _clock_s:
			var src: Variant = _pending_slams[i]["source"]
			_pending_slams.remove_at(i)
			if is_instance_valid(src):
				shake_from(src as Node3D, SLAM_TRAUMA)
		else:
			i += 1
	_step_hall()
	_step_lamps(real_dt)


## Time scale at `t` seconds into the slow motion (eased in, held, eased out to 1.0).
static func slowmo_scale_at(t: float) -> float:
	if t <= 0.0 or t >= SLOWMO_S:
		return 1.0
	var k: float = 1.0
	if t < SLOWMO_EASE_IN_S:
		k = smoothstep(0.0, 1.0, t / SLOWMO_EASE_IN_S)
	elif t > SLOWMO_S - SLOWMO_EASE_OUT_S:
		k = 1.0 - smoothstep(0.0, 1.0, (t - (SLOWMO_S - SLOWMO_EASE_OUT_S)) / SLOWMO_EASE_OUT_S)
	return lerpf(1.0, SLOWMO_SCALE, k)


func start_slowmo() -> void:
	slowmo_left_s = SLOWMO_S
	_owns_time_scale = true
	Hurtbox.set_base_scale(slowmo_scale_at(0.001))


## Shake scaled by the distance from `source` to the camera (full up close, none past
## `SHAKE_RANGE_M`). Does nothing with shake off.
func shake_from(source: Node3D, base_trauma: float) -> void:
	if not shake_enabled():
		return
	var dist: float = 0.0
	var feel: Node = null
	if is_inside_tree():
		feel = get_tree().get_first_node_in_group(GROUP_CAMERA_FEEL)
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null and source != null and source.is_inside_tree():
			dist = cam.global_position.distance_to(source.global_position)
	var amount: float = base_trauma * pow(clampf(1.0 - dist / SHAKE_RANGE_M, 0.0, 1.0), SHAKE_FALLOFF_EXP)
	if amount <= 0.0:
		return
	last_trauma = amount
	trauma_sent_count += 1
	if feel != null and feel.has_method(&"add_trauma"):
		feel.call(&"add_trauma", amount)


# --- events --------------------------------------------------------------------------------

func _on_boss_started(_per_phase: Array) -> void:
	boss_alive = true
	phase = 0
	_relight()
	_unmute_music()
	_reset_lamps()
	wake_left_s = WAKE_S
	crimson_target = CRIMSON_BY_PHASE[1]
	_shift_ribs()
	_wake_trauma()


func _on_phase_changed(n: int) -> void:
	var retry: bool = n == phase # a checkpoint restart re-enters the phase: nothing just ended
	phase = n
	boss_alive = n < 4
	crimson_target = CRIMSON_BY_PHASE[clampi(n, 0, 4)]
	if n < 4:
		_relight()
	if retry:
		_restore_time_scale() # a slow motion still running ends with the attempt
	elif n == 4: # phases 1 and 2 already had theirs when the window opened
		start_slowmo()
		start_slowmo()
	if n >= 1 and n <= 3:
		_shift_ribs()
	if n == 3:
		lamp_swing_t = 0.0


## A phase just ended and the damage window opens. A retry or checkpoint restore never emits this.
func _on_window(_seconds: float) -> void:
	start_slowmo()
	_shift_ribs()


func _on_defeated() -> void:
	boss_alive = false
	wake_left_s = 0.0
	_reset_lamps()
	crimson_target = 0.0
	_find_ring()
	dark_target = 1.0
	_pending_slams.clear()
	_mute_music()


func _on_attack_started(kind: StringName, arm: BossArm) -> void:
	if kind == &"slam":
		_pending_slams.append({"at_s": _clock_s + arm.tell_seconds(kind), "source": arm})


func _on_cable_cut(cable: Node3D) -> void:
	shake_from(cable, CUT_TRAUMA)


# --- slow motion ---------------------------------------------------------------------------

func _step_slowmo(real_dt: float) -> void:
	if slowmo_left_s <= 0.0:
		return
	slowmo_left_s = maxf(slowmo_left_s - real_dt, 0.0)
	if slowmo_left_s <= 0.0:
		_restore_time_scale()
	elif _owns_time_scale:
		Hurtbox.set_base_scale(slowmo_scale_at(SLOWMO_S - slowmo_left_s))


func _restore_time_scale() -> void:
	slowmo_left_s = 0.0
	if _owns_time_scale:
		Hurtbox.set_base_scale(1.0)
		_owns_time_scale = false


# --- hall ----------------------------------------------------------------------------------

func _apply_crimson(amount: float) -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(GROUP_LIGHT):
		var light := node as Light3D
		if light == null:
			continue
		var id: int = light.get_instance_id()
		if not _light_base.has(id):
			_light_base[id] = {"color": light.light_color, "energy": light.light_energy}
		var base: Dictionary = _light_base[id]
		light.light_color = (base["color"] as Color).lerp(CRIMSON, amount)
		light.light_energy = float(base["energy"]) * (1.0 + 0.5 * amount) * (1.0 - dark)
	if _ring_mat != null:
		_ring_mat.emission_energy_multiplier = _ring_energy * (1.0 - dark)


## The plinth's glow ring in the hall, found once by name (the hall scene is not edited, #1577).
func _find_ring() -> void:
	if _ring_mat != null or not is_inside_tree():
		return
	var ring := get_tree().root.find_child(PLINTH_RING_NAME, true, false) as GeometryInstance3D
	if ring == null: # the shipped hall is baked: the ring is the mesh of its glow material
		ring = get_tree().root.find_child(BAKED_RING_PATTERN, true, false) as GeometryInstance3D
	if ring == null:
		return
	var mat: BaseMaterial3D = ring.get(&"material") as BaseMaterial3D
	if mat == null:
		mat = ring.material_override as BaseMaterial3D
	if mat == null and ring is MeshInstance3D:
		# a copy on this node: the baked material is shared, and a reloaded hall must start lit
		mat = (ring as MeshInstance3D).get_active_material(0) as BaseMaterial3D
		if mat != null:
			mat = mat.duplicate() as BaseMaterial3D
			ring.material_override = mat
	if mat != null and mat.emission_enabled:
		_ring_mat = mat
		_ring_energy = mat.emission_energy_multiplier


## Back to the hall's own light at once: a restart of the fight.
func _relight() -> void:
	dark = 0.0
	dark_target = 0.0
	if _ring_mat != null:
		_ring_mat.emission_energy_multiplier = _ring_energy


func _step_hall() -> void:
	if not is_inside_tree() or not boss_alive:
		return
	var t: float = _clock_s
	var shift: float = float(clampi(phase, 0, 3)) / 3.0
	for node: Node in get_tree().get_nodes_in_group(GROUP_RIB):
		var rib := node as Node3D
		if rib == null or _is_collision(rib):
			continue
		var id: int = rib.get_instance_id()
		if not _rib_base.has(id):
			_rib_base[id] = rib.position
		var dir: float = 1.0 if (id & 1) == 0 else -1.0
		var wave: float = 0.5 + 0.5 * sin(t * TAU / RIB_PERIOD_S)
		var off := Vector3(dir * RIB_SHIFT_M * shift * wave, 0.0, 0.0)
		if wake_left_s > 0.0:
			var k: float = wake_left_s / WAKE_S
			var ph: float = float(id % 13)
			off += Vector3(sin(t * TAU * WAKE_RIB_JITTER_HZ + ph), 0.0, cos(t * TAU * WAKE_RIB_JITTER_HZ * 0.8 + ph)) * WAKE_RIB_JITTER_M * k
		rib.position = (_rib_base[id] as Vector3) + off
	if phase != 3:
		return
	for node: Node in get_tree().get_nodes_in_group(GROUP_GIRDER):
		var g := node as Node3D
		if g == null or _is_collision(g):
			continue
		var id: int = g.get_instance_id()
		if not _girder_base.has(id):
			_girder_base[id] = g.rotation
		var sway: float = deg_to_rad(GIRDER_SWAY_DEG) * sin(t * TAU / GIRDER_PERIOD_S + float(id % 7))
		g.rotation = (_girder_base[id] as Vector3) + Vector3(0.0, 0.0, sway)


func _wake_trauma() -> void:
	if not shake_enabled():
		return
	last_trauma = WAKE_TRAUMA
	trauma_sent_count += 1
	if is_inside_tree():
		var feel: Node = get_tree().get_first_node_in_group(GROUP_CAMERA_FEEL)
		if feel != null and feel.has_method(&"add_trauma"):
			feel.call(&"add_trauma", WAKE_TRAUMA)


func _lights() -> Array[Light3D]:
	var out: Array[Light3D] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(GROUP_LIGHT):
		var l := node as Light3D
		if l != null and not _is_collision(l):
			out.append(l)
	return out


func _step_lamps(real_dt: float) -> void:
	if lamp_swing_t < 0.0:
		return
	lamp_swing_t += real_dt
	if lamp_swing_t >= LAMP_SWING_TOTAL_S:
		_reset_lamps()
		return
	var env: float = exp(-lamp_swing_t / LAMP_SWING_DECAY_S)
	for l: Light3D in _lights():
		var id: int = l.get_instance_id()
		if not _light_pos_base.has(id):
			_light_pos_base[id] = l.position
		# each lamp swings on its own heading and phase, like separate chains
		var heading: float = float(id % 11) * 0.7
		var swing: float = sin(lamp_swing_t * TAU / LAMP_SWING_PERIOD_S + float(id % 5) * 0.6) * env * LAMP_SWING_M
		l.position = (_light_pos_base[id] as Vector3) + Vector3(cos(heading), 0.0, sin(heading)) * swing


func _reset_lamps() -> void:
	lamp_swing_t = -1.0
	for id: int in _light_pos_base.keys():
		var l := instance_from_id(id) as Node3D
		if l != null:
			l.position = _light_pos_base[id]
	_light_pos_base.clear()


func _shift_ribs() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(GROUP_RIB):
		var rib := node as Node3D
		if rib == null or _is_collision(rib):
			continue
		_spawn_dust(rib)


func _spawn_dust(at: Node3D) -> void:
	var dust := CPUParticles3D.new()
	dust.name = "RibDust"
	dust.amount = 24
	dust.lifetime = DUST_LIFETIME_S
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.direction = Vector3.DOWN
	dust.spread = 60.0
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 1.2
	dust.gravity = Vector3(0.0, -0.4, 0.0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.6, 2.0, 0.6)
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.5, 0.45, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	dust.mesh = mesh
	dust.emitting = true
	at.add_child(dust)
	dust_count += 1
	get_tree().create_timer(DUST_LIFETIME_S + 0.5, true, false, true).timeout.connect(dust.queue_free)


func _is_collision(n: Node) -> bool:
	var p: Node = n
	while p != null:
		if p is CollisionObject3D:
			return true
		p = p.get_parent()
	return false


# --- music ---------------------------------------------------------------------------------

func _mute_music() -> void:
	var idx: int = AudioServer.get_bus_index(&"Music")
	if idx < 0 or _music_muted:
		return
	AudioServer.set_bus_mute(idx, true)
	_music_muted = true


func _unmute_music() -> void:
	if not _music_muted:
		return
	var idx: int = AudioServer.get_bus_index(&"Music")
	if idx >= 0:
		AudioServer.set_bus_mute(idx, false)
	_music_muted = false
