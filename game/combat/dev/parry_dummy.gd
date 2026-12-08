extends EnemyBase
## Dev only: an attacker to parry. On a timer it flashes the cyan tell, then swings its arm
## (`ranged` off) or throws a slow bolt (`ranged` on). Takes an attack token like a real enemy.

const AttackScript := preload("res://combat/parryable_attack.gd")
const ProjectileScript := preload("res://combat/parryable_projectile.gd")
const BOLT := preload("res://combat/dev/parry_bolt.tscn")
const REACH_M := 3.0
const ARM_REST_RAD := 1.2
const ARM_RAISED_RAD := -0.9

@export var ranged := false
@export var auto_attack := true
## Who gets attacked; the sibling `Player` when empty.
@export var target: Node3D

var attack: AttackScript

var _windup_left: float = -1.0
var _wait_left: float = 0.0

@onready var _shoulder: Node3D = $Visual/Shoulder
@onready var _tell: ParryTell = $Visual/Shoulder/ParryTell
@onready var _arm: MeshInstance3D = $Visual/Shoulder/Arm


func _ready() -> void:
	super()
	_tell.add_target_mesh(_arm)
	_shoulder.rotation.x = ARM_REST_RAD
	attack = AttackScript.new()
	attack.name = "Attack"
	attack.damage = Tune.data.dev_parry_dummy_damage
	add_child(attack)
	stagger_started.connect(_on_stagger_started)
	if target == null:
		target = get_parent().get_node_or_null(^"Player") as Node3D
	_wait_left = Tune.data.dev_parry_dummy_interval_s


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or is_staggered():
		return
	if _windup_left >= 0.0:
		_windup_left -= delta
		var progress: float = 1.0 - clampf(_windup_left / Tune.data.dev_parry_dummy_lead_s, 0.0, 1.0)
		_shoulder.rotation.x = lerpf(ARM_REST_RAD, ARM_RAISED_RAD, progress)
		if _windup_left <= 0.0:
			_release()
	elif auto_attack and target != null:
		_wait_left -= delta
		if _wait_left <= 0.0:
			start_attack()


## Starts the tell now; false when no attack token is free.
func start_attack() -> bool:
	var kind := AttackTokenPool.AttackKind.RANGED if ranged else AttackTokenPool.AttackKind.MELEE
	if _windup_left >= 0.0 or not request_attack_token(kind):
		return false
	_windup_left = Tune.data.dev_parry_dummy_lead_s
	start_parry_tell(_windup_left + 0.1)
	if not ranged:
		attack.arm()
	return true


## Seconds to the swing or throw; negative when idle.
func get_windup_left() -> float:
	return _windup_left


func _release() -> void:
	_windup_left = -1.0
	_wait_left = Tune.data.dev_parry_dummy_interval_s
	_shoulder.rotation.x = ARM_REST_RAD
	stop_parry_tell()
	release_attack_token()
	if ranged:
		_throw()
	elif target != null and global_position.distance_to(target.global_position) <= REACH_M:
		attack.strike(target)
	else:
		attack.disarm()


func _throw() -> void:
	var bolt: ProjectileScript = BOLT.instantiate()
	get_parent().add_child(bolt)
	bolt.fire(self, _tell.global_position, target, Tune.data.dev_parry_projectile_mps)
	(bolt.get_node(^"ParryTell") as ParryTell).start_tell(INF)


func _on_stagger_started(_duration_s: float, _extra_wp_mult: float) -> void:
	_windup_left = -1.0
	_wait_left = Tune.data.dev_parry_dummy_interval_s
	_shoulder.rotation.x = ARM_REST_RAD
	attack.disarm()
