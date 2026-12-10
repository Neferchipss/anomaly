class_name BossCore
extends Node3D
## The final boss's Core (contract `boss`, D-004 proposal A), greybox. Sits on the plinth wrapped in
## 4 armour petals; drops them in Phase 2 and fires parryable plasma while the player climbs to its
## 3 valves; in Phase 3 it hangs from cables, breathes flame and finally opens its iris for a Rage
## shot. Built in code under `Body` so the part is testable alone: `Petal0..3`, `Valve0..2`, `Iris`.
##
## Hang height: metres the core's base is lifted above the plinth (0 = sitting on it).
## Weakpoints are `EnemyWeakpointHurtbox` colliders (layer 3) with their own `BossPartDamageable`.

const DamageableScript := preload("res://combat/damageable.gd")
const PartDamageable := preload("res://enemies/boss/boss_part_damageable.gd")
const BoltScene := preload("res://enemies/boss/boss_plasma_bolt.tscn")
const AudioSynth := preload("res://enemies/boss/boss_core_audio.gd")

## Tells and weakpoints use the shared palette (art bible): cyan = parryable, amber = weakpoint.
const PARRY_CYAN := Color(0.2118, 0.9412, 1.0, 1.0) # #36f0ff
const AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const AMBER_EMISSION := Color(1.0, 0.4824, 0.0, 1.0) # #ff7b00
const ROAR_WHITE := Color(1.0, 0.96, 0.88, 1.0)
const SHELL_IDLE_EMISSION := Color(0.55, 0.06, 0.04, 1.0)
const WEAKPOINT_LAYER := 4
const PETAL_COUNT := 4
const VALVE_COUNT := 3
const BREATH_EYE_HEIGHT_M := 1.0
## How fast the lids snap for the breath, and how fast they open for the finish.
const IRIS_SNAP_SPEED := 20.0
const IRIS_SLOW_SPEED := 3.0
const LID_TRAVEL_M := 1.5

signal valve_destroyed(index: int)
signal iris_killed()
signal attack_started(kind: StringName)
signal petals_dropped()
## A plasma bolt left the Core (tests and the controller follow it from here).
signal bolt_fired(bolt: Node3D)
## One flame tick reached `target`.
signal breath_hit(target: Node3D)

enum State { IDLE, PLASMA_TELL, BREATH_TELL, BREATH_FLAME }

var _state: State = State.IDLE
var _state_left: float = 0.0
var _tick_left: float = 0.0
var _target: Node3D
var _breath_dir := Vector3.FORWARD
var _petals_down: bool = false
var _hang_target_m: float = 0.0
var _iris_timer: float = 0.0
var _iris_amount: float = 0.0
var _iris_dead: bool = false
var _valve_dead: Array[bool] = [false, false, false]
var _valves_enabled: bool = true
var _petal_rest: Array[Transform3D] = []
var _petal_tweens: Array[Tween] = []

var _body: Node3D
var _shell: MeshInstance3D
var _shell_mat: StandardMaterial3D
var _petals: Array[Node3D] = []
var _valves: Array[Node3D] = []
var _valve_boxes: Array[Node3D] = []
var _valve_health: Array[BossPartDamageable] = []
var _iris: Node3D
var _iris_health: BossPartDamageable
var _iris_box: Node3D
var _lid_l: MeshInstance3D
var _lid_r: MeshInstance3D
var _glow_light: OmniLight3D
var _flame: Node3D
var _chime: AudioStreamPlayer3D
var _roar: AudioStreamPlayer3D
var _amber_mat: StandardMaterial3D
var _iris_pos_local := Vector3.ZERO


func _ready() -> void:
	_build()
	set_physics_process(true)


# ---- contract API ---------------------------------------------------------------------------

