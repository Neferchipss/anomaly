class_name ClosingCinematic
extends CanvasLayer
## #2027: the 20 s closing after the boss. Inside the heart the light dies and the cables go slack; cut outside:
## the wreck goes dark, the camera pulls back over the scrapyard as dawn comes up, holds, and far away a second
## amber light wakes; then "Demo finished" drops in on a scrap-metal plate. It runs while the tree is paused (the
## ending holds it). #2297: the boss's own death now plays first, so this starts at `START_S`, in the dark hall,
## already fading to black. A click or a shot does nothing: only a held Enter, Space or pad button skips, after
## `HOLD_S`, and a small hint says so. The last picture stays up until the node is freed.

signal finished()

const CinePath := preload("res://levels/cinematics/cine_path.gd")
const DURATION_S := 20.0
## Where it starts: the boss's death has already played.
const START_S := 4.4
## Seconds a skip button is held.
const HOLD_S := 1.0
const HINT_TEXT := "Hold ENTER to skip"
const HINT_TEXT_PAD := "Hold %s to skip"
const PlateScript := preload("res://ui/ending/closing_title_plate.gd")
## The cut from inside the heart to the sky.
const CUT_S := 6.0
const SKY_PATH := "res://levels/sky/sky_dawn.webp"
const WRECK_SCENE := preload("res://levels/props/wreck_backdrop.tscn")
const YARD_CARS: Array[PackedScene] = [
	preload("res://art/props/sam3d/wreck_truck.tscn"), preload("res://art/props/sam3d/wreck_bus.tscn"),
]
const YARD_HEAP: Array[PackedScene] = [
	preload("res://art/props/sam3d/rubble_pile.tscn"), preload("res://art/props/sam3d/scrap_pile.tscn"),
	preload("res://art/props/sam3d/tyre_stack.tscn"),
]
const YARD_TREE := preload("res://art/props/sam3d/dead_tree.tscn")
const SAND_SHADER := preload("res://art/env/level1/windmill_surface.gdshader")
const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const AMBER := Color("ffb21f")
const STENCIL := preload("res://ui/kit/fonts/stencil.ttf")

const COL_CREAM := Color("f4ecdf")
const COL_INK := Color("141012")
## Inside the heart, centred on the hall's core.
const HALL_KEYS: Array = [
	[0.0, Vector3(22.0, 8.0, 4.0), Vector3(0.0, 6.0, 0.0)],
	[6.0, Vector3(15.0, 6.0, 3.0), Vector3(0.0, 4.0, 0.0)],
]
## Outside: the wreck close, then back and up over the yard.
const SKY_KEYS: Array = [
	[6.0, Vector3(6.0, 22.0, -175.0), Vector3(0.0, 48.0, -300.0)],
	[9.0, Vector3(9.0, 24.0, -160.0), Vector3(0.0, 46.0, -300.0)],
	[14.0, Vector3(30.0, 12.0, -8.0), Vector3(-48.0, 38.0, -340.0)],
	[20.0, Vector3(31.0, 12.5, -2.0), Vector3(-48.0, 38.0, -340.0)],
]
const WRECK_SPOT := Vector3(0.0, 9.0, -300.0)
const SECOND_SPOT := Vector3(-390.0, 0.0, -560.0)
const SECOND_WAKES_S := 15.2
const TITLE_S := 16.6
const THANKS_S := 17.8

var elapsed_s: float = START_S
## How long a skip button has been held, and whether it was let go since the start (a button already down at the
## kill, like a held jump, must not skip).
var hold_s: float = 0.0
var _armed: bool = false
var _hint: Label
## Which device the hint names; follows the last device used (the film eats the events before the HUD's InputDevice sees them).
var _pad_hint: bool = false
var _bar: ColorRect
var _plate: Control
var _words_base_y: float = 0.0
var _done: bool = false
var _stage: Node
var _hall_camera: Camera3D
var _previous_camera: Camera3D
var _cables: Array[Node] = []
var _cables_dropped: bool = false
## [light, its energy at the start].
var _lights: Array = []
var _glows: Array[StandardMaterial3D] = []
var _view: SubViewportContainer
var _sky_camera: Camera3D
var _environment: Environment
var _sun: DirectionalLight3D
var _wreck_mats: Array = []
var _wreck_light: StandardMaterial3D
var _wreck_halo: MeshInstance3D
var _second_light: StandardMaterial3D
var _second_halo: MeshInstance3D
var _second_wreck: Node3D
var _black: ColorRect
var _words: VBoxContainer
var _title: Label
var _thanks: Label
var _results: Label


