class_name ShaderWarmup
extends CanvasLayer
## Comic "LOADING" cover that draws every material a level will need, once, before the player sees it
## (#788). The Compatibility renderer compiles each shader variant on its first draw, which froze the
## first shot, hit and explosion. `go_to_level` replaces a bare `change_scene_to_file`.

const ArenaScript := preload("res://levels/arena/arena.gd")
const SCENE_PATH := "res://core/shader_warmup.tscn"
const VFX_SHADER_DIR := "res://shaders/vfx"
## Materials drawn per step: each step stays on screen for `FRAMES_PER_BATCH` frames.
const BATCH := 32
const FRAMES_PER_BATCH := 2
const FADE_SEC := 0.25
const COLUMNS := 8
const QUAD_SIZE := 0.05
const QUAD_DEPTH := 0.5
## How far ahead of the camera the enemies and effects are drawn (behind the cover).
const STAGE_DEPTH := 6.0

## Scenes that first appear mid-fight: loaded, built once behind the cover and kept in memory (#2080).
## `tests/test_warmup_list.gd` fails for a new scene under `res://vfx` that is not here or in
## `DRAWN_WITH_LEVEL`. The entrances (`hero_shot.tscn`) of the level's enemies are added by `warm_scenes`.
const EFFECT_SCENES: Array[String] = [
	"res://vfx/skills/comet_shockwave.tscn",
	"res://vfx/skills/deadeye_pierce.tscn",
	"res://vfx/skills/deadeye_streak.tscn",
	"res://vfx/skills/domino_ripple.tscn",
	"res://vfx/skills/second_round_glint.tscn",
	"res://vfx/rage/rage_burst_vfx.tscn",
	"res://player/abilities/satchel_charge.tscn",
	"res://enemies/scrap_kite/kite_harpoon.tscn",
	"res://enemies/boss/boss_plasma_bolt.tscn",
	"res://pickups/ammo_rifle_pickup.tscn",
	"res://pickups/ammo_volley_pickup.tscn",
	"res://pickups/health_small.tscn",
	"res://pickups/satchel_pickup.tscn",
]
## Effect scenes the warm-up already draws because they are in the tree it walks -> where they are.
const DRAWN_WITH_LEVEL: Dictionary = {
	"res://vfx/comic_words/break_fx.tscn": "child of CombatAudio, on CombatFx",
	"res://vfx/explosion/explosion_vfx.tscn": "CombatFx",
	"res://vfx/gore/gore_vfx.tscn": "CombatFx",
	"res://vfx/grapple/grapple_fx.tscn": "CombatFx",
	"res://vfx/gunfire/gunfire_vfx.tscn": "CombatFx",
	"res://vfx/rage/rage_overlay.tscn": "CombatFx",
	"res://vfx/hit_direction/hit_direction.tscn": "the HUD",
	"res://vfx/parry/parry_feedback.tscn": "the HUD",
	"res://vfx/impact_feel/camera_feel.tscn": "the player",
	"res://vfx/landing/landing_dust.tscn": "the level scenes",
}
## Screen shaders that are hidden until their moment. Canvas pipelines compile on the first draw too.
const CANVAS_SHADERS: Array[String] = [
	"res://shaders/comic/canvas_vfx_grapple_speedlines.gdshader",
	"res://shaders/comic/canvas_vfx_parry_panel.gdshader",
	"res://shaders/comic/canvas_vfx_rage_dash.gdshader",
	"res://shaders/comic/canvas_vfx_rage_overlay.gdshader",
	"res://vfx/low_health/low_health_vignette.gdshader",
	"res://ui/hud/low_health_edge.gdshader",
	"res://ui/cinematic/comic_break.gdshader",
	"res://systems/bad_ideas/ink_only.gdshader",
]

## Tests and tools set this to false to load levels with a bare scene change.
static var enabled: bool = true
## path -> what the warm-up loaded. Held so a mid-fight `load` is instant: freeing the helpers would
## otherwise drop the last reference to an enemy's model and the next spawn would read it from disk.
static var _held: Dictionary = {}

## Every material the last `warm_up` drew (Material -> true).
var drawn: Dictionary = {}

var _running: bool = false
var _tips: Array[Dictionary] = []
var _tip_index: int = 0

@onready var _bar: ProgressBar = %Progress
@onready var _panel: Control = $Panel
@onready var _level_label: Label = %LevelNumber
@onready var _name_label: Label = %LevelName
@onready var _tip_label: Label = %Tagline
@onready var _tip_timer: Timer = %TipTimer
@onready var _device: Node = %InputDevice


