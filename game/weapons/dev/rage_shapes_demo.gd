extends Node3D
## Dev showcase for Task #251: live demonstration of Pistol Rage pierce (up to 3 enemies),
## Assault Rifle Rage burst (10 rounds in 0.3 s), and Volley Rage wide cone (16 pellets).
## Interactive keys: 1 = Pistol pierce bay, 2 = Rifle burst bay, 3 = Volley wide-cone bay,
## or run via `game/tools/shots/task-251.json` for deterministic proof captures.

const ENEMY_BASE_SCRIPT := preload("res://enemies/base/enemy_base.gd")
const COLOR_INK := Color(0.078, 0.063, 0.071, 1.0)
const COLOR_RAGE_RED := Color(1.0, 0.176, 0.227, 1.0)
const COLOR_CORE_WHITE := Color(1.0, 0.96, 0.86, 1.0)
const COLOR_AMBER := Color(1.0, 0.698, 0.122, 1.0)
const COLOR_BODY_CRIMSON := Color(0.76, 0.23, 0.43, 1.0)
const COLOR_BODY_SLATE := Color(0.31, 0.33, 0.35, 1.0)
const BAY_PISTOL_X := 0.0
const BAY_VOLLEY_X := 22.0
const PLAYER_Z := 5.5
const BEAM_LIFE_S := 0.55

var _bay: StringName = &"pistol"
var _pending_fire_ticks: int = -1
var _release_fire_next: bool = false
var _held_pistol: bool = false
var _held_rifle: bool = false
var _held_volley: bool = false
var _pistol_enemies: Array[Node3D] = []
var _volley_enemies: Array[Node3D] = []
var _enemy_labels: Dictionary = {} # Node3D -> Label3D
var _enemy_tags: Dictionary = {} # Node3D -> String
var _enemy_dmg: Dictionary = {} # Node3D -> float
var _enemy_hits: Dictionary = {} # Node3D -> int
var _beam_nodes: Array[Node3D] = []
var _last_hit_count: int = 0
var _last_total_damage: float = 0.0
var _ammo_before_shot: int = 0
var _ammo_after_shot: int = 0
var _max_cone_deg: float = 0.0

@onready var _player: Node3D = $Player
@onready var _camera: Camera3D = $Player/Camera
@onready var _rage: Node = $Player/Rage
@onready var _gun: Node = $Player/Camera/MultiF
@onready var _muzzle: Marker3D = $Player/Camera/MultiF/Muzzle
@onready var _banner_title: Label = %BannerTitle
@onready var _banner_detail: Label = %BannerDetail
@onready var _vfx: Node = $GunfireVfx


func _ready() -> void:
	_build_pistol_bay()
	_build_volley_bay()
	Events.hit_landed.connect(_on_hit_landed)
	Events.weapon_fired.connect(_on_weapon_fired)
	_player.set_physics_process(false)
	_place_player(BAY_PISTOL_X)
	_update_hud()


func _exit_tree() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)


func _physics_process(_delta: float) -> void:
	if _release_fire_next:
		Input.action_release(&"fire")
		_release_fire_next = false

	var want_pistol: bool = Input.is_action_pressed(&"mode_pistol")
	var want_volley: bool = Input.is_action_pressed(&"mode_volley")
	var want_rifle: bool = Input.is_action_pressed(&"mode_rifle")
	if want_pistol and not _held_pistol:
		_trigger_pistol_pierce_demo()
	elif want_volley and not _held_volley:
		_trigger_volley_wide_demo()
	elif want_rifle and not _held_rifle:
		_trigger_rifle_burst_demo()
	_held_pistol = want_pistol
	_held_volley = want_volley
	_held_rifle = want_rifle

	if _pending_fire_ticks > 0:
		_pending_fire_ticks -= 1
	elif _pending_fire_ticks == 0:
		_pending_fire_ticks = -1
		_ammo_before_shot = int(_gun.call(&"in_mag", _bay))
		Input.action_press(&"fire")
		_release_fire_next = true

	_ammo_after_shot = int(_gun.call(&"in_mag", _bay))
	_update_hud()