## Detaches the 4 petals onto the floor ring; they fall and then lie still.
func drop_petals() -> void:
	if _petals_down:
		return
	_petals_down = true
	var ring: float = Tune.data.boss_core_petal_ring_radius_m
	for petal: Node3D in _petals:
		var from: Transform3D = petal.global_transform
		var out: Vector3 = from.origin - global_position
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else Vector3.RIGHT
		petal.reparent(self, true)
		var end_origin: Vector3 = global_position + out * ring + Vector3.UP * 0.25
		var end_basis: Basis = from.basis * Basis(Vector3.RIGHT, deg_to_rad(90.0))
		var tween: Tween = petal.create_tween()
		_petal_tweens.append(tween)
		tween.tween_method(_fall_petal.bind(petal, from, end_origin, end_basis), 0.0, 1.0,
				Tune.data.boss_core_petal_fall_s)
	petals_dropped.emit()


## `&"plasma"` or `&"breath"`. False when busy, or when there is nobody to aim at.
func attack(kind: StringName) -> bool:
	if _state != State.IDLE or _get_target() == null:
		return false
	match kind:
		&"plasma":
			_state = State.PLASMA_TELL
			_state_left = Tune.data.boss_core_plasma_tell_s
			_chime.play()
		&"breath":
			_state = State.BREATH_TELL
			_state_left = Tune.data.boss_core_breath_tell_s
			_breath_dir = _iris_global_position().direction_to(_chest_of(_get_target()))
			_roar.play()
		_:
			return false
	attack_started.emit(kind)
	return true


## Metres the core's base hangs above the plinth; it glides there.
func set_hang_height(m: float) -> void:
	_hang_target_m = maxf(m, 0.0)


func get_hang_height() -> float:
	return _body.position.y if _body != null else 0.0


## The iris takes damage for `s` seconds (and shows itself), then closes again.
func open_iris(s: float) -> void:
	if _iris_dead or s <= 0.0:
		return
	_iris_timer = s
	_iris_health.locked = false
	_iris_box.set(&"collision_layer", WEAKPOINT_LAYER)


# ---- controller API (BossController, #553) --------------------------------------------------

func petals_down() -> bool:
	return _petals_down


func is_attacking() -> bool:
	return _state != State.IDLE


func hang_height() -> float:
	return get_hang_height()


## Shows or hides the valves as targets: while off they take no damage (Phase 1, petals on).
func set_valves_enabled(on: bool) -> void:
	_valves_enabled = on
	for i: int in VALVE_COUNT:
		_valve_health[i].locked = not on or _valve_dead[i]


## The controller's per-frame call. The core ticks itself in `_physics_process`, so this does nothing.
func advance(_delta: float) -> void:
	pass


## Petals back on, valves and iris restored (checkpoint resume at the start of Phase 2).
func reset() -> void:
	for tween: Tween in _petal_tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_petal_tweens.clear()
	_petals_down = false
	for i: int in PETAL_COUNT:
		_petals[i].reparent(_body, false)
		_petals[i].transform = _petal_rest[i]
		_petals[i].visible = true
	for i: int in VALVE_COUNT:
		_valve_dead[i] = false
		_valve_health[i].max_health = Tune.data.boss_valve_hp
		_valve_boxes[i].set(&"collision_layer", WEAKPOINT_LAYER)
		_valves[i].visible = true
		var mesh: MeshInstance3D = _valves[i].get_node_or_null(^"Vent") as MeshInstance3D
		if mesh != null:
			mesh.material_override = _amber_mat
	set_valves_enabled(false)
	_iris_dead = false
	_iris_timer = 0.0
	_iris_health.max_health = Tune.data.boss_iris_hp
	_iris_health.locked = true
	_iris_box.set(&"collision_layer", 0)
	_state = State.IDLE
	_show_flame(false)
	_end_attack()


## Petals gone and valves dead without events (debug start at Phase 3).
func retire_valves() -> void:
	drop_petals()
	for i: int in VALVE_COUNT:
		_valve_dead[i] = true
		_valve_health[i].locked = true
		_valve_boxes[i].set(&"collision_layer", 0)
		_valves[i].visible = false


func kill_valve(index: int) -> void:
	if not _petals_down:
		drop_petals()
	_valve_health[index].locked = false
	_valve_health[index].apply_damage(_valve_health[index].health * 10.0, self, true)