func _init() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MouseOwner.blank(self, true) # #2357: nor over the credits that roll after it
	_pad_hint = InputGlyphs.using_gamepad(get_tree())
	get_viewport().size_changed.connect(_fit_words)
	_fit_words()


## `stage` is the boss stage; `results` is the line under the thanks (times, points).
func begin(stage: Node, results: String = "") -> void:
	_stage = stage
	_previous_camera = get_viewport().get_camera_3d()
	Flyover.hide_layers(stage.find_child("HUD", true, false))
	# The pickups on their lit pads would look like the fight is still on.
	var stations := stage.get_node_or_null(^"BossHall/SupplyStations") as Node3D
	if stations != null:
		stations.visible = false
	_hall_camera = Camera3D.new()
	_hall_camera.fov = 60.0
	stage.add_child(_hall_camera)
	_hall_camera.global_transform = CinePath.sample(HALL_KEYS, START_S)
	_cables_dropped = true # the death has snapped them
	_hall_camera.make_current()
	_collect_hall()
	_build_sky_set()
	_build_words(results)
	_apply()


func is_done() -> bool:
	return _done


## The camera transform at `t`: inside the heart before the cut, outside after it.
static func pose_at(t: float) -> Transform3D:
	return CinePath.sample(HALL_KEYS if t < CUT_S else SKY_KEYS, t)


func skip() -> void:
	if _done:
		return
	elapsed_s = DURATION_S
	if _view != null: # not begun: nothing drawn yet
		_apply()
	_finish()


## A button that skips: Enter, Space or a pad's A or Start. Mouse buttons never do.
static func skip_button_down() -> bool:
	if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_key_pressed(KEY_SPACE):
		return true
	for device: int in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(device, JOY_BUTTON_A) or Input.is_joy_button_pressed(device, JOY_BUTTON_START):
			return true
	return false


## One step of the hold: `held` says a skip button is down. Skips once it was held for `HOLD_S`.
func hold_step(dt: float, held: bool) -> void:
	if _done:
		return
	if not held:
		_armed = true
		hold_s = 0.0
	elif _armed:
		hold_s += dt
		if hold_s >= HOLD_S:
			skip()
	if _bar != null:
		_bar.size.x = 220.0 * clampf(hold_s / HOLD_S, 0.0, 1.0)


static func hint_text(gamepad: bool) -> String:
	return HINT_TEXT_PAD % InputGlyphs.pad_button_label(JOY_BUTTON_A) if gamepad else HINT_TEXT


