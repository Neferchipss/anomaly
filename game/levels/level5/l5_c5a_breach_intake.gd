class_name L5C5ABreachIntake
extends Node3D
## Level 5 walk C5A (#446): the Breach Intake. Orange daylight, then dark steel ribs and a descent
## to the Furnace Foundry's upper overlook. Giant pistons cycle overhead (visual only, no collision;
## the lowest a head ever gets is `PISTON_MIN_CLEARANCE_M` above the floor, so they never block the
## path). Fuse banks (group `fuse_bank`, meta `salvage_prop`) are smashable salvage props.

const PISTON_PERIOD_S := 3.4
const PISTON_STROKE_M := 5.0
## Head bottom stays at least this far above the floor beneath it, at every phase.
const PISTON_MIN_CLEARANCE_M := 8.5

var _time: float = 0.0
var _pistons: Array[Node3D] = []


func _ready() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"piston"):
		if n is Node3D and is_ancestor_of(n):
			_pistons.append(n as Node3D)
	_apply(0.0)


func _process(delta: float) -> void:
	_time += delta
	_apply(_time)


## Deterministic pose for tests and proof shots.
func set_time(t: float) -> void:
	_time = t
	_apply(t)


func pistons() -> Array[Node3D]:
	return _pistons


func _apply(t: float) -> void:
	for p: Node3D in _pistons:
		var base_y: float = float(p.get_meta(&"base_y", 0.0))
		var phase: float = float(p.get_meta(&"phase", 0.0))
		# 0..1 down-stroke: slow rise, hard slam (a press rhythm), never above its rest height.
		var s: float = 0.5 - 0.5 * cos(t * TAU / PISTON_PERIOD_S + phase)
		p.position.y = base_y - PISTON_STROKE_M * s * s
