class_name L3IcedTea
extends Node3D
## A joke in the Slanted Bazaar (#2211, #2234): an empty café table and a hand-painted board. Walk up,
## press Order, and a full-screen comic page stages the order of FOUR ICED TEAS; then one second of dead
## silence, and the four glasses stand on the table. Shoot all four and the board swings round to say
## GOOD CALL. No points, no pickup, no Ledger entry (the glasses are not `Breakable`s and carry no
## `marked_prop` group). The table and board have no collision; only the glasses are hit.
## The comic plays once per run of the game. An `iced_tea.ogg` next to the exe replaces the built-in sound.

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const Page := preload("res://ui/comic/iced_tea/iced_tea_page.gd")
const COMIC_PLAYER := preload("res://ui/cinematic/comic_player.tscn")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
## The glass-break the game already has (`BreakFx.KIND_SOUND["lamp"]`).
const BREAK_SOUND := &"sfx_break_glass_lamp"
const CLIP_NAME := "iced_tea.ogg"
const GLASS_COUNT := 4
const GLASS_SPACING_M := 0.3
const GLASS_RADIUS_M := 0.06
const GLASS_HEIGHT_M := 0.25
## Sides of the glass meshes (the engine's default 64 broke the level's triangle budget).
const GLASS_SIDES := 12
const TABLETOP_Y := 0.74
const FLIP_TIME_S := 0.9
const BLAST_REACH_M := 0.5
const USE_RADIUS_M := 2.5
const SILENCE_S := 1.0
## A key already going down as the page opens must not skip it.
const SKIP_GRACE_S := 0.3

## Fired once, when the fourth glass has broken.
signal all_broken
## A glass broke (running count).
signal glass_broken(count: int)
## The page is over (or was skipped) and the glasses stand on the table.
signal served

## Ordered already in this run of the game: the glasses just stand there on the next visit.
static var ordered_this_run: bool = false

var broken_count: int = 0
var board_turned: bool = false
## Where `iced_tea.ogg` is looked for. Empty: the folder of the exe.
var clip_dir: String = ""
var comic: ComicPlayer
var _glasses: Array[IcedTeaGlass] = []
var _flip: Tween
var _prompt: Label3D
var _clip: AudioStreamPlayer
var _age: float = 0.0
var _silence_left: float = -1.0
var _was_paused: bool = false
var _muted: Dictionary = {}


## One glass: a small static body that takes a hit and breaks.
class IcedTeaGlass extends StaticBody3D:
	signal shattered(glass: IcedTeaGlass)
	var is_broken: bool = false

	func apply_damage(amount: float, _source: Node = null, _is_weakpoint := false) -> float:
		if is_broken or not visible or amount <= 0.0:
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


## Takes the skip key before the comic player does (it only skips on a held key). It acts on the
## release, so the game never sees the button still held after the unpause (#2383).
class AnyKey extends Node:
	signal pressed

	## False while a press is too early to count.
	var can_arm: Callable
	## The key or button whose press counted; empty when none is down.
	var _armed: String = ""

	func _input(event: InputEvent) -> void:
		var id: String = ""
		if event is InputEventKey:
			id = "key%d_%d" % [(event as InputEventKey).keycode, (event as InputEventKey).physical_keycode]
		elif event is InputEventMouseButton:
			id = "mouse%d" % (event as InputEventMouseButton).button_index
		elif event is InputEventJoypadButton:
			id = "pad%d_%d" % [event.device, (event as InputEventJoypadButton).button_index]
		if id.is_empty() or event.is_echo():
			return
		get_viewport().set_input_as_handled()
		if event.is_pressed():
			if can_arm.call():
				_armed = id
		elif id == _armed:
			_armed = ""
			pressed.emit()


func _ready() -> void:
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.08, 0.06, 0.07)
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = 0.01
	var tea := StandardMaterial3D.new()
	tea.albedo_color = Color("8a4512") # iced tea brown
	tea.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED # it stands in the shade
	tea.next_pass = ink
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.82, 0.88, 0.84, 0.3)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.cull_mode = BaseMaterial3D.CULL_FRONT # only the far side, or the tea turns grey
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
		body.mesh = _can(GLASS_RADIUS_M, GLASS_RADIUS_M * 0.85, GLASS_HEIGHT_M, glass)
		g.add_child(body)
		var fill := MeshInstance3D.new()
		fill.mesh = _can(GLASS_RADIUS_M * 0.95, GLASS_RADIUS_M * 0.82, GLASS_HEIGHT_M * 0.9, tea)
		fill.position.y = -GLASS_HEIGHT_M * 0.03
		g.add_child(fill)
		g.shattered.connect(_on_glass_shattered)
		tray.add_child(g)
		_glasses.append(g)
	Events.explosion.connect(_on_explosion)
	_build_prompt()
	_set_served(ordered_this_run)


func _exit_tree() -> void:
	InteractGate.unregister_prompt(self)
	if is_ordering():
		_restore_game()


func _process(delta: float) -> void:
	var usable: bool = can_order()
	_prompt.visible = usable
	if usable:
		InteractGate.register_prompt(self)
	else:
		InteractGate.unregister_prompt(self)
	if is_ordering():
		_age += delta
		if _silence_left >= 0.0:
			_silence_left -= delta
			if _silence_left < 0.0:
				_serve()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and can_order():
		get_viewport().set_input_as_handled()
		order()


## Forgets the order, so the next visit starts with an empty table.
static func reset_run() -> void:
	ordered_this_run = false


func glasses() -> Array[IcedTeaGlass]:
	return _glasses


func is_ordering() -> bool:
	return comic != null