func _input(event: InputEvent) -> void:
	if _done:
		return
	# Clicks, shots, keys and pad buttons are only eaten (the ending screen under the film is open): nothing here ends the film.
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton \
			or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	if event is InputEventJoypadButton and event.is_pressed():
		_set_pad_hint(true)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= Tune.data.look_device_axis_threshold:
			_set_pad_hint(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		_set_pad_hint(false)


func _set_pad_hint(gamepad: bool) -> void:
	_pad_hint = gamepad
	if _hint != null:
		_hint.text = hint_text(gamepad)


func _process(delta: float) -> void:
	if _done:
		return
	var step: float = minf(delta, 0.05 * maxf(1.0, Engine.time_scale))
	elapsed_s = minf(elapsed_s + step, DURATION_S)
	hold_step(step, skip_button_down())
	if _done:
		return
	if elapsed_s < CUT_S:
		if not _cables_dropped and elapsed_s > 1.6:
			_drop_cables()
		# The tree is paused: the cables' own clock is stepped from here.
		for cable: Node in _cables:
			if is_instance_valid(cable):
				cable.call(&"advance", step)
	_apply()
	if elapsed_s >= DURATION_S:
		_finish()


func _finish() -> void:
	_done = true
	finished.emit()


func _apply() -> void:
	var t: float = elapsed_s
	var inside: bool = t < CUT_S
	_view.visible = not inside
	# The sky is drawn only while it shows.
	(_view.get_child(0) as SubViewport).render_target_update_mode = \
			SubViewport.UPDATE_DISABLED if inside else SubViewport.UPDATE_ALWAYS
	if inside:
		_hall_camera.global_transform = pose_at(t)
		var alive: float = 1.0 - smoothstep(1.0, 5.0, t)
		for pair: Array in _lights:
			if is_instance_valid(pair[0]):
				(pair[0] as Light3D).light_energy = pair[1] * alive
		for glow: StandardMaterial3D in _glows:
			glow.emission_energy_multiplier = 1.5 * alive
			glow.albedo_color = Color(0.12, 0.07, 0.07).lerp(Color(1.0, 0.28, 0.16), alive)
		_black.color.a = smoothstep(4.4, CUT_S - 0.05, t)
		return
	_black.color.a = 1.0 - smoothstep(CUT_S, CUT_S + 0.7, t)
	_sky_camera.global_transform = pose_at(t)
	var dawn: float = smoothstep(9.0, 14.5, t)
	_environment.background_energy_multiplier = lerpf(0.12, 1.0, dawn)
	_environment.ambient_light_energy = lerpf(0.18, 0.75, dawn)
	_environment.fog_light_color = Color(0.11, 0.09, 0.14).lerp(Color(0.82, 0.56, 0.44), dawn)
	_sun.light_energy = lerpf(0.08, 1.0, dawn)
	# The wreck goes dark: its core and embers cool to ink.
	var live: float = 1.0 - smoothstep(6.9, 8.8, t)
	for entry: Array in _wreck_mats:
		var mat: ShaderMaterial = entry[0]
		var night: float = lerpf(0.45, 1.0, dawn)
		var cold: Color = Color(entry[1]) * night if entry[3] == false else Color("2b1617").lerp(Color(entry[1]), live)
		var cold_shadow: Color = Color(entry[2]) * night if entry[3] == false else Color("2b1617").lerp(Color(entry[2]), live)
		mat.set_shader_parameter(&"lit_color", cold)
		mat.set_shader_parameter(&"shadow_color", cold_shadow)
	_set_light(_wreck_light, _wreck_halo, live)
	var wake: float = smoothstep(SECOND_WAKES_S, SECOND_WAKES_S + 1.0, t)
	# It catches once, gutters, and holds.
	if t > SECOND_WAKES_S + 0.35 and t < SECOND_WAKES_S + 0.55:
		wake *= 0.25
	_set_light(_second_light, _second_halo, wake)
	# Its own heart starts with the light.
	_second_wreck.call(&"set_alive", wake > 0.0)
	_title.modulate.a = smoothstep(TITLE_S, TITLE_S + 0.8, t)
	_thanks.modulate.a = smoothstep(THANKS_S, THANKS_S + 0.8, t)
	_results.modulate.a = _thanks.modulate.a
	_animate_title(t)


## The title plate drops, bounces and throws sparks; "Thanks for playing" comes after it has landed.
func _animate_title(t: float) -> void:
	var slam: float = t - TITLE_S
	_plate.set(&"slam_s", slam if slam > -0.05 else -1.0)
	var drop: float = PlateScript.drop_offset(slam) if slam >= 0.0 else 0.0
	var view_h: float = get_viewport().get_visible_rect().size.y
	_words.position.y = _words_base_y - drop * view_h * 0.5
	# the words ride the plate: fully there from the first frame of the drop, no fade
	_title.modulate.a = 1.0 if slam >= 0.0 else 0.0
	_title.pivot_offset = _title.size * 0.5
	_title.rotation = deg_to_rad(-1.2) * (1.0 - smoothstep(0.0, 1.4, slam)) if slam >= 0.0 else 0.0
	var shake: float = maxf(0.0, 1.0 - slam / 0.9) if slam >= 0.4 else 0.0
	_title.position.x = sin(slam * 90.0) * 7.0 * shake


func _set_light(core: StandardMaterial3D, halo: MeshInstance3D, amount: float) -> void:
	# A dead lamp is nothing at all, not a dark ball.
	(halo.get_meta(&"ball") as MeshInstance3D).visible = amount > 0.01
	core.emission_energy_multiplier = 4.0 * amount
	core.albedo_color = Color("2b1617").lerp(AMBER, amount)
	halo.visible = amount > 0.01
	(halo.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.6, 0.12, amount)


func _collect_hall() -> void:
	# `owned` off: the Heart and its cables are spawned in code.
	for node: Node in _stage.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if light.light_energy > 0.0:
			_lights.append([light, light.light_energy])
	for node: Node in _stage.find_children("BakedMesh_*core_glow*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var source := mesh.get_active_material(0) as StandardMaterial3D
		if source != null:
			var glow := source.duplicate() as StandardMaterial3D
			mesh.set_surface_override_material(0, glow)
			_glows.append(glow)
	for node: Node in _stage.find_children("*", "Node3D", true, false):
		if node is BossCable:
			_cables.append(node)


func _drop_cables() -> void:
	_cables_dropped = true
	for cable: Node in _cables:
		if is_instance_valid(cable):
			# The fight has already cut or retired them: hang them again so they are seen to fall.
			cable.call(&"reset")
			cable.call(&"retire")


func _build_sky_set() -> void:
	_view = SubViewportContainer.new()
	_view.name = "Sky"
	_view.stretch = true
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	_view.add_child(viewport)

	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	if ResourceLoader.exists(SKY_PATH):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = load(SKY_PATH) as Texture2D
		sky.sky_material = panorama
	else:
		var dawn_sky := ProceduralSkyMaterial.new()
		dawn_sky.sky_top_color = Color(0.22, 0.49, 0.54)
		dawn_sky.sky_horizon_color = Color(0.85, 0.4, 0.26)
		dawn_sky.ground_horizon_color = Color(0.76, 0.67, 0.57)
		dawn_sky.ground_bottom_color = Color(0.45, 0.34, 0.28)
		sky.sky_material = dawn_sky
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.86, 0.76, 0.66)
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_depth_begin = 200.0
	_environment.fog_depth_end = 1400.0
	_environment.fog_sky_affect = 0.0
	_environment.glow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = _environment
	viewport.add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(-55.0), 0.0)
	_sun.light_color = Color(1.0, 0.78, 0.58)
	viewport.add_child(_sun)
	_sky_camera = Camera3D.new()
	_sky_camera.fov = 58.0
	_sky_camera.far = 9000.0
	viewport.add_child(_sky_camera)
	_sky_camera.make_current()

	build_yard(viewport, 0.0, Rect2(-160.0, -265.0, 300.0, 302.0), 640)
	var wreck: Node3D = _add_wreck(viewport, WRECK_SPOT, 0.4)
	_collect_wreck_mats(wreck)
	var heart: Array = _add_light(viewport, WRECK_SPOT + Vector3(0.5, 29.0, 16.0), 1.8)
	_wreck_light = heart[0]
	_wreck_halo = heart[1]
	_second_wreck = _add_wreck(viewport, SECOND_SPOT, 0.2)
	_second_wreck.call(&"set_alive", false)
	var second: Array = _add_light(viewport, SECOND_SPOT + Vector3(18.0, 19.0, 24.0), 4.5)
	_second_light = second[0]
	_second_halo = second[1]


