class_name BossArm
extends Node3D
## One Piston Arm of the final boss (contract `boss`, #553). Stub: a box arm with an amber `Joint`
## weakpoint. The controller picks which arm attacks and drives `advance(delta)`.

## The part id the controller reports in events, e.g. `&"arm_2"`.
@export var part_id: StringName = &"arm_0"

signal attack_started(kind: StringName)
signal destroyed()

var joint: Area3D
var _health: Damageable
var _active: bool = false
var _destroyed: bool = false
var _retracted: bool = false
var _attack_kind: StringName = &""
var _attack_left: float = 0.0


func _ready() -> void:
	BossStub.box(self, "Arm", Vector3(1.2, 1.2, 6.0), Vector3(0.0, 0.0, -3.0), BossStub.HULL)
	joint = BossStub.weakpoint(self, "Joint", Vector3(1.0, 1.0, 1.0), Vector3(0.0, 0.0, -6.2),
			Tune.data.boss_joint_hp)
	_health = joint.get("damageable")
	_health.died.connect(_on_joint_died)
	BossStub.set_enabled(joint, false)


## Starts an attack of `kind` (`&"slam"`, `&"sweep"` or `&"jab"`); ignored while one runs, the arm
## is inactive or dead.
func attack(kind: StringName) -> void:
	if not _active or _destroyed or is_attacking():
		return
	_attack_kind = kind
	_attack_left = tell_seconds(kind) + Tune.data.boss_arm_recover_s
	attack_started.emit(kind)


## Seconds of warning before the strike lands: slam 1.2, sweep 1.0, jab 0.6 (cyan, parryable).
func tell_seconds(kind: StringName) -> float:
	match kind:
		&"slam":
			return Tune.data.boss_slam_tell_s
		&"sweep":
			return Tune.data.boss_sweep_tell_s
		_:
			return Tune.data.boss_jab_tell_s


func is_attacking() -> bool:
	return _attack_left > 0.0


func is_destroyed() -> bool:
	return _destroyed


## An inactive arm idles and never attacks. Turning it off cancels a running attack.
func set_active(on: bool) -> void:
	_active = on and not _destroyed
	if not _active:
		_attack_left = 0.0


## Pulls the arm back into its wall socket (stub: hides it).
func retract() -> void:
	_retracted = true
	_active = false
	_attack_left = 0.0
	visible = false
	BossStub.set_enabled(joint, false)


## Shows or hides the amber joint collider.
func set_weakpoint_enabled(on: bool) -> void:
	if _destroyed:
		return
	BossStub.set_enabled(joint, on)


## Marks the arm gone without events (debug start at a later phase).
func retire() -> void:
	_destroyed = true
	retract()


## Test helper: a lethal hit on the joint through the damage contract.
func kill_weakpoint() -> void:
	BossStub.kill(joint)


func advance(delta: float) -> void:
	if _attack_left > 0.0:
		_attack_left = maxf(_attack_left - delta, 0.0)


func _on_joint_died(_source: Node, _by_weakpoint: bool) -> void:
	_destroyed = true
	retract()
	destroyed.emit()
