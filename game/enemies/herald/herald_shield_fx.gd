class_name HeraldShieldFx
extends Node
## Everything the player sees and hears of the Herald's shields (#2254): the shell on each cabled
## ally, sparks, a clank and a shield mark where a body shot bounces, the shatter when a cable goes,
## the Herald's call when he connects one, and two short lines that say what it means. A child of the
## Herald that only listens to its signals and to `Events.hit_landed`.

const ShieldScript := preload("res://enemies/herald/herald_shield.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const CLANK_ID := &"sfx_enemy_kite_clang_01"
const SHATTER_PATHS: Array[String] = [
	"res://audio/sfx/world/sfx_break_glass_lamp_01.ogg",
	"res://audio/sfx/world/sfx_break_glass_lamp_02.ogg",
]
const CLANK_PATH := "res://audio/sfx/enemies/sfx_enemy_kite_clang_01.ogg"
const CALL_PATH := "res://audio/sfx/enemies/sfx_enemy_herald_pain_01.ogg"
const CALL_PITCH := 0.72
const CALL_GAP_S := 1.5
const LINE_SHIELD := "HIS CABLES SHIELD THEM"
const LINE_HORNS := "SHOOT THE HORNS TO CUT THEM"
const LINE_SECONDS := 2.6
const MARK_SECONDS := 0.18
const MARK_HALF_PX := 17.0
## Bone-to-violet sparks: never amber, never cyan.
const SPARK_COLOR := Color(0.93, 0.9, 1.0, 1.0)

## Counts for tests.
var body_bounces: int = 0
var shatters: int = 0
var calls: int = 0

var _herald: Node3D
var _shields: Dictionary = {} # ally -> HeraldShield
var _call_wait: float = 0.0
var _world_nodes: Array[Node] = [] # shards and sounds parked at the tree root
var _lines: Array[String] = []
var _line_left: float = 0.0
var _said_shield: bool = false
var _label: Label
var _mark_layer: CanvasLayer
var _mark: Control
var _mark_left: float = 0.0


func _ready() -> void:
	name = "HeraldShieldFx"
	_herald = get_parent() as Node3D
	_herald.connect(&"cable_attached", _on_cable_attached)
	_herald.connect(&"cable_removed", _on_cable_removed)
	_herald.connect(&"crown_broken", _on_crown_broken)
	Events.hit_landed.connect(_on_hit_landed)


func _exit_tree() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	for node: Node in _world_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_world_nodes.clear()


## Paused (#2286): `_process` stops, so the callout and the hit mark are hidden here and come back on
## resume with the time they had left; nothing counts down while paused.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		if _label != null:
			_label.visible = false
		if _mark_layer != null:
			_mark_layer.visible = false
	elif what == NOTIFICATION_UNPAUSED:
		if _label != null:
			_label.visible = _line_left > 0.0
		if _mark_layer != null:
			_mark_layer.visible = _mark_left > 0.0


func get_shield(ally: Node) -> ShieldScript:
	var shield: Variant = _shields.get(ally)
	return shield as ShieldScript if is_instance_valid(shield) else null


func current_line() -> String:
	return _label.text if _label != null and _label.visible else ""


func mark_showing() -> bool:
	return _mark_left > 0.0


func _process(delta: float) -> void:
	_call_wait = maxf(0.0, _call_wait - delta)
	if _mark_left > 0.0:
		_mark_left -= delta
		if _mark_left <= 0.0:
			_mark_layer.visible = false
	if _label == null:
		return
	if _line_left > 0.0:
		_line_left -= delta
	if _line_left <= 0.0:
		if _lines.is_empty():
			_label.visible = false
			return
		_label.text = _lines.pop_front()
		_line_left = LINE_SECONDS
	var hud: Node = get_tree().get_first_node_in_group(&"hud")
	_label.visible = hud == null or not hud.has_method(&"is_covered_by_menu") \
			or not bool(hud.call(&"is_covered_by_menu"))


func _on_cable_attached(ally: Node) -> void:
	var body := ally as Node3D
	if body == null:
		return
	var old: ShieldScript = get_shield(ally)
	if old != null:
		old.free()
	var shield := ShieldScript.new()
	shield.fit(body)
	body.add_child(shield)
	_shields[ally] = shield
	shield.flash(1.0)
	if _call_wait <= 0.0:
		_call_wait = CALL_GAP_S
		calls += 1
		_play(CALL_PATH, _herald.call(&"get_cable_origin"), CALL_PITCH, 2.0)
	if not _said_shield:
		_said_shield = true
		_say(LINE_SHIELD)
		_say(LINE_HORNS)


func _on_cable_removed(ally: Node, reason: StringName) -> void:
	var shield: ShieldScript = get_shield(ally)
	_shields.erase(ally)
	if shield == null:
		return
	var body := shield.get_parent() as Node3D
	if body != null:
		# out of the tree already (the Herald is being freed): the shell goes without a show
		if is_inside_tree() and body.is_inside_tree():
			var at: Vector3 = body.global_position + Vector3.UP * shield.centre_height()
			_shatter(at, shield.shell_radius(), reason == &"crown_broken")
		body.remove_child(shield)
	shield.queue_free()


func _on_crown_broken() -> void:
	_lines.clear()
	_line_left = 0.0
	if _label != null:
		_label.visible = false


## A shot on a cabled body: sparks and a clank where it hit, and a shield mark instead of the
## normal hit mark. Weakpoints are at full damage, so they keep the normal mark.
func _on_hit_landed(target: Node, point: Vector3, normal: Vector3, damage: float,
		is_weakpoint: bool, _is_rage_shot: bool) -> void:
	if is_weakpoint or damage <= 0.0:
		return
	var shield: ShieldScript = get_shield(target)
	if shield == null or not is_inside_tree():
		return
	body_bounces += 1
	shield.flash(0.8)
	_burst(point, normal, 14, 0.035, 0.28, 5.0)
	_play(CLANK_PATH, point, 1.25, -2.0)
	_show_mark()
	# the crosshair draws its own mark for this hit: take it back once every listener has run
	_hide_normal_mark.call_deferred()


func _hide_normal_mark() -> void:
	if not is_inside_tree():
		return
	var hud: Node = get_tree().get_first_node_in_group(&"hud")
	var search: Node = hud if hud != null else get_tree().root
	var layers: Array[Node] = search.find_children("*", "CanvasLayer", true, false)
	layers.append(search) # the crosshair itself may be what carries the group
	for node: Node in layers:
		if not (&"hit_marker_remaining_s" in node):
			continue
		# 1 = HitMarkerKind.BODY: a weakpoint or kill mark from the same frame stays
		if int(node.get(&"hit_marker_kind")) != 1:
			continue
		node.set(&"hit_marker_remaining_s", 0.0)
		node.set(&"hit_marker_kind", 0)
		var reticle := node.get_node_or_null(^"%Reticle") as CanvasItem
		if reticle != null:
			reticle.queue_redraw()


func _show_mark() -> void:
	if _mark_layer == null:
		_mark_layer = CanvasLayer.new()
		_mark_layer.name = "ShieldMark"
		_mark_layer.layer = 3 # just over the crosshair
		add_child(_mark_layer)
		_mark = Control.new()
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mark.set_anchors_preset(Control.PRESET_CENTER)
		_mark.draw.connect(_draw_mark)
		_mark_layer.add_child(_mark)
	_mark_layer.visible = true
	_mark_left = MARK_SECONDS
	_mark.queue_redraw()


func _draw_mark() -> void:
	var view: Vector2 = _mark.get_viewport_rect().size
	var half: float = MARK_HALF_PX * maxf(view.y / 720.0, 0.5)
	var outline := PackedVector2Array()
	for p: Vector2 in ShieldScript.shield_points():
		outline.append((p - Vector2(0.5, 0.5)) * half * 2.0)
	var closed: PackedVector2Array = outline.duplicate()
	closed.append(outline[0])
	_mark.draw_colored_polygon(outline, Color(ShieldScript.CABLE_COLOR, 0.55))
	_mark.draw_polyline(closed, ShieldScript.INK, half * 0.45, true)
	_mark.draw_polyline(closed, ShieldScript.CABLE_COLOR, half * 0.2, true)


func _say(line: String) -> void:
	if _label == null:
		var layer := CanvasLayer.new()
		layer.name = "ShieldLines"
		layer.layer = 3
		add_child(layer)
		_label = Label.new()
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.anchor_right = 1.0
		_label.anchor_top = 0.2
		_label.anchor_bottom = 0.2
		_label.offset_bottom = 40.0
		_label.add_theme_font_size_override(&"font_size", 26)
		HudPlate.behind_text(_label)
		_label.visible = false
		layer.add_child(_label)
	_lines.append(line)


func _shatter(at: Vector3, radius: float, big: bool) -> void:
	shatters += 1
	_burst(at, Vector3.UP, 48 if big else 30, 0.3 if big else 0.2, 0.9, 7.0 if big else 5.0, radius)
	_play(SHATTER_PATHS[shatters % SHATTER_PATHS.size()], at, 0.9 if big else 1.1, 3.0)


## Flat violet shards flying out of `at`; freed by its own timer.
func _burst(at: Vector3, dir: Vector3, amount: int, size: float, life: float, speed: float,
		radius: float = 0.05) -> void:
	var p := CPUParticles3D.new()
	p.add_to_group(&"herald_shield_shards")
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = dir
	p.spread = 80.0 if radius < 0.1 else 180.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -11.0, 0.0)
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	var shard := PrismMesh.new()
	shard.size = Vector3(size, size * 1.4, size * 0.25)
	p.mesh = shard
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = SPARK_COLOR if radius < 0.1 else ShieldScript.CABLE_COLOR
	p.material_override = mat
	# placed before it enters the tree and started after: shards keep world coordinates, and ones
	# thrown before the node has moved would all fly out of the world origin
	p.emitting = false
	p.position = at
	get_tree().root.add_child(p)
	_world_nodes.append(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


## One-shot sound in the world; it outlives the Herald.
func _play(path: String, at: Vector3, pitch: float, db: float) -> void:
	if not is_inside_tree():
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	player.volume_db = db
	player.max_db = db
	player.pitch_scale = pitch
	player.unit_size = Tune.data.herald_audio_unit_size_m
	player.max_distance = Tune.data.herald_audio_max_distance_m
	player.finished.connect(player.queue_free)
	get_tree().root.add_child(player)
	_world_nodes.append(player)
	player.global_position = at
	player.play()