func _add_wreck(parent: Node, spot: Vector3, sky_share: float) -> Node3D:
	var wreck := WRECK_SCENE.instantiate() as Node3D
	wreck.set(&"scale_factor", sky_share)
	wreck.position = spot
	parent.add_child(wreck)
	return wreck


## The wreck's own materials, with their colours at the start and whether they are its glow.
func _collect_wreck_mats(wreck: Node) -> void:
	for node: Node in wreck.find_children("*", "MeshInstance3D", true, false):  # the glb is loaded in code
		var mesh := node as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var mat := mesh.get_surface_override_material(i) as ShaderMaterial
			if mat == null:
				continue
			var lit: Color = mat.get_shader_parameter(&"lit_color")
			var shadow: Color = mat.get_shader_parameter(&"shadow_color")
			_wreck_mats.append([mat, lit, shadow, lit.r > 0.6])


## An amber lamp with a soft halo: [its material, the halo].
func _add_light(parent: Node, spot: Vector3, radius: float) -> Array:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = AMBER
	mat.disable_fog = true
	mat.no_depth_test = true
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.material = mat
	ball.mesh = sphere
	ball.position = spot
	parent.add_child(ball)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.9))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	var glow := GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	var soft := StandardMaterial3D.new()
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	soft.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	soft.albedo_texture = glow
	soft.disable_fog = true
	soft.no_depth_test = true
	var halo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 12.0
	halo.mesh = quad
	halo.material_override = soft
	halo.position = spot
	parent.add_child(halo)
	halo.set_meta(&"ball", ball)
	return [mat, halo]


