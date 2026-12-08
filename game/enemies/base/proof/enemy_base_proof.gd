extends Node3D
## Four-state visual proof showcase for `EnemyBase`, `EnemyWeakpoint`, `ParryTell`, and `AttackTokenPool`.
## Displays: (1) Idle, (2) Amber `#ffb21f` Weakpoint Highlight/Flash, (3) Electric Cyan `#36f0ff`
## Parry Tell, and (4) Staggered recoil + amplified weakpoint state against the Zone 1 palette.

const SAND_FLOOR := Color(0.7569, 0.6745, 0.5686, 1.0) # #c1ac91
const TAN_TRIM := Color(0.6980, 0.5843, 0.4275, 1.0) # #b2956d
const SLATE_WALL := Color(0.3137, 0.3255, 0.3451, 1.0) # #505358
const INK_DARK := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012
const SKY_SUNSET := Color(0.8510, 0.4039, 0.2627, 1.0) # #d96743
const SKY_TEAL := Color(0.2235, 0.4902, 0.5412, 1.0) # #397d8a

const ARMOUR_CRIMSON := Color(0.7608, 0.2275, 0.4314, 1.0) # #c23a6e (Jackal Claw palette)
const ARMOUR_SHADOW := Color(0.4549, 0.1686, 0.2667, 1.0) # #742b44
const CLAW_TEAL := Color(0.2471, 0.5608, 0.5412, 1.0) # #3f8f8a
const LIMB_CHARCOAL := Color(0.1922, 0.1686, 0.1765, 1.0) # #312b2d
const WEAKPOINT_AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const PARRY_CYAN := Color(0.2118, 0.9412, 1.0, 1.0) # #36f0ff

var idle_enemy: EnemyBase
var weakpoint_enemy: EnemyBase
var parry_tell_enemy: EnemyBase
var stagger_enemy: EnemyBase
var token_pool: AttackTokenPool


func _ready() -> void:
	_build_environment()
	_build_stage()

	token_pool = AttackTokenPool.new()
	token_pool.name = "AttackTokenPool"
	add_child(token_pool)

	# Four mannequins facing +Z toward the showcase camera (`rotation_degrees.y = 180`).
	idle_enemy = _spawn_mannequin(
		"IdleEnemy",
		Vector3(-4.65, 0.0, 0.0),
		"1. IDLE",
		"AMBER WEAKPOINT READY",
		WEAKPOINT_AMBER,
		false,
	)
	weakpoint_enemy = _spawn_mannequin(
		"WeakpointEnemy",
		Vector3(-1.55, 0.0, 0.0),
		"2. WEAKPOINT HIT",
		"HOT AMBER FLASH (#FFB21F)",
		WEAKPOINT_AMBER,
		false,
	)
	parry_tell_enemy = _spawn_mannequin(
		"ParryTellEnemy",
		Vector3(1.55, 0.0, 0.0),
		"3. PARRY TELL",
		"ELECTRIC CYAN (#36F0FF)",
		PARRY_CYAN,
		true,
	)
	stagger_enemy = _spawn_mannequin(
		"StaggerEnemy",
		Vector3(4.65, 0.0, 0.0),
		"4. STAGGERED",
		"RECOIL + x5.0 WEAKPOINT",
		WEAKPOINT_AMBER,
		false,
	)

	# Configure each distinct state cleanly after `_ready()`.
	var wp_list: Array[EnemyWeakpoint] = weakpoint_enemy.get_weakpoints()
	if not wp_list.is_empty():
		wp_list[0].set_highlight_locked(true)
	_attach_weakpoint_burst_ring(weakpoint_enemy)

	parry_tell_enemy.start_parry_tell(INF)

	stagger_enemy.apply_stagger(999.0, Tune.data.enemy_stagger_weakpoint_mult)


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = SKY_TEAL
	sky_mat.sky_horizon_color = SKY_SUNSET
	sky_mat.ground_bottom_color = SLATE_WALL
	sky_mat.ground_horizon_color = SAND_FLOOR
	sky_mat.sky_curve = 0.25
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.74, 0.66, 1.0)
	env.ambient_light_energy = 0.58
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.55

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.90, 0.78, 1.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-36.0, 28.0, 0.0)
	add_child(sun)

	var cam := Camera3D.new()
	cam.name = "DefaultCamera"
	cam.position = Vector3(0.0, 2.35, 9.6)
	cam.fov = 48.0
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.35, 0.0), Vector3.UP)


