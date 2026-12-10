extends CanvasLayer
## Proof sheet for the player-airborne contract (#524). Drives a real Player through a jump, a
## blast launch and a plain launch, and draws the cause it reported in the air, after landing, and
## what Events.player_landed said.

const PLAYER_SCENE := preload("res://player/player.tscn")

var _y: float = 96.0
var _landings: Array = []


func _ready() -> void:
	_rect(Vector2.ZERO, Vector2(1280, 720), Color("14110f"))
	_text("Player airborne cause: jump, blast, other", Vector2(24, 24), 28)
	Events.player_landed.connect(_on_landed)
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)
	var player: Player = PLAYER_SCENE.instantiate() as Player
	world.add_child(player)
	add_child(world)
	await _ticks(5)
	_landings.clear()
	Input.action_press(&"jump")
	await _ticks(3)
	Input.action_release(&"jump")
	await _report("Jump", player)
	player.launch(Vector3(0.0, 9.0, 0.0), &"blast")
	await _report("Satchel / explosion knockback (launch with blast)", player)
	player.launch(Vector3(0.0, 6.0, 0.0))
	await _report("Launch with no cause (rage dash)", player)


func _on_landed(cause: StringName, _pos: Vector3, air: float) -> void:
	_landings.append([cause, air])


func _report(title: String, player: Player) -> void:
	await _ticks(3)
	var in_air: StringName = player.airborne_cause()
	var guard: int = 0
	while player.airborne_cause() != &"ground" and guard < 900:
		await _ticks(1)
		guard += 1
	await _ticks(3)
	var landed: String = "no landing"
	var ok: bool = false
	if _landings.size() == 1:
		landed = "player_landed(%s, air time %.2f s)" % [_landings[0][0], _landings[0][1]]
		ok = _landings[0][0] == in_air and _landings[0][1] > 0.0 and player.air_actions_used.is_empty()
	_landings.clear()
	_rect(Vector2(24, _y), Vector2(14, 14), Color("3d9a50") if ok else Color("c0392b"))
	_text(title, Vector2(52, _y - 10), 22)
	_text("in the air: %s   after landing: %s   air_actions_used empty: %s" % [in_air, player.airborne_cause(), player.air_actions_used.is_empty()], Vector2(52, _y + 18), 15, Color("a89f91"))
	_text(landed, Vector2(52, _y + 40), 15, Color("a89f91"))
	_y += 96.0


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _rect(at: Vector2, size: Vector2, color: Color) -> void:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = color
	add_child(rect)


func _text(value: String, at: Vector2, font_size: int, color := Color("efe6d8")) -> void:
	var label := Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
