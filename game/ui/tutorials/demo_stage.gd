extends Node3D
## One run of one demo: a floor, practice targets, the real player and its script of timed steps.
## `DemoPlayer` frees it and builds a fresh one for each loop.

const PlayerScene := preload("res://player/player.tscn")
const TargetScript := preload("res://ui/tutorials/practice_target.gd")
const GrapplePointScene := preload("res://levels/props/grapple_point.tscn")
## The looks of `CombatFx`, without its audio.
const EFFECT_SCENES: Array[String] = [
	"res://vfx/gunfire/gunfire_vfx.tscn",
	"res://vfx/explosion/explosion_vfx.tscn",
	"res://vfx/gore/gore_vfx.tscn",
	"res://vfx/grapple/grapple_fx.tscn",
	"res://vfx/rage/rage_overlay.tscn",
]
const CrosshairScene := preload("res://ui/crosshair/crosshair.tscn")
const DamageNumbersScene := preload("res://ui/damage_numbers/damage_numbers.tscn")

## Player children that save, drop loot, make noise or read the real pad.
const STRIPPED: Array[String] = [
	"FeatTracker", "HealthDrops", "SatchelDrops", "Look", "MovementAudio", "RageAudio",
]
const AIM_RATE := 14.0

var player: Player
var targets: Array[Node3D] = []
var elapsed: float = 0.0

var _demo: Dictionary
var _rage_bar: ProgressBar
var _steps: Array = []
var _next: int = 0
var _aim: Variant = null
var _releases: Dictionary = {}  # action -> time to release


func setup(demo: Dictionary) -> void:
	_demo = demo
	_steps = (demo.get("steps", []) as Array).duplicate()
	_steps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	process_physics_priority = -100  # input is set before the player reads it


func _ready() -> void:
	_build_world()
	player = PlayerScene.instantiate() as Player
	for child_name: String in STRIPPED:
		var child: Node = player.get_node(child_name)
		player.remove_child(child)
		child.free()
	player.position = _demo.get("start", Vector3.ZERO)
	add_child(player)
	player.remove_from_group(&"player")
	player.get_node(^"Health").remove_from_group(&"player_health")
	player.get_node(^"Rage").call(&"set_unlocked", true)
	player.get_node(^"ToolUnlocks").call(&"start_with", ToolUnlocks.ALL.duplicate())
	for spec: Array in _demo.get("targets", []):
		var target := Node3D.new()
		target.set_script(TargetScript)
		target.position = spec[0]
		if spec.size() > 1:
			target.set(&"health_points", spec[1])
		add_child(target)
		targets.append(target)
	for point: Vector3 in _demo.get("grapple", []):
		var hook := GrapplePointScene.instantiate() as Node3D
		hook.position = point
		add_child(hook)
	for path: String in EFFECT_SCENES:
		var effect: Node = (load(path) as PackedScene).instantiate()
		# without the path the `CombatFx` autoload doesn't park its own copy for this one
		effect.scene_file_path = ""
		add_child(effect)
	for scene: PackedScene in [CrosshairScene, DamageNumbersScene]:
		add_child(scene.instantiate())
	_add_rage_meter()
	_emit_weapon_state.call_deferred()


## A thin Rage bar along the bottom: the HUD's own is sized for the full screen.
func _add_rage_meter() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_rage_bar = ProgressBar.new()
	_rage_bar.show_percentage = false
	_rage_bar.max_value = Tune.data.rage_max
	_rage_bar.position = Vector2(220.0, 338.0)
	_rage_bar.size = Vector2(200.0, 10.0)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("d83a71")
	_rage_bar.add_theme_stylebox_override(&"fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color("141012")
	_rage_bar.add_theme_stylebox_override(&"background", back)
	layer.add_child(_rage_bar)


## The crosshair was added after the gun announced itself.
func _emit_weapon_state() -> void:
	Events.weapon_mode_changed.emit(player.get_node(^"Camera/MultiF").call(&"current_mode"))


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("caa477")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("f4ecdf")
	environment.ambient_light_energy = 0.5
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	_block(Vector3(40.0, 1.0, 60.0), Vector3(0.0, -0.5, -15.0), Color("7a5a43"))
	# posts and a back wall, so movement reads against something
	for z: int in range(0, -30, -5):
		_block(Vector3(0.4, 2.0, 0.4), Vector3(-5.0, 1.0, z), Color("3d3438"))
		_block(Vector3(0.4, 2.0, 0.4), Vector3(5.0, 1.0, z), Color("3d3438"))
	_block(Vector3(24.0, 5.0, 1.0), Vector3(0.0, 2.5, -32.0), Color("5b4149"))


func _block(size: Vector3, at: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	add_child(body)


func _physics_process(delta: float) -> void:
	elapsed += delta
	for action: StringName in _releases.keys():
		if elapsed >= float(_releases[action]):
			Input.action_release(action)
			_releases.erase(action)
	while _next < _steps.size() and elapsed >= float(_steps[_next][0]):
		_run(_steps[_next])
		_next += 1
	_step_aim(delta)
	_rage_bar.value = float(player.get_node(^"Rage").get(&"meter"))


## Steps: [time, verb, args...]. `tap` / `hold` an action, `aim` at ["head", i], ["body", i] or a
## stage point, `lunge` a target, `rage` fills the meter.
func _run(step: Array) -> void:
	match step[1]:
		&"tap":
			_press(step[2], 0.08)
		&"hold":
			_press(step[2], step[3])
		&"aim":
			_aim = step[2]
		&"lunge":
			targets[step[2]].call(&"lunge_at", player)
		&"rage":
			player.get_node(^"Rage").call(&"restore", Tune.data.rage_max)


func _press(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	_releases[action] = elapsed + seconds


func _step_aim(delta: float) -> void:
	if _aim == null:
		return
	var at: Vector3
	if _aim is Vector3:
		at = global_transform * (_aim as Vector3)
	else:
		var target: Node3D = targets[(_aim as Array)[1]]
		at = target.call(&"head_position" if (_aim as Array)[0] == "head" else &"get_hit_center")
	var camera: Camera3D = player.get_node(^"Camera")
	var to: Vector3 = at - camera.global_position
	var weight: float = minf(delta * AIM_RATE, 1.0)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), weight)
	camera.rotation.x = lerp_angle(camera.rotation.x,
			atan2(to.y, Vector2(to.x, to.z).length()), weight)