## True with the player at the table, no fight running and nothing ordered yet.
func can_order() -> bool:
	if ordered_this_run or is_ordering() or not is_inside_tree() or get_tree().paused:
		return false
	var skills: Node = get_node_or_null(^"/root/Skills")
	if skills != null and skills.has_method(&"is_open") and not bool(skills.call(&"is_open")):
		return false
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return player != null and player.global_position.distance_to(global_position) <= USE_RADIUS_M


## Plays the comic with the world stopped, so nothing can hurt the player meanwhile.
func order() -> void:
	if ordered_this_run or is_ordering() or not is_inside_tree():
		return
	ordered_this_run = true
	_prompt.visible = false
	InteractGate.unregister_prompt(self)
	_age = 0.0
	_silence_left = -1.0
	_was_paused = get_tree().paused
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBuses.ensure_loaded()
	for bus: StringName in [AudioBuses.BUS_MUSIC, AudioBuses.BUS_AMBIENCE]:
		var index: int = AudioServer.get_bus_index(bus)
		if index >= 0:
			_muted[index] = AudioServer.is_bus_mute(index)
			AudioServer.set_bus_mute(index, true)
	comic = COMIC_PLAYER.instantiate()
	add_child(comic)
	var keys := AnyKey.new()
	comic.add_child(keys)
	keys.can_arm = func() -> bool: return _age >= SKIP_GRACE_S
	keys.pressed.connect(skip)
	comic.finished.connect(_on_comic_finished)
	comic.panel_started.connect(_on_panel_started)
	_clip = _own_clip()
	if _clip != null:
		comic.add_child(_clip)
		_clip.play()
	comic.play(Page.build())


## Ends the page now and serves the glasses, without the silence.
func skip() -> void:
	if not is_ordering():
		return
	if comic.playing:
		comic.skip()
	_serve()


func _on_comic_finished() -> void:
	if _clip != null:
		_clip.stop()
	# Dead silence, the last picture held.
	_silence_left = SILENCE_S


func _serve() -> void:
	if not is_ordering():
		return
	_restore_game()
	_set_served(true)
	served.emit()


func _restore_game() -> void:
	var page: ComicPlayer = comic
	comic = null
	_clip = null
	_silence_left = -1.0
	page.queue_free()
	for index: int in _muted:
		AudioServer.set_bus_mute(index, _muted[index])
	_muted.clear()
	process_mode = Node.PROCESS_MODE_INHERIT
	if is_inside_tree():
		get_tree().paused = _was_paused or _pause_card_open()


## A focus loss during the page opened a pause card: stay paused behind it.
func _pause_card_open() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"pause_menu"):
		if node.call(&"is_menu_open"):
			return true
	return false


func _set_served(on: bool) -> void:
	for g: IcedTeaGlass in _glasses:
		g.visible = on and not g.is_broken
		g.collision_layer = 1 if g.visible else 0


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.name = "Prompt"
	_prompt.position = Vector3(0.45, 1.35, 0.0)
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.pixel_size = 0.004
	_prompt.font_size = 64
	_prompt.outline_size = 14
	_prompt.modulate = Color(0.96, 0.93, 0.87)
	_prompt.outline_modulate = Color(0.08, 0.06, 0.07)
	_prompt.visible = false
	add_child(_prompt)
	InputGlyphsScript.watch(self, _refresh_prompt)
	_refresh_prompt()


func _refresh_prompt() -> void:
	var pad: bool = InputGlyphsScript.using_gamepad(get_tree()) if is_inside_tree() else false
	_prompt.text = "%s  Order" % InputGlyphsScript.get_action_label(&"interact", pad)


## The player's own `iced_tea.ogg` beside the exe, or null (missing or broken: the built-in sound).
func _own_clip() -> AudioStreamPlayer:
	var dir: String = clip_dir if not clip_dir.is_empty() else OS.get_executable_path().get_base_dir()
	var path: String = dir.path_join(CLIP_NAME)
	if not FileAccess.file_exists(path):
		return null
	var stream: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(path)
	if stream == null or stream.get_length() <= 0.0:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = AudioBuses.resolve_bus_name(AudioBuses.BUS_SFX)
	return player


## The built-in sound: a table slam, then every glass a boss hit and breaking glass, louder each time.
func _on_panel_started(index: int) -> void:
	if _clip != null:
		return
	if index == 0:
		_voice(load("res://audio/sfx/boss/sfx_boss_slam_impact_01.ogg"), -6.0, 1.0)
	var hit: int = index - Page.FIRST_GLASS
	if hit >= 0:
		var volume: float = -9.0 + 3.0 * hit
		_voice(load("res://audio/sfx/boss/sfx_boss_slam_impact_0%d.ogg" % (1 + hit % 2)),
				volume, 1.15 - 0.15 * hit)
		_voice(load("res://audio/sfx/combat/sfx_combat_parry_clang_0%d.ogg" % (1 + hit % 3)),
				volume - 3.0, 1.0)
		_voice(WorldSfx.next(BREAK_SOUND), volume - 4.0, 1.4 - 0.1 * hit)


func _voice(stream: AudioStream, volume_db: float, pitch: float) -> void:
	if stream == null or comic == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = AudioBuses.resolve_bus_name(AudioBuses.BUS_SFX)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	comic.add_child(player)
	player.play()


func _can(top: float, bottom: float, height: float, material: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = GLASS_SIDES
	mesh.rings = 0
	mesh.material = material
	return mesh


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
		if g.visible and not g.is_broken and g.global_position.distance_to(origin) <= radius + BLAST_REACH_M:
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