func _ready() -> void:
	# This tracker only serves the tips. In the group, the level's pause, death and level-clear hints
	# would follow it instead of the HUD's, and it is freed when the load ends.
	_device.remove_from_group(&"input_device")
	_tip_timer.timeout.connect(next_tip)
	_device.connect(&"changed", _show_tip.unbind(1))


## Shows the tips for `owned` tools in a random order, a new one each time `TipTimer` fires.
## `gamepad` is the device that started the load; later input on the cover updates it.
func start_tips(owned: Array[StringName], gamepad: bool) -> void:
	_device.set(&"using_gamepad", gamepad)
	_tips = (load(LoadingTips.DATA_PATH) as LoadingTips).available(owned)
	_tips.shuffle()
	_tip_index = 0
	_show_tip()
	_tip_timer.start()


func next_tip() -> void:
	if not _tips.is_empty():
		_tip_index = (_tip_index + 1) % _tips.size()
		_show_tip()


func _show_tip() -> void:
	if not _tips.is_empty():
		_tip_label.text = LoadingTips.format(_tips[_tip_index]["text"], _device.get(&"using_gamepad"))


static func should_run() -> bool:
	return enabled and DisplayServer.get_name() != "headless"


## Changes to `path` behind the loading panel (see `SceneLoader`). Headless or disabled: a bare scene change.
static func go_to_level(tree: SceneTree, path: String) -> Error:
	var loader: Node = tree.root.get_node_or_null(^"SceneLoader")
	if loader == null or not should_run():
		return tree.change_scene_to_file(path)
	return loader.call(&"go", path)


## Every spatial material under `root`, `next_pass` chains included.
## Material -> true when it is drawn instanced (MultiMesh or particles).
static func collect_materials(root: Node, into: Dictionary = {}) -> Dictionary:
	if root is MeshInstance3D:
		var instance := root as MeshInstance3D
		if instance.mesh != null:
			for i: int in range(instance.mesh.get_surface_count()):
				_add_material(into, instance.get_surface_override_material(i), false)
			_add_mesh(into, instance.mesh, false)
	elif root is MultiMeshInstance3D:
		var multimesh: MultiMesh = (root as MultiMeshInstance3D).multimesh
		if multimesh != null:
			_add_mesh(into, multimesh.mesh, true)
	elif root is CPUParticles3D:
		_add_mesh(into, (root as CPUParticles3D).mesh, true)
	elif root is GPUParticles3D:
		for i: int in range((root as GPUParticles3D).draw_passes):
			_add_mesh(into, (root as GPUParticles3D).get_draw_pass_mesh(i), true)
	elif root is CSGShape3D:
		_add_material(into, root.get(&"material") as Material, false)
	if root is GeometryInstance3D:
		var geometry := root as GeometryInstance3D
		var instanced: bool = root is MultiMeshInstance3D or root is CPUParticles3D or root is GPUParticles3D
		_add_material(into, geometry.material_override, instanced)
		_add_material(into, geometry.material_overlay, instanced)
	for child: Node in root.get_children(true):
		collect_materials(child, into)
	return into


## Each distinct enemy scene the waves of every arena under `level` spawn.
static func enemy_scenes(level: Node, into: Array[PackedScene] = []) -> Array[PackedScene]:
	if level is ArenaScript:
		for wave: Resource in (level as ArenaScript).waves:
			if wave == null:
				continue
			for entry: Resource in wave.get(&"spawns"):
				if entry != null and entry.call(&"is_valid"):
					var scene: PackedScene = entry.get(&"enemy_scene")
					if not into.has(scene):
						into.append(scene)
	for child: Node in level.get_children():
		enemy_scenes(child, into)
	return into


## Everything the warm-up builds for `level` besides its enemies: the effects, and the entrance of each
## enemy the player has not met (`codex` null = every enemy's).
static func warm_scenes(level: Node, codex: Node = null) -> Array[String]:
	var paths: Array[String] = EFFECT_SCENES.duplicate()
	for scene: PackedScene in enemy_scenes(level):
		var shot: String = scene.resource_path.get_base_dir() + "/hero_shot.tscn"
		if paths.has(shot) or not ResourceLoader.exists(shot):
			continue
		var id: StringName = CodexEntries.id_for_scene(scene.resource_path)
		if codex == null or not codex.call(&"has_seen", id):
			paths.append(shot)
	return paths


