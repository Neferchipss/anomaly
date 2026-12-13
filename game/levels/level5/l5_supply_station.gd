class_name SupplyStation
extends Node3D
## Rotating ammo/health station for the boss stage (#448). Holds one pickup from `pickup_scenes`
## at its `Slot`; once taken, waits `respawn_s` and puts out the next kind in the list, so the
## supply rotates between health, rifle, volley and satchel instead of always being the same.

## Pickup scenes to rotate through (any `Pickup`).
@export var pickup_scenes: Array[PackedScene] = []
## Which entry is out at the start.
@export var start_index: int = 0
## Seconds between a pickup being taken and the next one appearing.
@export_range(1.0, 120.0, 0.5) var respawn_s: float = 18.0
## Marks the rim station that keeps one kind (a satchel) always on during the boss fight (#563):
## the stage looks it up with `get_satchel_station()`. Give it a one-entry `pickup_scenes` and a short `respawn_s`.
@export var always_on: bool = false
## Pedestal spin in radians per second (a slow turn so the station reads as live).
@export var spin_rad_per_s: float = 0.6

var _next_index: int = 0
var _pickup: Node3D = null
var _timer: SceneTreeTimer = null
var _generation: int = 0

@onready var _slot: Marker3D = get_node_or_null(^"Slot") as Marker3D
@onready var _pedestal: Node3D = get_node_or_null(^"Pedestal") as Node3D


func _ready() -> void:
	_next_index = start_index
	_put_out_next()


func _process(delta: float) -> void:
	if _pedestal != null:
		_pedestal.rotate_y(spin_rad_per_s * delta)


## True while a pickup is waiting on the pedestal.
func has_pickup() -> bool:
	return _pickup != null and is_instance_valid(_pickup) and not _pickup.is_queued_for_deletion()


## The pickup currently on the pedestal, or null.
func get_pickup() -> Node3D:
	return _pickup if has_pickup() else null


## Removes any pickup and any pending respawn, then puts the first kind back out.
func reset() -> void:
	_generation += 1
	if has_pickup():
		_pickup.queue_free()
	_pickup = null
	_next_index = start_index
	_put_out_next()


## If the pedestal is empty, cancels the pending respawn and puts the next pickup out now (#1123).
## Does nothing when a pickup is already waiting.
func restock_now() -> void:
	if has_pickup():
		return
	_generation += 1
	_put_out_next()


func _put_out_next() -> void:
	if pickup_scenes.is_empty():
		return
	var scene: PackedScene = pickup_scenes[_next_index % pickup_scenes.size()]
	_next_index = (_next_index + 1) % pickup_scenes.size()
	if scene == null:
		return
	var inst: Node3D = scene.instantiate() as Node3D
	if inst == null:
		return
	# The station alone decides when the next one appears: a self-respawning satchel would pile up.
	if "respawns" in inst:
		inst.set(&"respawns", false)
	var anchor: Node3D = _slot if _slot != null else self
	anchor.add_child(inst)
	_pickup = inst
	if inst.has_signal(&"collected"):
		var gen: int = _generation
		inst.connect(&"collected", _on_collected.bind(gen), CONNECT_ONE_SHOT)


func _on_collected(_amount: float, gen: int) -> void:
	if gen != _generation:
		return
	_pickup = null
	_timer = get_tree().create_timer(respawn_s, false)
	_timer.timeout.connect(_on_respawn_timeout.bind(gen))


func _on_respawn_timeout(gen: int) -> void:
	if gen != _generation or not is_inside_tree():
		return
	_put_out_next()
