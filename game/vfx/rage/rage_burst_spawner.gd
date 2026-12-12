class_name RageBurstSpawner
extends Node
## Listens to `Events.rage_burst(position, radius)` and spawns the comic shockwave (#1150). Mounted in
## `player.tscn`, so every level that has a player has the Burst's look with no mount of its own.

const BURST_VFX_SCENE := preload("res://vfx/rage/rage_burst_vfx.tscn")
## Most Burst shockwaves alive at once; the oldest is dropped for a new one.
const MAX_BURST_VFX := 3

## Shared by every spawner, so the cap holds even with two players in the tree.
static var _live: Array[Node3D] = []


func _ready() -> void:
	if not Events.rage_burst.is_connected(_on_rage_burst):
		Events.rage_burst.connect(_on_rage_burst)


func _exit_tree() -> void:
	if Events.rage_burst.is_connected(_on_rage_burst):
		Events.rage_burst.disconnect(_on_rage_burst)


func _on_rage_burst(at: Vector3, radius: float) -> void:
	_live.assign(_live.filter(func(fx: Variant) -> bool: return is_instance_valid(fx) and not (fx as Node3D).is_queued_for_deletion()))
	for live: Node3D in _live:
		# a second spawner hearing the same Burst must not draw it twice
		if live.global_position == at and is_equal_approx(float(live.get(&"radius_m")), maxf(radius, 0.5)) \
				and is_zero_approx(float(live.get(&"age_s"))):
			return
	while _live.size() >= MAX_BURST_VFX:
		var oldest: Node3D = _live.pop_front()
		oldest.queue_free()
	var tree := get_tree()
	var parent: Node = tree.current_scene if tree.current_scene != null else tree.root
	var fx := BURST_VFX_SCENE.instantiate() as Node3D
	parent.add_child(fx)
	fx.global_position = at
	fx.call(&"play", radius)
	_live.append(fx)