## Keeps the scene of every instanced node under `root` loaded.
static func _hold(root: Node) -> void:
	var path: String = root.scene_file_path
	if not path.is_empty() and not _held.has(path) and ResourceLoader.exists(path):
		_held[path] = load(path)
	for child: Node in root.get_children(true):
		_hold(child)


static func _add_mesh(into: Dictionary, mesh: Mesh, instanced: bool) -> void:
	if mesh == null:
		return
	for i: int in range(mesh.get_surface_count()):
		_add_material(into, mesh.surface_get_material(i), instanced)


static func _add_material(into: Dictionary, material: Material, instanced: bool) -> void:
	var next: Material = material
	while next != null:
		var shader_material := next as ShaderMaterial
		var spatial: bool = next is BaseMaterial3D or (shader_material != null
				and shader_material.shader != null
				and shader_material.shader.get_mode() == Shader.MODE_SPATIAL)
		if spatial:
			into[next] = instanced or bool(into.get(next, false))
		next = next.next_pass


## Draws everything `level` can show, then frees its helpers. The cover itself stays.
func warm_up(level: Node) -> void:
	var tree: SceneTree = get_tree()
	var helpers := Node3D.new()
	helpers.name = "WarmupHelpers"
	add_child(helpers)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		camera = Camera3D.new()
		helpers.add_child(camera)
		camera.make_current()
	var view: Transform3D = camera.global_transform
	var stage: Vector3 = view * Vector3(0.0, -1.0, -STAGE_DEPTH)

	var lamp := OmniLight3D.new()
	helpers.add_child(lamp)
	lamp.global_position = view.origin
	lamp.omni_range = STAGE_DEPTH * 2.0
	if not _has_sun(tree.root):
		var sun := DirectionalLight3D.new()
		sun.shadow_enabled = true
		sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
		helpers.add_child(sun)

	var scenes: Array[String] = warm_scenes(level, tree.root.get_node_or_null(^"EnemyCodex"))
	var was_muted: bool = AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)

	var materials: Dictionary = collect_materials(level)
	var combat_fx: Node = tree.root.get_node_or_null(^"CombatFx")
	if combat_fx != null:
		collect_materials(combat_fx, materials)
	for scene: PackedScene in enemy_scenes(level):
		var enemy: Node = scene.instantiate()
		if enemy == null:
			continue
		enemy.set_meta(&"prewarm", true)
		# Disabled: no AI, no attack tokens, no audio. It only draws (as in the arena prewarm, #787).
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		helpers.add_child(enemy)
		if enemy.is_in_group(&"enemy"):
			enemy.remove_from_group(&"enemy")
		if enemy is Node3D:
			(enemy as Node3D).global_position = stage
		collect_materials(enemy, materials)
		_hold(enemy)

	# One at a time on this thread: queued on threads, effects that share `skill_fx.gd` failed to parse.
	var shots: Dictionary[String, Node3D] = {}
	for path: String in scenes:
		var packed: PackedScene = _held.get(path) as PackedScene
		if packed == null:
			packed = load(path) as PackedScene
		if packed == null:
			continue
		_held[path] = packed
		var node: Node = packed.instantiate()
		node.process_mode = Node.PROCESS_MODE_DISABLED
		helpers.add_child(node)
		if node is Node3D:
			(node as Node3D).global_position = stage
		collect_materials(node, materials)
		_hold(node)
		if path.ends_with("/hero_shot.tscn") and node is Node3D:
			shots[path] = node as Node3D
	# An entrance brings its own camera: the tiles are drawn from the level's.
	camera.make_current()
	_draw_canvas(helpers)

	var draws: Array[Array] = []
	for material: Material in materials:
		draws.append([material, materials[material]])
	for material: ShaderMaterial in _vfx_materials():
		draws.append([material, false])
		draws.append([material, true])

	var effects: Array[Node] = _fire_effects(combat_fx, helpers, stage, -view.basis.z)

	var quad := QuadMesh.new()
	quad.size = Vector2(QUAD_SIZE, QUAD_SIZE)
	drawn = {}
	# Fill only what is left of the bar, so it never runs backwards after a load.
	var from: float = _bar.value
	for start: int in range(0, draws.size(), BATCH):
		var batch := Node3D.new()
		helpers.add_child(batch)
		batch.global_transform = view
		for i: int in range(start, mini(start + BATCH, draws.size())):
			var cell: int = i - start
			var tile: GeometryInstance3D = _make_tile(quad, draws[i][1])
			tile.material_override = draws[i][0]
			batch.add_child(tile)
			@warning_ignore("integer_division")
			var row: int = cell / COLUMNS
			tile.position = Vector3((cell % COLUMNS - (COLUMNS - 1) * 0.5) * QUAD_SIZE * 1.2,
					(row - 1.5) * QUAD_SIZE * 1.2, -QUAD_DEPTH)
			drawn[draws[i][0]] = true
		for _frame: int in range(FRAMES_PER_BATCH):
			await tree.process_frame
		batch.free()
		_bar.value = lerpf(from, 100.0, float(mini(start + BATCH, draws.size())) / draws.size())

	for effect: Node in effects:
		effect.call(&"clear_all")
	AudioServer.set_bus_mute(0, was_muted)
	# The entrances built above are the ones the intro will cut to: building one again mid-fight
	# froze the game for 100-200 ms (#2165).
	var intro: Node = tree.get_first_node_in_group(&"enemy_intro")
	if intro != null:
		for path: String in shots:
			intro.call(&"adopt_shot", path, shots[path])
	helpers.free()