func kill_iris() -> void:
	_iris_health.locked = false
	_iris_health.apply_damage(_iris_health.health * 10.0, self, true)


# ---- queries --------------------------------------------------------------------------------

func set_target(target: Node3D) -> void:
	_target = target


func is_iris_open() -> bool:
	return _iris_timer > 0.0 and not _iris_dead


func is_petals_dropped() -> bool:
	return _petals_down


func get_petals() -> Array[Node3D]:
	return _petals


func is_busy() -> bool:
	return _state != State.IDLE


func valves_alive() -> int:
	return _valve_dead.count(false)


func get_valve_hitbox(index: int) -> Node3D:
	return _valve_boxes[index]


func get_valve_health(index: int) -> BossPartDamageable:
	return _valve_health[index]


func get_iris_hitbox() -> Node3D:
	return _iris_box


func get_iris_health() -> BossPartDamageable:
	return _iris_health


## The hitbox of the live valve closest to `from`, or null when all three are gone.
func nearest_live_valve_hitbox(from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for i: int in VALVE_COUNT:
		if _valve_dead[i]:
			continue
		var d: float = from.distance_to(_valve_boxes[i].global_position)
		if d < best_d:
			best_d = d
			best = _valve_boxes[i]
	return best


## True when `point` is inside the flame cone locked at the start of the breath and nothing solid
## stands between it and the iris.
func is_in_breath(point: Vector3) -> bool:
	var origin: Vector3 = _iris_global_position()
	var to_point: Vector3 = point - origin
	if to_point.length() > Tune.data.boss_core_breath_range_m or to_point.length() < 0.01:
		return false
	if rad_to_deg(_breath_dir.angle_to(to_point)) > Tune.data.boss_core_breath_half_angle_deg:
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, point, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# ---- per frame ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_body.position.y = move_toward(_body.position.y, _hang_target_m,
			Tune.data.boss_core_hang_speed_mps * delta)
	_update_iris(delta)
	if _state == State.IDLE or _state == State.PLASMA_TELL:
		_turn_to_target(delta)
	match _state:
		State.PLASMA_TELL:
			_state_left -= delta
			var progress: float = 1.0 - clampf(_state_left / Tune.data.boss_core_plasma_tell_s, 0.0, 1.0)
			_set_glow(PARRY_CYAN, lerpf(0.6, 4.0, progress), lerpf(2.0, 9.0, progress))
			if _state_left <= 0.0:
				_launch_bolt()
				_end_attack()
		State.BREATH_TELL:
			_state_left -= delta
			var progress: float = 1.0 - clampf(_state_left / Tune.data.boss_core_breath_tell_s, 0.0, 1.0)
			_set_glow(ROAR_WHITE, lerpf(0.6, 4.5, progress), lerpf(2.0, 12.0, progress))
			if _state_left <= 0.0:
				_state = State.BREATH_FLAME
				_state_left = Tune.data.boss_core_breath_flame_s
				_tick_left = 0.0
				_show_flame(true)
		State.BREATH_FLAME:
			_state_left -= delta
			_tick_left -= delta
			if _tick_left <= 0.0:
				_tick_left = Tune.data.boss_core_breath_tick_s
				_breath_tick()
			if _state_left <= 0.0:
				_show_flame(false)
				_end_attack()


func _end_attack() -> void:
	_state = State.IDLE
	_state_left = 0.0
	_set_glow(SHELL_IDLE_EMISSION, 0.5, 0.0)


func _update_iris(delta: float) -> void:
	if _iris_timer > 0.0:
		_iris_timer -= delta
		if _iris_timer <= 0.0 and not _iris_dead:
			_iris_timer = 0.0
			_iris_health.locked = true
			_iris_box.set(&"collision_layer", 0)
	var wide: bool = _iris_dead or _iris_timer > 0.0 \
			or _state == State.BREATH_TELL or _state == State.BREATH_FLAME
	var speed: float = IRIS_SNAP_SPEED if (_state == State.BREATH_TELL \
			or _state == State.BREATH_FLAME) else IRIS_SLOW_SPEED
	_iris_amount = move_toward(_iris_amount, 1.0 if wide else 0.0, speed * delta)
	_lid_l.position.x = -0.7 - LID_TRAVEL_M * _iris_amount
	_lid_r.position.x = 0.7 + LID_TRAVEL_M * _iris_amount