func _trigger_pistol_pierce_demo() -> void:
	_bay = &"pistol"
	_clear_beams()
	_reset_bay_enemies(_pistol_enemies)
	_place_player(BAY_PISTOL_X)
	_prepare_rage_shot(&"pistol")
	_pending_fire_ticks = 2


func _trigger_rifle_burst_demo() -> void:
	_bay = &"rifle"
	_clear_beams()
	_reset_bay_enemies(_pistol_enemies)
	_place_player(BAY_PISTOL_X)
	_prepare_rage_shot(&"rifle")
	_pending_fire_ticks = 2


func _trigger_volley_wide_demo() -> void:
	_bay = &"volley"
	_clear_beams()
	_reset_bay_enemies(_volley_enemies)
	_place_player(BAY_VOLLEY_X)
	_prepare_rage_shot(&"volley")
	_pending_fire_ticks = 2


func _place_player(x_pos: float) -> void:
	_player.position = Vector3(x_pos, 0.0, PLAYER_Z)
	_player.rotation = Vector3.ZERO
	_camera.rotation = Vector3.ZERO
	_player.reset_physics_interpolation()
	if _vfx != null and _vfx.has_method(&"set_muzzle"):
		_vfx.call(&"set_muzzle", _muzzle)


func _prepare_rage_shot(mode_id: StringName) -> void:
	_last_hit_count = 0
	_last_total_damage = 0.0
	_max_cone_deg = 0.0
	if bool(_rage.get(&"is_active")):
		_rage.call(&"step", Tune.data.rage_duration_s + 1.0)
	_gun.call(&"set_mode", mode_id)
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	_rage.call(&"try_activate")


func _build_pistol_bay() -> void:
	# 4 lined-up enemies along x = 0: first 3 pierced (200 each + stagger), 4th untouched!
	var z_positions: Array[float] = [1.5, -1.5, -4.5, -7.5]
	for i: int in z_positions.size():
		var tag: String = "#%d" % (i + 1)
		var is_fourth: bool = i == 3
		var enemy: Node3D = _make_enemy(
			Vector3(BAY_PISTOL_X, 0.0, z_positions[i]),
			tag,
			COLOR_BODY_SLATE if is_fourth else COLOR_BODY_CRIMSON,
		)
		_pistol_enemies.append(enemy)


func _build_volley_bay() -> void:
	# 3 enemies fanned wide across the 11 deg Rage cone at z = -2.6 (8.1 m from player):
	# normal 6 deg cone is only 0.85 m radius (misses LEFT & RIGHT), while 11 deg Rage cone is 1.57 m!
	var offsets: Array[Vector3] = [
		Vector3(BAY_VOLLEY_X - 1.45, 0.0, -2.6),
		Vector3(BAY_VOLLEY_X, 0.0, -3.4),
		Vector3(BAY_VOLLEY_X + 1.45, 0.0, -2.6),
	]
	var tags: Array[String] = ["LEFT", "CENTER", "RIGHT"]
	for i: int in offsets.size():
		var enemy: Node3D = _make_enemy(offsets[i], tags[i], COLOR_BODY_CRIMSON)
		_volley_enemies.append(enemy)

	# Reference rings on the Volley backstop (front face z = -5.5, 11.0 m from player).
	var wall_z: float = -5.5
	var dist_to_wall: float = PLAYER_Z - wall_z
	var normal_r: float = dist_to_wall * tan(deg_to_rad(Tune.data.volley_spread_deg))
	var rage_r: float = dist_to_wall * tan(deg_to_rad(Tune.data.rage_volley_spread_deg))
	_add_wall_ring(Vector3(BAY_VOLLEY_X, 1.7, wall_z + 0.04), normal_r, Color(0.95, 0.94, 0.88, 0.95), 0.045)
	_add_wall_ring(Vector3(BAY_VOLLEY_X, 1.7, wall_z + 0.05), rage_r, COLOR_RAGE_RED, 0.06)
	_add_wall_label(
		Vector3(BAY_VOLLEY_X - rage_r - 2.5, 4.1, wall_z + 0.08),
		"WHITE RING: NORMAL %.0f° CONE" % Tune.data.volley_spread_deg,
		Color(0.96, 0.95, 0.88),
	)
	_add_wall_label(
		Vector3(BAY_VOLLEY_X + rage_r + 2.2, 4.1, wall_z + 0.08),
		"RED RING: RAGE %.0f° WIDE CONE" % Tune.data.rage_volley_spread_deg,
		COLOR_AMBER,
	)