func _build_stage() -> void:
	var stage := Node3D.new()
	stage.name = "Stage"
	add_child(stage)

	# Ground plane with collision extending cleanly toward the sunset horizon.
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(80.0, 1.0, 60.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	var floor_mesh := _make_box_mesh(Vector3(80.0, 1.0, 60.0), SAND_FLOOR, false)
	floor_mesh.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_mesh)
	stage.add_child(floor_body)

	# Comic ink grid strips on floor for depth and spatial scale.
	for gx: int in range(-12, 13, 2):
		var strip := _make_box_mesh(Vector3(0.05, 0.008, 22.0), TAN_TRIM, false)
		strip.position = Vector3(float(gx), 0.004, 0.0)
		stage.add_child(strip)
	for gz: int in range(-6, 9, 2):
		var strip := _make_box_mesh(Vector3(28.0, 0.008, 0.05), TAN_TRIM, false)
		strip.position = Vector3(0.0, 0.004, float(gz))
		stage.add_child(strip)

	# Backdrop scrap wall in Zone 1 slate `#505358` with bold `#141012` ink header beam.
	var back_wall := _make_box_mesh(Vector3(16.0, 5.2, 0.5), SLATE_WALL, true)
	back_wall.position = Vector3(0.0, 2.6, -2.6)
	stage.add_child(back_wall)

	var top_beam := _make_box_mesh(Vector3(16.4, 0.28, 0.72), INK_DARK, false)
	top_beam.position = Vector3(0.0, 5.22, -2.55)
	stage.add_child(top_beam)

	var title_label := Label3D.new()
	title_label.name = "HeaderLabel"
	title_label.text = "ENEMY BASE STATES — WEAKPOINT · PARRY TELL · STAGGER"
	title_label.font_size = 54
	title_label.pixel_size = 0.0075
	title_label.outline_size = 14
	title_label.outline_modulate = INK_DARK
	title_label.modulate = Color(0.98, 0.94, 0.86, 1.0)
	title_label.position = Vector3(0.0, 4.55, -2.25)
	stage.add_child(title_label)

	# Four plinth bays + dividing ribs.
	for x_pos: float in [-4.65, -1.55, 1.55, 4.65]:
		var plinth := _make_box_mesh(Vector3(2.45, 0.14, 2.2), Color(0.24, 0.23, 0.25, 1.0), true)
		plinth.position = Vector3(x_pos, 0.07, 0.0)
		stage.add_child(plinth)

	for sep_x: float in [-3.1, 0.0, 3.1]:
		var rib := _make_box_mesh(Vector3(0.22, 3.9, 0.65), Color(0.22, 0.23, 0.26, 1.0), true)
		rib.position = Vector3(sep_x, 1.95, -2.3)
		stage.add_child(rib)