func _turn_to_target(delta: float) -> void:
	var target: Node3D = _get_target()
	if target == null:
		return
	var flat: Vector3 = target.global_position - global_position
	flat.y = 0.0
	if flat.length() < 0.5:
		return
	# the iris is on local +Z, so facing the player means yaw = atan2(x, z) in the core's frame
	var local: Vector3 = global_transform.basis.inverse() * flat
	var want: float = atan2(local.x, local.z)
	var step: float = deg_to_rad(Tune.data.boss_core_turn_deg_s) * delta
	_body.rotation.y += clampf(angle_difference(_body.rotation.y, want), -step, step)


func _breath_tick() -> void:
	var target: Node3D = _get_target()
	if target == null or not target.has_method(&"apply_damage"):
		return
	if is_in_breath(_chest_of(target)):
		target.call(&"apply_damage", Tune.data.boss_core_breath_tick_damage, self)
		breath_hit.emit(target)


func _launch_bolt() -> void:
	var target: Node3D = _get_target()
	if target == null or get_parent() == null:
		return
	var bolt: BossPlasmaBolt = BoltScene.instantiate()
	bolt.core = self
	bolt.radius_m = Tune.data.boss_core_plasma_radius_m
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = bolt.radius_m
	sphere.height = bolt.radius_m * 2.0
	orb.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PARRY_CYAN
	mat.emission_enabled = true
	mat.emission = PARRY_CYAN
	mat.emission_energy_multiplier = 3.0
	orb.material_override = mat
	bolt.add_child(orb)
	var glow := OmniLight3D.new()
	glow.light_color = PARRY_CYAN
	glow.light_energy = 3.0
	glow.omni_range = 7.0
	bolt.add_child(glow)
	get_parent().add_child(bolt)
	bolt.attack.damage = Tune.data.boss_core_plasma_damage
	bolt.fire(self, _iris_global_position(), target, Tune.data.boss_core_plasma_speed_mps)
	bolt_fired.emit(bolt)


# ---- parts ----------------------------------------------------------------------------------

func _on_valve_died(_source: Node, _by_weakpoint: bool, index: int) -> void:
	if _valve_dead[index]:
		return
	_valve_dead[index] = true
	_valve_boxes[index].set(&"collision_layer", 0)
	var mesh: MeshInstance3D = _valves[index].get_node_or_null(^"Vent") as MeshInstance3D
	if mesh != null:
		mesh.material_override = _dark_material(Color(0.1, 0.08, 0.08))
	valve_destroyed.emit(index)


func _on_iris_died(_source: Node, _by_weakpoint: bool) -> void:
	if _iris_dead:
		return
	_iris_dead = true
	_iris_timer = 0.0
	_iris_box.set(&"collision_layer", 0)
	iris_killed.emit()


func _fall_petal(t: float, petal: Node3D, from: Transform3D, end_origin: Vector3,
		end_basis: Basis) -> void:
	if not is_instance_valid(petal):
		return
	var fall: float = t * t
	var origin := Vector3(lerpf(from.origin.x, end_origin.x, t), lerpf(from.origin.y, end_origin.y, fall),
			lerpf(from.origin.z, end_origin.z, t))
	petal.global_transform = Transform3D(from.basis.orthonormalized().slerp(end_basis.orthonormalized(), fall),
			origin)


func _get_target() -> Node3D:
	if is_instance_valid(_target):
		return _target
	if is_inside_tree():
		return get_tree().get_first_node_in_group(&"player") as Node3D
	return null


func _chest_of(node: Node3D) -> Vector3:
	return node.global_position + Vector3.UP * BREATH_EYE_HEIGHT_M


func _iris_global_position() -> Vector3:
	return _iris.global_position


