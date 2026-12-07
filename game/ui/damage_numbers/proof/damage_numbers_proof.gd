extends Node3D
## Proof scene for task #69: instances `weapons/dev/range_demo.tscn` + `damage_numbers.tscn`
## and adds a proof-only head weakpoint target on top of the dummy so pistol and rifle
## body + head (weakpoint) + Rage + wall hits can be recorded cleanly without touching `lane:systems`.
##
## Run manually (1 = pistol, 2 = rifle, aim body or glowing amber head) or with `-- --autoplay`
## for movie/GIF capture:
##   godot --path game --write-movie proof_out/task-69.avi --fixed-fps 30 --quit-after 225 \
##     res://ui/damage_numbers/proof/damage_numbers_proof.tscn -- --autoplay

const HEAD_LOCAL_POS := Vector3(0.0, 2.02, 0.0)
const HEAD_SIZE := Vector3(0.42, 0.36, 0.44)
const WEAKPOINT_COLOR := Color("ffb21f")

## Autoplay timeline: [seconds, action, argument].
const SCRIPT_STEPS: Array = [
	# 1. Pistol body hits (individual off-white 30s)
	[0.25, "aim_body", &""],
	[0.40, "tap", &"fire"],
	[0.95, "tap", &"fire"],
	# 2. Pistol head/weakpoint hits (bigger hot-amber 75s)
	[1.55, "aim_head", &""],
	[1.70, "tap", &"fire"],
	[2.25, "tap", &"fire"],
	# 3. Rifle rapid body spray (merges into one counting-up sum)
	[2.85, "mode", &"rifle"],
	[2.90, "aim_body", &""],
	[3.05, "press", &"fire"],
	[4.05, "release", &"fire"],
	# 4. Rifle rapid head burst (merges into amber weakpoint sum)
	[4.60, "aim_head", &""],
	[4.75, "press", &"fire"],
	[5.35, "release", &"fire"],
	# 5. Rage weakpoint pistol shot (huge red-edged number)
	[5.95, "mode", &"pistol"],
	[6.00, "arm_rage", &""],
	[6.10, "tap", &"fire"],
	# 6. Wall shot (damage == 0 shows nothing)
	[6.85, "aim_wall", &""],
	[7.00, "tap", &"fire"],
	[7.40, "quit", &""],
]

var _autoplay: bool = "--autoplay" in OS.get_cmdline_user_args()
var _time: float = 0.0
var _step: int = 0
var _tapped: StringName = &""
var _next_is_rage: bool = false
var _head_collider: StaticBody3D
var _player: Node3D
var _camera: Camera3D
var _gun: Node3D
var _dummy: Node3D

@onready var _range: Node3D = %RangeDemo


func _ready() -> void:
	# Prevent the instanced `range_demo.gd` from running its own autoplay alongside ours.
	_range.set("_autoplay", false)
	_player = _range.get_node("Player") as Node3D
	_camera = _range.get_node("Player/Camera") as Camera3D
	_gun = _range.get_node("Player/Camera/MultiF") as Node3D
	_dummy = _range.get_node("TargetDummy") as Node3D
	_attach_head_weakpoint()
	Events.hit_landed.connect(_on_hit_landed)


func _exit_tree() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)


func _physics_process(delta: float) -> void:
	if not _autoplay:
		return
	_time += delta
	if _tapped != &"":
		Input.action_release(_tapped)
		_tapped = &""
	while _step < SCRIPT_STEPS.size() and _time >= float(SCRIPT_STEPS[_step][0]):
		var what: String = str(SCRIPT_STEPS[_step][1])
		var arg: StringName = SCRIPT_STEPS[_step][2] as StringName
		_step += 1
		_run_step(what, arg)


func _run_step(what: String, arg: StringName) -> void:
	match what:
		"aim_body":
			_aim_at(_dummy.global_position + Vector3(0.0, 1.15, 0.0))
		"aim_head":
			_aim_at(_dummy.global_position + HEAD_LOCAL_POS)
		"aim_wall":
			_aim_at(Vector3(3.2, 1.7, -10.0))
		"mode":
			_gun.call(&"set_mode", arg)
		"arm_rage":
			_next_is_rage = true
		"tap":
			Input.action_press(arg)
			_tapped = arg
		"press":
			Input.action_press(arg)
		"release":
			Input.action_release(arg)
		"quit":
			get_tree().quit()


func _aim_at(world_target: Vector3) -> void:
	var to_target: Vector3 = world_target - _camera.global_position
	var flat_len: float = Vector2(to_target.x, to_target.z).length()
	var yaw: float = atan2(-to_target.x, -to_target.z)
	var pitch: float = atan2(to_target.y, maxf(flat_len, 0.001))
	_player.rotation.y = yaw
	_camera.rotation.x = pitch


func _attach_head_weakpoint() -> void:
	# Proof-only head collider without `apply_damage` so `MultiF` emits damage=0 (ignored by
	# DamageNumbers) and `_on_hit_landed` re-emits the weakpoint / Rage hit on `_dummy`.
	_head_collider = StaticBody3D.new()
	_head_collider.name = "ProofHeadWeakpoint"
	_head_collider.position = HEAD_LOCAL_POS + Vector3(0.0, 0.0, 0.04)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = HEAD_SIZE
	shape.shape = box
	_head_collider.add_child(shape)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = HEAD_SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = WEAKPOINT_COLOR
	mat.emission_enabled = true
	mat.emission = WEAKPOINT_COLOR
	mat.emission_energy_multiplier = 0.6
	box_mesh.material = mat
	mesh_inst.mesh = box_mesh
	_head_collider.add_child(mesh_inst)

	_dummy.add_child(_head_collider)


func _on_hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	_is_weakpoint: bool,
	_is_rage_shot: bool,
) -> void:
	if target != _head_collider or damage > 0.0:
		return
	var mode_id: StringName = _gun.call(&"current_mode") as StringName
	var base_damage: float = Tune.data.rifle_damage if mode_id == &"rifle" else Tune.data.pistol_damage
	var is_rage: bool = _next_is_rage
	_next_is_rage = false
	var rage_mult_var: Variant = Tune.data.get(&"rage_shot_multiplier")
	var rage_mult: float = float(rage_mult_var) if rage_mult_var != null else 5.0
	var final_damage: float = base_damage * Tune.data.weakpoint_multiplier * (rage_mult if is_rage else 1.0)
	Events.hit_landed.emit(_dummy, point, normal, final_damage, true, is_rage)
	_dummy.call(&"apply_damage", final_damage, _player)
