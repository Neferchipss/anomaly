extends Node3D
## Proof for #702: Level 2 with NO local effect instances. Everything you see (muzzle flash, tracers,
## impact bursts, explosion) comes from the `CombatFx` autoload reacting to `Events`.
## Fires a scripted burst through the real signal path every 0.1 s so any screenshot catches it.

## Aim offsets (metres, camera space) around the crosshair for the three-shot fan.
const FAN: Array[Vector3] = [Vector3(-1.5, -0.4, -14.0), Vector3(0.0, 0.0, -14.0), Vector3(1.6, 0.3, -14.0)]

var _t: float = 0.0
var _n: int = 0


func _ready() -> void:
	var level := (load("res://levels/level2/level_2.tscn") as PackedScene).instantiate()
	add_child(level)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t < 0.1:
		return
	_t = 0.0
	_n += 1
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var muzzle: Vector3 = cam.global_position + cam.global_basis * Vector3(0.25, -0.2, -0.6)
	var aim: Vector3 = cam.global_transform * FAN[_n % FAN.size()]
	var dir: Vector3 = (aim - muzzle).normalized()
	Events.weapon_fired.emit(&"rifle", muzzle, dir)
	var query := PhysicsRayQueryParameters3D.create(muzzle, muzzle + dir * 60.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = aim
	var normal: Vector3 = -dir
	var target: Node = self
	if not hit.is_empty():
		point = hit["position"]
		normal = hit["normal"]
		target = hit["collider"]
	Events.hit_landed.emit(target, point, normal, 0.0, false, false)
	if _n % 12 == 0:
		Events.explosion.emit(point, 3.0, 14.0, self)
