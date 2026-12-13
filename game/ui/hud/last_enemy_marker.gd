class_name LastEnemyMarker
extends Control
## Points at the last enemies of a wave, so nobody has to hunt for them (playtest 2026-12-13): a bone diamond with the
## distance, over the enemy or at the screen edge in its direction. Shown when at most `MAX_LEFT` are alive, none are
## still to come, and none died for `QUIET_S`. Never in the boss fight (it has no arena waves).

const MAX_LEFT := 3
const QUIET_S := 6.0
## An enemy on screen and this near needs no marker.
const NEAR_M := 10.0
const EDGE_PX := 64.0
const SIZE_PX := 11.0
const HEAD_M := 2.0
const BONE := Color(0.957, 0.925, 0.875)
const INK := Color(0.078, 0.063, 0.071)

var _arena: Arena = null
var _quiet_s: float = 0.0
## What is drawn this frame: `{at: Vector2, edge: bool, metres: int, dir: Vector2}`.
var _marks: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.wave_started.connect(func(_id: StringName, _wave: int) -> void: _quiet_s = 0.0)
	Events.enemy_killed.connect(func(_enemy: Node, _weakpoint: bool) -> void: _quiet_s = 0.0)


func _process(delta: float) -> void:
	_quiet_s += delta
	var had: bool = not _marks.is_empty()
	_marks = _find_marks()
	if had or not _marks.is_empty():
		queue_redraw()


func get_marks() -> Array[Dictionary]:
	return _marks


func _find_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(_arena) or not _arena.is_active() or _quiet_s < QUIET_S:
		return marks
	var alive: Array[Node3D] = _arena.get_alive_enemies()
	if alive.is_empty() or alive.size() > MAX_LEFT or _arena.get_alive_enemy_count() > alive.size():
		return marks
	var to_local: Transform2D = get_global_transform_with_canvas().affine_inverse()
	var frame: Rect2 = Rect2(Vector2.ZERO, size).grow(-EDGE_PX)
	var centre: Vector2 = size * 0.5
	for enemy: Node3D in alive:
		var point: Vector3 = enemy.global_position + Vector3.UP * HEAD_M
		var metres: float = camera.global_position.distance_to(point)
		var at: Vector2 = to_local * camera.unproject_position(point)
		var behind: bool = camera.is_position_behind(point)
		if not behind and frame.has_point(at):
			if metres > NEAR_M:
				marks.append({"at": at, "edge": false, "metres": roundi(metres), "dir": Vector2.DOWN})
			continue
		# Off screen: its direction in the camera's plane, pushed out to the frame.
		var local: Vector3 = camera.global_transform.affine_inverse() * point
		var dir := Vector2(local.x, -local.y)
		if behind:
			dir.y = absf(dir.y) + absf(local.z) * 0.5 # behind: low on the screen, left or right
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.DOWN
		var reach: float = INF
		if absf(dir.x) > 0.0001:
			reach = minf(reach, frame.size.x * 0.5 / absf(dir.x))
		if absf(dir.y) > 0.0001:
			reach = minf(reach, frame.size.y * 0.5 / absf(dir.y))
		marks.append({"at": centre + dir * reach, "edge": true, "metres": roundi(metres), "dir": dir})
	return marks


func _draw() -> void:
	var font: Font = get_theme_default_font()
	for mark: Dictionary in _marks:
		var at: Vector2 = mark["at"]
		var dir: Vector2 = mark["dir"]
		var side := Vector2(-dir.y, dir.x)
		var tip: float = 1.7 if mark["edge"] else 1.0
		for layer: Array in [[SIZE_PX + 4.0, INK], [SIZE_PX, BONE]]:
			var r: float = layer[0]
			draw_colored_polygon(PackedVector2Array([at + dir * r * tip, at + side * r, at - dir * r, at - side * r]), layer[1])
		var text: String = "%d m" % int(mark["metres"])
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var base: Vector2 = at + Vector2(-width * 0.5, -SIZE_PX - 12.0)
		if mark["edge"] and dir.y < -0.5:
			base.y = at.y + SIZE_PX + 26.0
		draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, INK)
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, BONE)


func _on_arena_started(arena_id: StringName) -> void:
	_arena = null
	_quiet_s = 0.0
	for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if node is Arena and (node as Arena).resolved_arena_id() == arena_id:
			_arena = node as Arena
	set_process(_arena != null)


func _on_arena_cleared(_arena_id: StringName) -> void:
	_arena = null
	_marks = []
	set_process(false)
	queue_redraw()