## Sand at height `y` with `count` heaps of scrap in `area` (x, z), none inside `keep_clear`; placed the same way
## every time. The flyover lays the same yard under Level 1.
static func build_yard(parent: Node, y: float, area: Rect2, count: int, keep_clear: Array[Rect2] = []) -> void:
	var sand := ShaderMaterial.new()
	sand.shader = SAND_SHADER
	sand.set_shader_parameter(&"surface_kind", 3)
	L1Detail.apply_windmill_greybox(sand)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(16000.0, 16000.0)
	plane.material = sand
	ground.mesh = plane
	ground.position.y = y
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	# A breaker's yard: cars parked side by side in short rows with lanes between, and heaps where a row ends.
	var laid: int = 0
	var z: float = area.position.y + 8.0
	while z < area.end.y and laid < count:
		var x: float = area.position.x + rng.randf_range(0.0, 16.0)
		while x < area.end.x and laid < count:
			var cars: int = rng.randi_range(3, 6)
			var yaw: float = rng.randf_range(-0.12, 0.12) + (PI if rng.randf() < 0.5 else 0.0)
			var row_z: float = z + rng.randf_range(-3.0, 3.0)
			for i: int in cars:
				laid += _lay(parent, YARD_CARS[0 if rng.randf() < 0.86 else 1], Vector3(x, y, row_z + rng.randf_range(-0.8, 0.8)),
						yaw + rng.randf_range(-0.08, 0.08), rng.randf_range(1.15, 1.35), keep_clear)
				x += rng.randf_range(4.6, 5.6)
			x += 4.0
			for i: int in 3:
				var off := Vector3(rng.randf_range(-3.5, 3.5), 0.0, rng.randf_range(-3.5, 3.5)) if i > 0 else Vector3.ZERO
				laid += _lay(parent, YARD_HEAP[rng.randi_range(0, YARD_HEAP.size() - 1)], Vector3(x, y, row_z) + off,
						rng.randf_range(0.0, TAU), rng.randf_range(2.4, 3.4) if i == 0 else rng.randf_range(1.1, 1.8), keep_clear)
			if rng.randf() < 0.2:
				laid += _lay(parent, YARD_TREE, Vector3(x + 5.0, y, row_z + 7.0), rng.randf_range(0.0, TAU), 2.2, keep_clear)
			x += rng.randf_range(12.0, 24.0)
		z += rng.randf_range(15.0, 21.0)


## 1 when the piece was placed, 0 when the spot must stay clear.
static func _lay(parent: Node, scene: PackedScene, at: Vector3, yaw: float, size: float, keep_clear: Array[Rect2]) -> int:
	if keep_clear.any(func(rect: Rect2) -> bool: return rect.has_point(Vector2(at.x, at.z))):
		return 0
	var piece := scene.instantiate() as Node3D
	piece.position = at
	piece.rotation.y = yaw
	piece.scale = Vector3.ONE * size
	parent.add_child(piece)
	return 1


func _build_words(results: String) -> void:
	_black = ColorRect.new()
	_black.name = "Black"
	_black.color = Color(0.0, 0.0, 0.0, 0.0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_plate = PlateScript.new()
	_plate.name = "Plate"
	add_child(_plate)
	var box := VBoxContainer.new()
	_words = box
	box.name = "Words"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_title = _add_line(box, "Title", "Demo finished", 92)
	# room for the plate's border and shadow above the next line
	var gap := Control.new()
	gap.custom_minimum_size.y = PlateScript.PAD.y * 2.0
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	_thanks = _add_line(box, "Thanks", "Thanks for playing", 44)
	_title.add_theme_font_override(&"font", STENCIL)
	_thanks.add_theme_font_override(&"font", STENCIL)
	_results = _add_line(box, "Results", results, 20)
	_plate.set(&"target", _title)
	_hint = Label.new()
	_hint.name = "SkipHint"
	_hint.text = hint_text(_pad_hint)
	_hint.add_theme_font_size_override(&"font_size", 18)
	_hint.add_theme_color_override(&"font_color", COL_CREAM)
	_hint.add_theme_color_override(&"font_outline_color", COL_INK)
	_hint.add_theme_constant_override(&"outline_size", 5)
	_hint.modulate.a = 0.8
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_bar = ColorRect.new()
	_bar.name = "SkipBar"
	_bar.color = COL_CREAM
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size = Vector2(0.0, 5.0)
	add_child(_bar)
	_fit_words()


## The project has no stretch mode (#2249): the words keep their 1080p proportions on bigger windows.
func _fit_words() -> void:
	if _words == null or not is_inside_tree():
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var k: float = maxf(1.0, minf(view.x / 1920.0, view.y / 1080.0))
	# Below the horizon: the second light stays in clear sight.
	_words.scale = Vector2(k, k)
	_words_base_y = view.y * 0.56
	_words.position = Vector2(0.0, _words_base_y)
	if _hint != null:
		_hint.position = Vector2(48.0, view.y - 74.0)
		_bar.position = Vector2(48.0, view.y - 40.0)
	_words.size = Vector2(view.x, view.y * 0.44) / k


func _add_line(box: VBoxContainer, line_name: String, text: String, size_px: int) -> Label:
	var label := Label.new()
	label.name = line_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", size_px)
	label.add_theme_color_override(&"font_color", COL_CREAM)
	label.add_theme_color_override(&"font_outline_color", COL_INK)
	label.add_theme_constant_override(&"outline_size", maxi(6, size_px / 6))
	label.modulate.a = 0.0
	box.add_child(label)
	return label