func _set_glow(color: Color, shell_energy: float, light_energy: float) -> void:
	_shell_mat.emission = color
	_shell_mat.emission_energy_multiplier = shell_energy
	_glow_light.light_color = color
	_glow_light.light_energy = light_energy


func _show_flame(on: bool) -> void:
	_flame.visible = on
	if not on:
		return
	var up: Vector3 = Vector3.UP if absf(_breath_dir.y) < 0.99 else Vector3.RIGHT
	_flame.global_transform = Transform3D(Basis.looking_at(_breath_dir, up), _iris_global_position())


# ---- greybox build --------------------------------------------------------------------------

func _build() -> void:
	var radius: float = Tune.data.boss_core_body_radius_m
	var center_y: float = Tune.data.boss_core_body_center_y_m
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)

	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = Color(0.17, 0.15, 0.16)
	_shell_mat.metallic = 0.5
	_shell_mat.roughness = 0.55
	_shell_mat.emission_enabled = true
	_shell_mat.emission = SHELL_IDLE_EMISSION
	_shell_mat.emission_energy_multiplier = 0.5
	_shell = MeshInstance3D.new()
	_shell.name = "Shell"
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	_shell.mesh = sphere
	_shell.material_override = _shell_mat
	_shell.position.y = center_y
	_body.add_child(_shell)

	_amber_mat = StandardMaterial3D.new()
	_amber_mat.albedo_color = AMBER
	_amber_mat.emission_enabled = true
	_amber_mat.emission = AMBER_EMISSION
	_amber_mat.emission_energy_multiplier = 0.55

	_build_petals(radius, center_y)
	_build_valves()
	_build_iris(radius, center_y)

	_glow_light = OmniLight3D.new()
	_glow_light.name = "TellLight"
	_glow_light.position = Vector3(0.0, center_y, radius + 1.0)
	_glow_light.omni_range = 16.0
	_glow_light.light_energy = 0.0
	_body.add_child(_glow_light)

	_build_flame()
	_chime = _make_player("Chime", AudioSynth.build_chime(Tune.data.boss_core_plasma_tell_s))
	_roar = _make_player("Roar", AudioSynth.build_roar(Tune.data.boss_core_breath_tell_s))


func _build_petals(radius: float, center_y: float) -> void:
	var petal_mat := _dark_material(Color(0.24, 0.21, 0.22))
	for i: int in PETAL_COUNT:
		var yaw: float = deg_to_rad(45.0 + 90.0 * float(i))
		var pivot := Node3D.new()
		pivot.name = "Petal%d" % i
		# local +Z points out from the core, so the petal can fall outward
		pivot.position = Vector3(sin(yaw), 0.0, cos(yaw)) * (radius + 0.25) + Vector3.UP * center_y
		pivot.rotation.y = yaw
		var slab := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(4.2, radius * 1.7, 0.5)
		slab.mesh = box
		slab.material_override = petal_mat
		pivot.add_child(slab)
		_body.add_child(pivot)
		_petals.append(pivot)
		_petal_rest.append(pivot.transform)


func _build_valves() -> void:
	var ring: float = Tune.data.boss_core_valve_ring_radius_m
	var base_mat := _dark_material(Color(0.12, 0.1, 0.11))
	for i: int in VALVE_COUNT:
		var angle: float = deg_to_rad(30.0 + 120.0 * float(i))
		var valve := Node3D.new()
		valve.name = "Valve%d" % i
		valve.position = Vector3(cos(angle) * ring, Tune.data.boss_core_valve_y_m
				+ Tune.data.boss_core_valve_step_m * float(i), sin(angle) * ring)
		_body.add_child(valve)
		var health := PartDamageable.new()
		health.name = "Health"
		health.max_health = Tune.data.boss_valve_hp
		valve.add_child(health)
		health.died.connect(_on_valve_died.bind(i))
		var stem := MeshInstance3D.new()
		var stem_mesh := CylinderMesh.new()
		stem_mesh.top_radius = 0.5
		stem_mesh.bottom_radius = 0.65
		stem_mesh.height = 0.9
		stem.mesh = stem_mesh
		stem.material_override = base_mat
		stem.position.y = -0.45
		valve.add_child(stem)
		var vent := MeshInstance3D.new()
		vent.name = "Vent"
		var vent_mesh := SphereMesh.new()
		vent_mesh.radius = 0.5
		vent_mesh.height = 1.0
		vent.mesh = vent_mesh
		vent.material_override = _amber_mat
		valve.add_child(vent)
		var box: Node3D = _make_hitbox(&"valve_%d" % i, health, SphereShape3D.new(), 0.6)
		valve.add_child(box)
		_valves.append(valve)
		_valve_health.append(health)
		_valve_boxes.append(box)