func _input(_event: InputEvent) -> void:
	# No pausing, shooting or clicking through the cover.
	if _running:
		get_viewport().set_input_as_handled()


func set_active(active: bool) -> void:
	_running = active


func set_progress(fraction: float) -> void:
	_bar.value = 100.0 * clampf(fraction, 0.0, 1.0)


## Fills the number and name labels. `info` is {number, name} or empty.
func show_level(info: Dictionary) -> void:
	_level_label.text = "LEVEL %d" % int(info["number"]) if info.has("number") else ""
	_name_label.text = String(info.get("name", "")).to_upper()


## Fades the panel in from clear.
func fade_in() -> void:
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_panel.modulate.a = 0.0
	tween.tween_property(_panel, "modulate:a", 1.0, FADE_SEC)
	await tween.finished
	# One more frame so the panel is drawn before the thread starts.
	await get_tree().process_frame


## One small rect per screen shader, behind the panel (children of `helpers` draw before it).
func _draw_canvas(helpers: Node) -> void:
	var layer := Control.new()
	add_child(layer)
	move_child(layer, 0)
	for path: String in CANVAS_SHADERS:
		var shader: Shader = load(path) as Shader
		if shader == null:
			continue
		_held[path] = shader
		var rect := ColorRect.new()
		rect.size = Vector2(8.0, 8.0)
		var material := ShaderMaterial.new()
		material.shader = shader
		rect.material = material
		layer.add_child(rect)
	helpers.tree_exited.connect(layer.queue_free)


func _vfx_materials() -> Array[ShaderMaterial]:
	var materials: Array[ShaderMaterial] = []
	for file: String in ResourceLoader.list_directory(VFX_SHADER_DIR):
		if file.ends_with(".gdshader"):
			var material := ShaderMaterial.new()
			material.shader = load(VFX_SHADER_DIR.path_join(file))
			materials.append(material)
	return materials


## Runs each pooled effect once, so its lights and hidden meshes are drawn too. Handlers are called
## directly: an `Events` emission would also reach stats, Rage and audio. Returns what to clear.
func _fire_effects(combat_fx: Node, helpers: Node3D, point: Vector3, direction: Vector3) -> Array[Node]:
	var fired: Array[Node] = []
	if combat_fx == null:
		return fired
	var target := Node3D.new()
	helpers.add_child(target)
	target.global_position = point
	for effect: Node in combat_fx.get_children():
		if effect is GunfireVfx:
			effect.call(&"_on_weapon_fired", &"pistol", point, direction)
			effect.call(&"_on_hit_landed", target, point, Vector3.UP, 1.0, false, false)
		elif effect is GoreVfx:
			effect.call(&"_on_hit_landed", target, point, Vector3.UP, 1.0, true, false)
			effect.call(&"_on_enemy_killed", target, true)
		elif effect is ExplosionVfx:
			effect.call(&"_on_explosion", point, 2.0, 1.0, null)
		else:
			continue
		fired.append(effect)
	return fired


func _make_tile(quad: Mesh, instanced: bool) -> GeometryInstance3D:
	if not instanced:
		var single := MeshInstance3D.new()
		single.mesh = quad
		return single
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = 1
	multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	multimesh.set_instance_color(0, Color.WHITE)
	var many := MultiMeshInstance3D.new()
	many.multimesh = multimesh
	return many


func _has_sun(node: Node) -> bool:
	if node is DirectionalLight3D and (node as DirectionalLight3D).is_visible_in_tree():
		return true
	for child: Node in node.get_children():
		if _has_sun(child):
			return true
	return false