func _make_enemy(at: Vector3, tag: String, body_color: Color) -> Node3D:
	var enemy: Node3D = ENEMY_BASE_SCRIPT.new()
	enemy.set(&"max_health", 500.0)
	enemy.set(&"apply_gravity", false)
	enemy.set(&"stagger_indicator_height_m", 2.45)
	enemy.position = at

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.85, 2.2, 0.55)
	col.shape = box_shape
	col.position = Vector3(0.0, 1.1, 0.0)
	enemy.add_child(col)

	var visual := Node3D.new()
	visual.name = "Visual"
	enemy.add_child(visual)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.roughness = 0.9

	var ink_mat := StandardMaterial3D.new()
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_mat.albedo_color = COLOR_INK
	ink_mat.cull_mode = BaseMaterial3D.CULL_FRONT

	var torso := MeshInstance3D.new()
	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(0.82, 1.95, 0.52)
	torso.mesh = torso_mesh
	torso.material_override = body_mat
	torso.position = Vector3(0.0, 0.98, 0.0)
	visual.add_child(torso)

	var torso_ink := MeshInstance3D.new()
	var ink_mesh := BoxMesh.new()
	ink_mesh.size = Vector3(0.88, 2.01, 0.58)
	torso_ink.mesh = ink_mesh
	torso_ink.material_override = ink_mat
	torso_ink.position = Vector3(0.0, 0.98, 0.0)
	visual.add_child(torso_ink)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.21
	head_mesh.height = 0.42
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = COLOR_AMBER
	head_mat.emission_enabled = true
	head_mat.emission = COLOR_AMBER
	head_mat.emission_energy_multiplier = 0.6
	head.mesh = head_mesh
	head.material_override = head_mat
	head.position = Vector3(0.0, 2.15, 0.05)
	visual.add_child(head)

	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 3.1, 0.0)
	label.pixel_size = 0.0052
	label.font_size = 40
	label.outline_size = 11
	label.outline_modulate = COLOR_INK
	label.text = "%s\n500 HP" % tag
	enemy.add_child(label)

	var meshes: Array[MeshInstance3D] = [torso]
	enemy.set(&"body_meshes", meshes)
	add_child(enemy)
	_enemy_labels[enemy] = label
	_enemy_tags[enemy] = tag
	_enemy_dmg[enemy] = 0.0
	_enemy_hits[enemy] = 0
	return enemy


func _reset_bay_enemies(list: Array[Node3D]) -> void:
	for enemy: Node3D in list:
		enemy.call(&"end_stagger")
		enemy.call(&"reset_health")
		_enemy_dmg[enemy] = 0.0
		_enemy_hits[enemy] = 0
		var label: Label3D = _enemy_labels[enemy]
		var tag: String = _enemy_tags[enemy]
		label.modulate = Color(0.95, 0.93, 0.88)
		label.text = "%s\n500 HP" % tag