func _build_iris(radius: float, center_y: float) -> void:
	_iris = Node3D.new()
	_iris.name = "Iris"
	_iris.position = Vector3(0.0, center_y, radius - 0.05)
	_body.add_child(_iris)
	_iris_health = PartDamageable.new()
	_iris_health.name = "Health"
	_iris_health.max_health = Tune.data.boss_iris_hp
	_iris_health.locked = true
	_iris.add_child(_iris_health)
	_iris_health.died.connect(_on_iris_died)
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 1.3
	disc_mesh.bottom_radius = 1.3
	disc_mesh.height = 0.2
	disc.mesh = disc_mesh
	disc.rotation_degrees.x = 90.0
	disc.material_override = _amber_mat
	_iris.add_child(disc)
	var lid_mat := _dark_material(Color(0.1, 0.09, 0.1))
	for side: int in 2:
		var lid := MeshInstance3D.new()
		lid.name = "LidL" if side == 0 else "LidR"
		var lid_mesh := BoxMesh.new()
		lid_mesh.size = Vector3(1.5, 3.0, 0.3)
		lid.mesh = lid_mesh
		lid.material_override = lid_mat
		lid.position = Vector3(-0.7 if side == 0 else 0.7, 0.0, 0.2)
		_iris.add_child(lid)
		if side == 0:
			_lid_l = lid
		else:
			_lid_r = lid
	var cylinder := CylinderShape3D.new()
	_iris_box = _make_hitbox(&"iris", _iris_health, cylinder, 1.3)
	cylinder.height = 0.3
	_iris_box.rotation_degrees.x = 90.0
	_iris_box.set(&"collision_layer", 0) # closed: nothing can hit it
	_iris.add_child(_iris_box)


func _build_flame() -> void:
	var range_m: float = Tune.data.boss_core_breath_range_m
	var base_r: float = range_m * tan(deg_to_rad(Tune.data.boss_core_breath_half_angle_deg))
	_flame = Node3D.new()
	_flame.name = "Flame"
	_flame.top_level = true
	_flame.visible = false
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = base_r
	mesh.height = range_m
	cone.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.12, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.05)
	mat.emission_energy_multiplier = 2.0
	cone.material_override = mat
	# apex (the cylinder's +Y end) at the node origin, base along -Z
	cone.rotation_degrees.x = 90.0
	cone.position.z = -range_m * 0.5
	_flame.add_child(cone)
	add_child(_flame)


## A weakpoint collider for `health` (a `StaticBody3D` carrying `EnemyWeakpointHurtbox`).
func _make_hitbox(id: StringName, health: Damageable, shape: Shape3D, size: float) -> Node3D:
	var box: Node3D = EnemyWeakpoint.create_static_body()
	box.name = "Hitbox"
	box.set(&"weakpoint_id", id)
	box.set(&"damageable", health)
	if shape is SphereShape3D:
		(shape as SphereShape3D).radius = size
	elif shape is CylinderShape3D:
		(shape as CylinderShape3D).radius = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	box.add_child(collision)
	return box


func _make_player(node_name: String, stream: AudioStream) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = node_name
	player.stream = stream
	player.bus = &"SFX"
	player.unit_size = 14.0
	player.max_distance = 80.0
	_body.add_child(player)
	return player


func _dark_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.4
	mat.roughness = 0.7
	return mat