func _spawn_mannequin(
	node_name: String,
	pos: Vector3,
	title_text: String,
	subtitle_text: String,
	accent_color: Color,
	attack_pose: bool,
) -> EnemyBase:
	var enemy := EnemyBase.new()
	enemy.name = node_name
	enemy.position = pos + Vector3(0.0, 0.14, 0.0)
	enemy.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	enemy.max_health = 100.0
	enemy.apply_gravity = false
	enemy.hit_center_height_m = 1.15
	enemy.stagger_indicator_height_m = 2.42

	var body_col := CollisionShape3D.new()
	body_col.name = "BodyCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.9
	body_col.shape = capsule
	body_col.position = Vector3(0.0, 0.95, 0.0)
	enemy.add_child(body_col)

	var body_hurtbox := Area3D.new()
	body_hurtbox.name = "BodyHurtbox"
	body_hurtbox.collision_layer = 4
	body_hurtbox.collision_mask = 0
	body_hurtbox.set_script(load("res://combat/hurtbox.gd"))
	var body_hb_col := CollisionShape3D.new()
	body_hb_col.shape = capsule
	body_hb_col.position = Vector3(0.0, 0.95, 0.0)
	body_hurtbox.add_child(body_hb_col)
	enemy.add_child(body_hurtbox)

	var visual := Node3D.new()
	visual.name = "Visual"
	enemy.add_child(visual)

	var body_meshes: Array[MeshInstance3D] = []

	# Chunky legs
	for side: float in [-0.24, 0.24]:
		var leg := _make_box_mesh(Vector3(0.28, 0.82, 0.30), LIMB_CHARCOAL, true)
		leg.position = Vector3(side, 0.41, 0.0)
		visual.add_child(leg)
		body_meshes.append(leg)

	# Torso & broad shoulders (Jackal Claw crimson armour palette)
	var torso := _make_box_mesh(Vector3(0.84, 0.82, 0.48), ARMOUR_CRIMSON, true)
	torso.position = Vector3(0.0, 1.18, 0.0)
	visual.add_child(torso)
	body_meshes.append(torso)

	var chest_plate := _make_box_mesh(Vector3(0.92, 0.42, 0.56), ARMOUR_SHADOW, true)
	chest_plate.position = Vector3(0.0, 1.38, -0.02)
	visual.add_child(chest_plate)
	body_meshes.append(chest_plate)

	for side: float in [-0.54, 0.54]:
		var pauldron := _make_box_mesh(Vector3(0.32, 0.32, 0.42), ARMOUR_CRIMSON, true)
		pauldron.position = Vector3(side, 1.50, 0.0)
		pauldron.rotation_degrees = Vector3(0.0, 0.0, -14.0 if side > 0.0 else 14.0)
		visual.add_child(pauldron)
		body_meshes.append(pauldron)

	# Left off-hand arm
	var left_arm := _make_box_mesh(Vector3(0.24, 0.78, 0.24), LIMB_CHARCOAL, true)
	left_arm.position = Vector3(-0.60, 1.05, -0.06)
	left_arm.rotation_degrees = Vector3(12.0, 0.0, 12.0)
	visual.add_child(left_arm)
	body_meshes.append(left_arm)

	# Right attacking claw arm (target of ParryTell)
	var right_arm_pivot := Node3D.new()
	right_arm_pivot.name = "RightArmPivot"
	right_arm_pivot.position = Vector3(0.58, 1.42, 0.0)
	if attack_pose:
		# Raised wide and forward (-Z local = toward showcase camera) for an unmistakable parry wind-up.
		right_arm_pivot.rotation_degrees = Vector3(68.0, -18.0, -34.0)
	else:
		right_arm_pivot.rotation_degrees = Vector3(16.0, 0.0, -12.0)
	visual.add_child(right_arm_pivot)

	var right_forearm := _make_box_mesh(Vector3(0.26, 0.72, 0.26), LIMB_CHARCOAL, true)
	right_forearm.position = Vector3(0.0, -0.32, 0.0)
	right_arm_pivot.add_child(right_forearm)

	var claw_blade := _make_box_mesh(Vector3(0.24, 0.54, 0.34), CLAW_TEAL, true)
	claw_blade.position = Vector3(0.0, -0.82, -0.08)
	right_arm_pivot.add_child(claw_blade)

	var parry_tell := ParryTell.new()
	parry_tell.name = "ParryTell"
	parry_tell.position = Vector3(0.0, -0.92, -0.44)
	parry_tell.glint_size_m = 0.98
	parry_tell.target_meshes = [right_forearm, claw_blade]
	right_arm_pivot.add_child(parry_tell)

	# Head & glowing amber `#ffb21f` mask weakpoint
	var head_base := _make_box_mesh(Vector3(0.44, 0.44, 0.44), LIMB_CHARCOAL, true)
	head_base.position = Vector3(0.0, 1.84, 0.02)
	visual.add_child(head_base)
	body_meshes.append(head_base)

	var weakpoint: EnemyWeakpoint = EnemyWeakpoint.create_area()
	weakpoint.name = "MaskWeakpoint"
	weakpoint.weakpoint_id = &"mask"
	weakpoint.position = Vector3(0.0, 1.85, -0.22)

	var wp_shape := CollisionShape3D.new()
	var wp_box := BoxShape3D.new()
	wp_box.size = Vector3(0.52, 0.50, 0.32)
	wp_shape.shape = wp_box
	weakpoint.add_child(wp_shape)

	var mask_mesh := _make_box_mesh(Vector3(0.48, 0.44, 0.22), WEAKPOINT_AMBER, true)
	mask_mesh.name = "MaskMesh"
	weakpoint.add_child(mask_mesh)
	weakpoint.visual_meshes = [mask_mesh]

	# Mask crest horn + dark comic eye-slit visor so the weakpoint reads as a sculpted mask.
	var crest_mesh := _make_box_mesh(Vector3(0.20, 0.22, 0.20), WEAKPOINT_AMBER, true)
	crest_mesh.name = "MaskCrest"
	crest_mesh.position = Vector3(0.0, 0.24, -0.02)
	weakpoint.add_child(crest_mesh)
	weakpoint.visual_meshes.append(crest_mesh)

	var visor_bar := _make_box_mesh(Vector3(0.38, 0.075, 0.04), INK_DARK, false)
	visor_bar.name = "MaskVisor"
	visor_bar.position = Vector3(0.0, 0.04, -0.12)
	weakpoint.add_child(visor_bar)

	visual.add_child(weakpoint)

	enemy.body_meshes = body_meshes
	enemy.visual_root_path = NodePath("Visual")
	add_child(enemy)

	# Bay labels positioned cleanly above weakpoint bursts and stagger rings.
	var title := Label3D.new()
	title.text = title_text
	title.font_size = 42
	title.pixel_size = 0.0068
	title.outline_size = 12
	title.outline_modulate = INK_DARK
	title.modulate = Color(1.0, 0.98, 0.92, 1.0)
	title.position = Vector3(pos.x, 3.74, -1.9)
	add_child(title)

	var sub := Label3D.new()
	sub.text = subtitle_text
	sub.font_size = 28
	sub.pixel_size = 0.0062
	sub.outline_size = 10
	sub.outline_modulate = INK_DARK
	sub.modulate = accent_color
	sub.position = Vector3(pos.x, 3.38, -1.9)
	add_child(sub)

	return enemy


