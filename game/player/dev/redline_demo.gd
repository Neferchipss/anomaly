extends Node3D
## Dev only: the four D-005 Redline nodes (#533), measured on the real player without and with them.
## The rings are the radius of two real Rage Bursts. Ownership is set in memory only, never saved.

const PLAYER := preload("res://player/player.tscn")
const HERALD := preload("res://enemies/herald/herald.tscn")
const NODES: Array[StringName] = [&"slow_burn", &"riposte", &"blood_rush", &"aftershock"]
const PLAIN_COLOR := Color(0.95, 0.93, 0.88)
const OWNED_COLOR := Color(1.0, 0.25, 0.12)

var _player: Player
var _herald: Node3D
var _last_radius: float = 0.0


func _ready() -> void:
	_build_stage()
	_player = PLAYER.instantiate()
	add_child(_player)
	_player.set_physics_process(false)
	_player.get_node(^"Camera/MultiF").visible = false
	_herald = HERALD.instantiate()
	_herald.set(&"ai_enabled", false)
	_herald.set(&"apply_gravity", false)
	_herald.position = Vector3(0.0, 0.0, -30.0)
	add_child(_herald)
	_herald.set_physics_process(false)
	_herald.visible = false
	for path: NodePath in [^"Rage", ^"Abilities/RageDash", ^"Abilities/RageBurst"]:
		_player.get_node(path).set_physics_process(false)
	Events.rage_burst.connect(func(_pos: Vector3, radius: float) -> void: _last_radius = radius)

	var saved: Dictionary = Skills.get(&"_owned")
	Skills.set(&"_owned", {})
	var plain: Array[String] = _measure()
	_draw_ring(_last_radius, PLAIN_COLOR)
	var all: Dictionary = {}
	for id: StringName in NODES:
		all[id] = true
	Skills.set(&"_owned", all)
	var owned: Array[String] = _measure()
	_draw_ring(_last_radius, OWNED_COLOR)
	Skills.set(&"_owned", saved)

	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(-5.0, 30.0, 0.1)
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	camera.fov = 45.0
	camera.make_current()
	_show_table(plain, owned)


## One line per node, read from the running game.
func _measure() -> Array[String]:
	var rage: Rage = _player.get_node(^"Rage")
	var dash: Node = _player.get_node(^"Abilities/RageDash")
	var burst: Node = _player.get_node(^"Abilities/RageBurst")
	var out: Array[String] = []

	rage.restore(40.0)
	rage.step(9.0)
	out.append("Rage after 9 s idle (from 40): %d" % roundi(rage.meter))
	rage.restore(0.0)
	rage.register_parry()
	out.append("Rage from one parry: +%d" % roundi(rage.meter))

	Events.rage_activated.emit()
	dash.call(&"try_dash")
	dash.call(&"step", Tune.data.rage_dash_time_s)
	Events.enemy_killed.emit(self, true)
	out.append("Dash after a weakpoint kill: %s" % ("ready" if dash.call(&"can_dash") else "cooling down"))

	burst.set(&"_activated_frame", -1)
	burst.call(&"try_burst")
	out.append("Burst radius: %d m, Herald cables down: %d s" % [
			roundi(_last_radius), roundi(_herald.get(&"_burst_snap_left"))])
	Events.rage_ended.emit()
	dash.call(&"cancel")
	rage.restore(0.0)
	return out


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.13, 0.12)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


## A flat ring on the ground at `radius` metres.
func _draw_ring(radius: float, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.12
	mesh.outer_radius = radius
	mesh.rings = 96
	mesh.material = material
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	add_child(ring)


func _show_table(plain: Array[String], owned: Array[String]) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(32.0, 40.0)
	layer.add_child(box)
	_add_line(box, "WITHOUT the Redline nodes (white ring)", PLAIN_COLOR)
	for line: String in plain:
		_add_line(box, "  " + line, PLAIN_COLOR)
	_add_line(box, " ", PLAIN_COLOR)
	_add_line(box, "WITH them (red ring)", OWNED_COLOR)
	for line: String in owned:
		_add_line(box, "  " + line, OWNED_COLOR)


func _add_line(box: VBoxContainer, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", 24)
	label.add_theme_color_override(&"font_color", color)
	box.add_child(label)
