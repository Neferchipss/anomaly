extends "res://levels/cinematics/film/pack_set.gd"
## s13 (2 s): the Jackals of s01, same place. They walk, stop, and all five heads snap to the lens one after
## another inside a quarter of a second.

## [x, z, yaw of the body, stride offset in seconds].
const PACK: Array = [[-2.75, -11.5, -1.45, 0.05], [-1.35, -9.0, -1.2, 0.3], [0.15, -12.5, -1.6, 0.47],
		[1.45, -8.4, -1.3, 0.18], [2.8, -11.4, -1.5, 0.4]]
## When each of PACK turns: the middle one first, the nearest last.
const SNAP_AT_S: Array = [0.60, 0.70, 0.52, 0.76, 0.65]
const SNAP_S := 0.07
## The neck clip holds the head off the body's line: this brings the snout onto the lens.
const HEAD_GAIN := 1.7
const STOP_S := 0.45

var _pack: Array[Node3D] = []


func _stage() -> void:
	camera.position = Vector3(0.0, 0.7, 0.0)
	camera.rotation = Vector3(deg_to_rad(3.0), 0.0, 0.0)
	for spot: Array in PACK:
		var jackal: Node3D = add_jackal(Vector3(spot[0], 0.0, spot[1]), spot[2])
		pose_jackal(jackal, spot[3], 0.3)
		veil(jackal, 0.78)
		add_eyes(jackal)
		_pack.append(jackal)


func _pose(delta: float) -> void:
	# A hard punch in as the last head lands, then a slow creep.
	camera.fov = 28.0 - 2.2 * smoothstep(0.74, 0.86, t) - 1.0 * smoothstep(0.86, 2.0, t)
	var walking: float = 1.0 - smoothstep(STOP_S - 0.2, STOP_S, t)
	for i: int in _pack.size():
		var jackal: Node3D = _pack[i]
		var gone: float = minf(t, STOP_S) - STOP_S
		jackal.position = Vector3(PACK[i][0], 0.0, PACK[i][1]) + jackal.basis * Vector3(0.0, 0.0, -gone * 0.9)
		pose_jackal(jackal, delta * walking, 0.3 * walking)
		var turn: float = clampf((t - SNAP_AT_S[i]) / SNAP_S, 0.0, 1.0)
		# Past the mark and back: a snap, not a slide.
		var kick: float = turn + 0.16 * sin(clampf((t - SNAP_AT_S[i] - SNAP_S) / 0.12, 0.0, 1.0) * PI)
		if turn > 0.0:
			turn_head(jackal, yaw_to_lens(jackal) * HEAD_GAIN * kick, -0.12 * turn)
		_place_eyes(jackal, turn >= 1.0)


## The eyes catch the light only once the head has arrived.
func _place_eyes(jackal: Node3D, lit: bool) -> void:
	var eyes := jackal.get_node(^"Eyes") as Node3D
	var skeleton: Skeleton3D = jackal.call(&"get_skeleton")
	eyes.visible = lit
	if not lit:
		return
	var head: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"head"))).origin
	var toward: Vector3 = (camera.global_position - head).normalized()
	eyes.global_position = head + toward * 0.3 + Vector3.UP * 0.1
	eyes.global_basis = Basis.looking_at(toward)