func _attach_weakpoint_burst_ring(enemy: EnemyBase) -> void:
	# Extra comic amber hit-impact halo around the weakpoint for the frozen weakpoint-hit showcase bay.
	var burst := Node3D.new()
	burst.name = "WeakpointBurstHalo"
	burst.position = Vector3(0.0, 1.85, -0.36)

	var amber_mat := StandardMaterial3D.new()
	amber_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber_mat.albedo_color = WEAKPOINT_AMBER * 1.45

	var ink_mat := StandardMaterial3D.new()
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_mat.albedo_color = INK_DARK

	for i: int in 8:
		var angle: float = (TAU / 8.0) * float(i)
		var spike_len: float = 0.28 if (i % 2 == 0) else 0.18
		var spike := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.065, spike_len, 0.04)
		spike.mesh = box
		spike.material_override = amber_mat
		var dist: float = 0.42 + spike_len * 0.45
		spike.position = Vector3(cos(angle) * dist, sin(angle) * dist, 0.0)
		spike.rotation = Vector3(0.0, 0.0, angle - PI * 0.5)
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.add_child(spike)

		var outline := MeshInstance3D.new()
		var obox := BoxMesh.new()
		obox.size = Vector3(0.11, spike_len + 0.06, 0.025)
		outline.mesh = obox
		outline.material_override = ink_mat
		outline.position = Vector3(cos(angle) * dist, sin(angle) * dist, 0.02)
		outline.rotation = Vector3(0.0, 0.0, angle - PI * 0.5)
		outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.add_child(outline)

	var visual_node: Node = enemy.get_node_or_null("Visual")
	if visual_node != null:
		visual_node.add_child(burst)


func _make_box_mesh(size: Vector3, color: Color, with_ink_outline: bool) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	inst.mesh = box

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	mat.metallic = 0.0
	inst.set_surface_override_material(0, mat)

	if with_ink_outline:
		var ink := MeshInstance3D.new()
		ink.name = "InkHull"
		var hull := BoxMesh.new()
		hull.size = size + Vector3(0.045, 0.045, 0.045)
		ink.mesh = hull
		var ink_mat := StandardMaterial3D.new()
		ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink_mat.albedo_color = INK_DARK
		ink_mat.cull_mode = BaseMaterial3D.CULL_FRONT
		ink.material_override = ink_mat
		ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.add_child(ink)

	return inst
