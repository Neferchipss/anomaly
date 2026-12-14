class_name L3IcedTea
extends Node3D
## A joke in the Slanted Bazaar (#2211): a café table with four full iced teas nobody drank, and a
## hand-painted order board. Shoot a glass and it shatters with the game's glass-break sound; the
## others stay. When the fourth one goes, the board swings round on its nail and the back says
## GOOD CALL. Nothing else happens: no points, no pickup, no pop-up, no Ledger entry (the glasses are
## not `Breakable`s and carry no `marked_prop` group). The table and board have no collision, so
## nothing here can block the player, an enemy, the grapple or a sightline; only the glasses are hit.

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
## The glass-break the game already has (`BreakFx.KIND_SOUND["lamp"]`).
const BREAK_SOUND := &"sfx_break_glass_lamp"
const GLASS_COUNT := 4
const GLASS_SPACING_M := 0.3
const GLASS_RADIUS_M := 0.045
const GLASS_HEIGHT_M := 0.16
const TABLETOP_Y := 0.74
const FLIP_TIME_S := 0.9
const BLAST_REACH_M := 0.5

## Fired once, when the fourth glass has broken.
signal all_broken
## A glass broke (running count).
signal glass_broken(count: int)

var broken_count: int = 0
var board_turned: bool = false
var _glasses: Array[IcedTeaGlass] = []
var _flip: Tween


## One glass: a small static body that takes a hit and breaks.
class IcedTeaGlass extends StaticBody3D:
	signal shattered(glass: IcedTeaGlass)
	var is_broken: bool = false

	func apply_damage(amount: float, _source: Node = null, _is_weakpoint := false) -> float:
		if is_broken or amount <= 0.0:
			return 0.0
		shatter()
		return amount

	func shatter() -> void:
		if is_broken:
			return
		is_broken = true
		collision_layer = 0
		visible = false
		shattered.emit(self)


func _ready() -> void:
	var tea := StandardMaterial3D.new()
	tea.albedo_color = Color("3a2112") # plain dark brown, no emission
	tea.roughness = 0.35
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.82, 0.88, 0.84, 0.3)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var tray: Node3D = get_node_or_null(^"Glasses")
	if tray == null:
		tray = Node3D.new()
		tray.name = "Glasses"
		add_child(tray)
	for i: int in GLASS_COUNT:
		var g := IcedTeaGlass.new()
		g.name = "Glass%d" % (i + 1)
		g.position = Vector3(0.0, TABLETOP_Y + GLASS_HEIGHT_M * 0.5,
				(float(i) - (GLASS_COUNT - 1) * 0.5) * GLASS_SPACING_M)
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = GLASS_RADIUS_M
		cyl.height = GLASS_HEIGHT_M
		shape.shape = cyl
		g.add_child(shape)
		var body := MeshInstance3D.new()
		var body_mesh := CylinderMesh.new()
		body_mesh.top_radius = GLASS_RADIUS_M
		body_mesh.bottom_radius = GLASS_RADIUS_M * 0.85
		body_mesh.height = GLASS_HEIGHT_M
		body_mesh.material = glass
		body.mesh = body_mesh
		g.add_child(body)
		var fill := MeshInstance3D.new()
		var fill_mesh := CylinderMesh.new()
		fill_mesh.top_radius = GLASS_RADIUS_M * 0.88
		fill_mesh.bottom_radius = GLASS_RADIUS_M * 0.76
		fill_mesh.height = GLASS_HEIGHT_M * 0.88
		fill_mesh.material = tea
		fill.mesh = fill_mesh
		fill.position.y = -GLASS_HEIGHT_M * 0.04
		g.add_child(fill)
		g.shattered.connect(_on_glass_shattered)
		tray.add_child(g)
		_glasses.append(g)
	Events.explosion.connect(_on_explosion)


func glasses() -> Array[IcedTeaGlass]:
	return _glasses


func _on_glass_shattered(glass: IcedTeaGlass) -> void:
	broken_count += 1
	_play_break(glass.global_position)
	glass_broken.emit(broken_count)
	if broken_count >= GLASS_COUNT and not board_turned:
		board_turned = true
		_turn_board()
		all_broken.emit()


func _on_explosion(origin: Vector3, radius: float, _force: float, _source: Node) -> void:
	for g: IcedTeaGlass in _glasses:
		if not g.is_broken and g.global_position.distance_to(origin) <= radius + BLAST_REACH_M:
			g.shatter()


func _turn_board() -> void:
	var board: Node3D = get_node_or_null(^"Board")
	if board == null:
		return
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		board.rotation.y = PI
		return
	_flip = create_tween()
	_flip.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip.tween_property(board, "rotation:y", PI, FLIP_TIME_S)


func _play_break(at: Vector3) -> void:
	var stream: AudioStream = WorldSfx.next(BREAK_SOUND)
	if stream == null or not is_inside_tree():
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = AudioBuses.resolve_bus_name(AudioBuses.BUS_SFX)
	player.unit_size = 8.0
	player.max_distance = 50.0
	player.pitch_scale = WorldSfx.pitch()
	add_child(player)
	player.global_position = at
	player.play()
	get_tree().create_timer(stream.get_length() + 0.2).timeout.connect(player.queue_free)