func _add_wall_ring(center: Vector3, radius: float, color: Color, thickness: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(radius - thickness, 0.05)
	torus.outer_radius = radius + thickness
	torus.rings = 40
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	var inst := MeshInstance3D.new()
	inst.mesh = torus
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = center
	inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(inst)


func _add_wall_label(at: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.position = at
	label.pixel_size = 0.006
	label.font_size = 42
	label.outline_size = 10
	label.outline_modulate = COLOR_INK
	label.modulate = color
	label.text = text
	add_child(label)


func _spawn_rage_beam(from: Vector3, to: Vector3, thickness: float) -> void:
	var dist: float = from.distance_to(to)
	if dist <= 0.05:
		return
	var root := Node3D.new()
	var outer := MeshInstance3D.new()
	var outer_mesh := BoxMesh.new()
	outer_mesh.size = Vector3(thickness, thickness, dist)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.albedo_color = COLOR_RAGE_RED
	outer.mesh = outer_mesh
	outer.material_override = outer_mat
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(outer)

	var core := MeshInstance3D.new()
	var core_mesh := BoxMesh.new()
	core_mesh.size = Vector3(thickness * 0.42, thickness * 0.42, dist)
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = COLOR_CORE_WHITE
	core.mesh = core_mesh
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)

	add_child(root)
	root.look_at_from_position((from + to) * 0.5, to, Vector3.UP)
	_beam_nodes.append(root)

	var impact := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = thickness * 1.9
	sphere.height = thickness * 3.8
	var impact_mat := StandardMaterial3D.new()
	impact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	impact_mat.albedo_color = COLOR_AMBER
	impact.mesh = sphere
	impact.material_override = impact_mat
	impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	impact.position = to
	add_child(impact)
	_beam_nodes.append(impact)


func _clear_beams() -> void:
	for node: Node3D in _beam_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_beam_nodes.clear()


func _on_weapon_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	pass


func _on_hit_landed(
	target: Node,
	point: Vector3,
	_normal: Vector3,
	damage: float,
	_is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	if not is_rage_shot:
		return
	_last_hit_count += 1
	_last_total_damage += damage
	var from: Vector3 = _muzzle.global_position
	var thickness: float = 0.055 if _bay == &"pistol" else 0.024
	_spawn_rage_beam(from, point, thickness)

	var dir: Vector3 = (point - _camera.global_position).normalized()
	_max_cone_deg = maxf(_max_cone_deg, rad_to_deg(dir.angle_to(Vector3.FORWARD)))

	if _enemy_labels.has(target):
		_enemy_dmg[target] = float(_enemy_dmg[target]) + damage
		_enemy_hits[target] = int(_enemy_hits[target]) + 1
		var label: Label3D = _enemy_labels[target]
		var tag: String = _enemy_tags[target]
		label.modulate = COLOR_AMBER
		label.text = "%s  -%s\nSTAGGER" % [tag, _fmt_dmg(float(_enemy_dmg[target]))]
	if _bay == &"pistol" and _pistol_enemies.size() >= 4:
		var fourth: Node3D = _pistol_enemies[3]
		if int(_enemy_hits[fourth]) == 0:
			var label4: Label3D = _enemy_labels[fourth]
			label4.modulate = Color(0.82, 0.84, 0.88)
			label4.text = "#4  500 HP\nUNTOUCHED"


func _fmt_dmg(val: float) -> String:
	if is_equal_approx(val, roundf(val)):
		return str(roundi(val))
	return "%.1f" % val


func _update_hud() -> void:
	if _bay == &"pistol":
		_banner_title.text = "PISTOL RAGE SHOT — 3-ENEMY PIERCE LINE"
		_banner_detail.text = "200 DMG EACH (500 WEAKPOINT)  ·  STAGGERS ALL 3  ·  4TH UNTOUCHED  ·  AMMO: %d -> %d (FREE)" % [
			_ammo_before_shot, _ammo_after_shot]
	elif _bay == &"volley":
		_banner_title.text = "VOLLEY RAGE SHOT — 16 PELLETS IN WIDE %.0f° CONE" % Tune.data.rage_volley_spread_deg
		_banner_detail.text = "%d PELLETS FIRED (12.5 EACH = 200 TOTAL)  ·  WIDEST %.1f° vs NORMAL %.0f°  ·  AMMO: %d -> %d (FREE)" % [
			_last_hit_count, _max_cone_deg, Tune.data.volley_spread_deg, _ammo_before_shot, _ammo_after_shot]
	else:
		_banner_title.text = "ASSAULT RIFLE RAGE SHOT — 10-ROUND 0.3s BURST"
		_banner_detail.text = "%d ROUNDS (20 DMG EACH = %s TOTAL)  ·  STAGGER + NO FALLOFF  ·  AMMO: %d -> %d (FREE)" % [
			_last_hit_count, _fmt_dmg(_last_total_damage), _ammo_before_shot, _ammo_after_shot]
