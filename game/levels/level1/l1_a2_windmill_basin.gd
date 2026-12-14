class_name WindmillBasinController
extends Node3D
## Level 1 Arena 2 (Windmill Basin) scene controller.
## Slowly rotates the central wind turbine rotor (visual shadow sweeper only; zero collision/damage)
## and opens the North Breach Shutter (`ArenaDoor`) when Wave 3 starts so the 7-Claw pack bursts in.

const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaDoorScript := preload("res://levels/arena/arena_door.gd")

## Slow angular speed of the central turbine rotor in radians per second (~16.5 s per full turn).
@export_range(0.0, 3.0, 0.01) var rotor_angular_speed_rad: float = 0.38
## 1-based wave index that breaches the north shutter.
@export_range(1, 10, 1) var breach_wave_index: int = 3

@onready var _arena: ArenaScript = get_node_or_null("Arena") as ArenaScript
@onready var _turbine_rotor: Node3D = %TurbineRotor
@onready var _north_breach_shutter: ArenaDoorScript = get_node_or_null("NorthBreachShutter") as ArenaDoorScript


func _ready() -> void:
	if not Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.connect(_on_wave_started)
	if not Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.connect(_on_arena_cleared)
	if _arena != null and not _arena.arena_reset.is_connected(_on_arena_reset):
		_arena.arena_reset.connect(_on_arena_reset)


func _exit_tree() -> void:
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if _arena != null and _arena.arena_reset.is_connected(_on_arena_reset):
		_arena.arena_reset.disconnect(_on_arena_reset)


func _process(delta: float) -> void:
	if _turbine_rotor != null and rotor_angular_speed_rad != 0.0:
		_turbine_rotor.rotate_z(rotor_angular_speed_rad * delta)


## Returns the central rotating blade pivot (for tests or inspection).
func get_turbine_rotor() -> Node3D:
	return _turbine_rotor


## Returns the Wave 3 North Breach Shutter door node.
func get_north_breach_shutter() -> ArenaDoorScript:
	return _north_breach_shutter


func _on_wave_started(started_arena_id: StringName, wave: int) -> void:
	if _arena == null or _north_breach_shutter == null:
		return
	if started_arena_id != _arena.resolved_arena_id():
		return
	if wave == breach_wave_index:
		_north_breach_shutter.unlock()


## #2363: a save loads a finished arena with no waves, so the clear itself must leave the breach as the fight did.
func _on_arena_cleared(cleared_arena_id: StringName) -> void:
	if _arena == null or cleared_arena_id != _arena.resolved_arena_id():
		return
	if _north_breach_shutter != null and _north_breach_shutter.is_locked():
		_north_breach_shutter.unlock(true)


func _on_arena_reset() -> void:
	if _north_breach_shutter != null:
		_north_breach_shutter.lock(true)
