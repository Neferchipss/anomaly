extends Node3D
## Dev only: a small shooting range. Play it by hand (1/2/3 or mouse wheel to switch modes),
## or run with `-- --autoplay` to cycle all three modes and fire each at the dummy.
## Tracers, bullet marks and the readout only listen to `Events`; stand-ins until VFX/HUD tasks.

const TRACER_S := 0.05
const MARK_S := 1.5
## Autoplay timeline: [seconds, call, argument].
const SCRIPT_STEPS: Array = [
	[0.4, "tap", &"fire"], [0.85, "tap", &"fire"],
	[1.25, "tap", &"mode_next"],
	[1.7, "press", &"fire"], [2.6, "release", &"fire"],
	[2.95, "tap", &"mode_next"],
	[3.4, "tap", &"fire"], [4.35, "tap", &"fire"],
	[5.0, "tap", &"mode_next"],
	[5.5, "tap", &"fire"],
	[6.1, "quit", &""],
]

var _autoplay: bool = "--autoplay" in OS.get_cmdline_user_args()
var _time: float = 0.0
var _step: int = 0
var _tapped: StringName = &""
var _mode: StringName = &""

@onready var _muzzle: Marker3D = $Player/Camera/MultiF/Muzzle
@onready var _readout: Label = %Readout


func _ready() -> void:
	Events.weapon_mode_changed.connect(_on_mode_changed)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.hit_landed.connect(_on_hit_landed)


func _physics_process(delta: float) -> void:
	if not _autoplay:
		return
	_time += delta
	if _tapped != &"":
		Input.action_release(_tapped)
		_tapped = &""
	if _step >= SCRIPT_STEPS.size() or _time < SCRIPT_STEPS[_step][0]:
		return
	var what: String = SCRIPT_STEPS[_step][1]
	var arg: StringName = SCRIPT_STEPS[_step][2]
	_step += 1
	match what:
		"tap":
			Input.action_press(arg)
			_tapped = arg
		"press":
			Input.action_press(arg)
		"release":
			Input.action_release(arg)
		"quit":
			get_tree().quit()


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var length: float = from.distance_to(to)
	if length <= 0.01:
		return
	var tracer: MeshInstance3D = _box(Vector3(0.012, 0.012, length), Color(1, 0.85, 0.3))
	tracer.look_at_from_position((from + to) * 0.5, to, Vector3.UP)
	get_tree().create_timer(TRACER_S).timeout.connect(tracer.queue_free)


func _on_mode_changed(mode: StringName) -> void:
	_mode = mode


func _on_ammo_changed(mode: StringName, in_mag: int, reserve: int) -> void:
	if mode != _mode:
		return # a stowed mode reloading itself
	_readout.text = "%s\n%d / %s" % [String(mode).to_upper(), in_mag,
			"INF" if reserve < 0 else str(reserve)]


func _on_weapon_fired(fired: StringName, origin: Vector3, direction: Vector3) -> void:
	if fired == &"volley":
		return
	var from: Vector3 = _muzzle.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * Tune.data.weapon_range_m)
	query.exclude = [($Player as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var to: Vector3 = hit.get("position", query.to)
	_spawn_tracer(from, to)


func _on_hit_landed(_target: Node, point: Vector3, normal: Vector3, damage: float,
		weak: bool, _rage: bool) -> void:
	if _mode == &"volley":
		_spawn_tracer(_muzzle.global_position, point)
	var color := Color(1.0, 0.698, 0.122) if weak else (Color(1, 0.95, 0.4) if damage > 0.0 else Color(0.08, 0.07, 0.06))
	var mark: MeshInstance3D = _box(Vector3.ONE * (0.1 if weak else 0.06), color)
	mark.position = point + normal * 0.02
	get_tree().create_timer(MARK_S if damage <= 0.0 else TRACER_S * 2.0).timeout.connect(mark.queue_free)


func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
