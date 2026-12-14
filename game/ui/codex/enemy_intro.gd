class_name EnemyIntro
extends CanvasLayer
## #1953 / #2019: the first time an enemy type comes into view (within `Tune.data.codex_intro_range_m`)
## the fight freezes and the camera cuts to the enemy's entrance, `res://enemies/<id>/hero_shot.tscn`
## (root `HeroShot`, `Camera3D` `Shot`, animation `hero`, meta `plate_at`); without one, the spinning
## model stands in. Its name slams in on a plate, then the full card holds until a key is pressed.
## Instanced by the HUD. Once per save (`EnemyCodex`), never during a parry tell, a grapple or a death.
## A key during the entrance skips to the card; on the card it leaves. Both act on release, so the
## press never reaches the game. After it, enemies stay still for `HOLD_S`. With the `enemy_intros`
## option off the enemy is only recorded.

signal shown(id: StringName)
signal closed(id: StringName)
## The hit of the name landing, for audio.
signal name_slammed(id: StringName)

enum Phase { NONE, ENTRANCE, CARD }

const SettingsScript := preload("res://ui/options/settings.gd")
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const SCAN_S := 0.2
const WORLD_MASK := 1
## Nobody attacks for this long after the card closes.
const HOLD_S := 0.6
## A key pressed in the first instants of the entrance is a mashed fight key, not a skip.
const SKIP_DELAY_S := 0.25
const SLOW_S := 0.3
const SLOW_SPEED := 0.35
const PATH_SAMPLES := 16
## Entrance length without a hero shot, and when the name lands in it.
const FALLBACK_S: Dictionary[StringName, float] = {
	&"jackal_claw": 2.0, &"jackal_pouncer": 2.0, &"scrap_kite": 3.0, &"brute": 5.0, &"herald": 5.0,
}
const FALLBACK_SLAM := 0.35
## The camera turns this far left of the shot's own aim, so the enemy sits in the free right side and the
## plates on the left never cover it. A shot may set meta `shift_deg` for its own framing. A big enemy that a
## turn alone cannot clear also sets `card_back_m` (the camera pulls back, so it gets smaller) and
## `card_tilt_deg` (positive looks up, so it sits lower); both ease in from the name slam and are whole on
## the card. The lit pass draws the enemy alone, so a camera pulled behind a wall still sees it.
const CARD_SHIFT_DEG := 9.0

## The `EnemyCodex` read and written; empty = the autoload. Tests and proofs may set their own.
var codex: Node
## id -> scene path replacing `enemies/<id>/hero_shot.tscn` (tests and proofs).
var shot_paths: Dictionary = {}

var _id: StringName = &""
var _phase: Phase = Phase.NONE
var _open_s := 0.0
var _armed := false
var _scan_left := 0.0
var _gap_left := 0.0
var _grappling := false
var _dead := false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _previous_camera: Camera3D
var _enemy: Node3D
var _enemy_was_visible := true
var _shot: Node3D
var _shot_camera: Camera3D
var _anim: AnimationPlayer
var _shot_viewport: SubViewport
var _entrance_s := 0.0
var _length_s := 0.0
var _plate_at := 0.0
var _slow_left := 0.0
var _slammed := false
var _hold_left := 0.0
## [{ "node": Node, "mode": ProcessMode, "bodies": [[CollisionObject3D, DisableMode]] }]
var _held: Array[Dictionary] = []
var _view: EnemyModelView
## The entry `_view` already holds, so the cut need not build its model.
var _view_id: StringName = &""
## Entrances built when their wave started, waiting hidden for the cut (#2165).
var _prebuilt: Dictionary[StringName, Node3D] = {}

var _lit: EntranceLight
var _shifted_basis := Basis()
var _base_basis := Basis()
var _shifted_position := Vector3()
var _base_position := Vector3()

@onready var _root: Control = %Root
@onready var _hero_view: TextureRect = %HeroView
@onready var _dim: Control = %Dim
@onready var _shade: Control = %Shade
@onready var _world_dim: TextureRect = %WorldDim
@onready var _enemy_view: TextureRect = %EnemyView
@onready var _border: Control = %Border
@onready var _view_slot: Control = %ViewSlot
@onready var _name_plate: Label = %NamePlate
@onready var _card: Control = %Card
@onready var _line: Label = %LineLabel
@onready var _facts: Label = %FactsLabel
@onready var _beat: Label = %BeatLabel
@onready var _hint: Label = %HintLabel


func _ready() -> void:
	if codex == null:
		codex = EnemyCodex
	add_to_group(&"enemy_intro")
	_view = EnemyModelView.new()
	_view.spin = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_slot.add_child(_view)
	_root.visible = false
	_hero_view.visible = false
	Events.grapple_started.connect(func(_point: Node3D) -> void: _grappling = true)
	Events.grapple_ended.connect(func() -> void: _grappling = false)
	Events.player_died.connect(func() -> void: _dead = true)
	Events.player_respawned.connect(_on_respawned)
	Events.wave_started.connect(_on_wave_started)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	if is_open():
		_release()
	_end_hold()


func is_open() -> bool:
	return _phase != Phase.NONE


## Takes over an entrance the level's warm-up built (`path` = `res://enemies/<id>/hero_shot.tscn`).
func adopt_shot(path: String, shot: Node3D) -> void:
	var id := StringName(path.get_base_dir().get_file())
	if CodexEntries.find(id).is_empty() or _prebuilt.has(id):
		return
	shot.get_parent().remove_child(shot)
	shot.transform = Transform3D.IDENTITY
	shot.visible = false
	shot.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(shot)
	_prebuilt[id] = shot
	# Behind the loading cover: the first entrance's card model too, a whole enemy build (#2165).
	if _view_id == &"" and not is_open():
		_fill_view(id, CodexEntries.find(id))


func _fill_view(id: StringName, entry: Dictionary) -> void:
	if _view_id != id:
		_view.show_entry(entry)
		_view_id = id


## The entrance built ahead for `id` and not yet shown, or null.
func prebuilt_shot(id: StringName) -> Node3D:
	return _prebuilt.get(id)


## True on the full card, false while the entrance plays.
func is_card_shown() -> bool:
	return _phase == Phase.CARD


func showing_id() -> StringName:
	return _id


## The hero shot playing or frozen behind the card, or null.
func hero_shot() -> Node3D:
	return _shot


## True when the shot's camera path hit a wall and it plays in its own world.
func is_in_own_world() -> bool:
	return _shot_viewport != null


func _process(delta: float) -> void:
	if _phase == Phase.ENTRANCE:
		_advance_entrance(delta)
		return
	if _phase == Phase.CARD:
		_open_s += delta
		_hint.visible = _open_s >= Tune.data.codex_intro_close_delay_s
		return
	if get_tree().paused:
		return
	if _hold_left > 0.0:
		_hold_left -= delta
		if _hold_left <= 0.0:
			_end_hold()
	_gap_left -= delta
	_scan_left -= delta
	if _scan_left > 0.0 or _gap_left > 0.0:
		return
	_scan_left = SCAN_S
	scan()


## Looks for an unmet enemy in view and introduces the first one. `_process` calls it.
func scan() -> void:
	if is_open() or is_blocked():
		return
	if DisplayServer.get_name() == "headless" and not bool(codex.get(&"intros_in_headless")):
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for node: Node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or enemy.get(&"is_dead") == true:
			continue
		var id: StringName = CodexEntries.id_for_scene(enemy.scene_file_path)
		if id == &"" or codex.call(&"has_seen", id) or not _in_view(camera, enemy):
			continue
		codex.call(&"mark_seen", id)
		if bool(SettingsScript.shared().get_value(&"enemy_intros")):
			play(id, enemy)
		return


## True during a parry tell, a grapple or a death.
func is_blocked() -> bool:
	if _grappling or _dead:
		return true
	var tree: SceneTree = get_tree()
	for screen: Node in tree.get_nodes_in_group(&"death_screen"):
		if screen.has_method(&"is_open") and bool(screen.call(&"is_open")):
			return true
	if not tree.get_nodes_in_group(ParryableAttack.GROUP).is_empty():
		return true
	for enemy: Node in tree.get_nodes_in_group(&"enemy"):
		if enemy.has_method(&"is_parryable") and bool(enemy.call(&"is_parryable")):
			return true
		for part: Node in enemy.find_children("*", "Node3D", true, false):
			if part is ParryTell and (part as ParryTell).is_active():
				return true
	return false


## The whole sequence: entrance, name slam, card. `enemy` null = no hero shot.
func play(id: StringName, enemy: Node3D = null) -> void:
	var entry: Dictionary = CodexEntries.find(id)
	if entry.is_empty() or is_open():
		return
	_open(id, entry)
	_phase = Phase.ENTRANCE
	_entrance_s = 0.0
	_slow_left = 0.0
	_slammed = false
	_card.visible = false
	_dim.visible = false
	_shade.visible = false
	_world_dim.visible = false
	_enemy_view.visible = false
	_name_plate.visible = false
	_border.visible = false
	_enemy = enemy
	if enemy != null and _start_shot(id, entry, enemy):
		_view_slot.visible = false
	else:
		_length_s = FALLBACK_S.get(id, 3.0)
		_plate_at = _length_s * FALLBACK_SLAM
		_view_slot.visible = true
		_dim.visible = true


## The full card at once, without an entrance.
func show_card(id: StringName) -> void:
	var entry: Dictionary = CodexEntries.find(id)
	if entry.is_empty() or is_open():
		return
	_open(id, entry)
	_slammed = true
	_length_s = 0.0
	_name_plate.visible = true
	_name_plate.scale = Vector2.ONE
	_border.visible = true
	_view_slot.visible = true
	_view_slot.scale = Vector2.ONE
	_to_card()


func close() -> void:
	if not is_open():
		return
	var id: StringName = _id
	_release()
	_gap_left = Tune.data.codex_intro_gap_s
	_start_hold()
	UiSfx.play(&"pause_close")
	closed.emit(id)


func _open(id: StringName, entry: Dictionary) -> void:
	_end_hold()
	_id = id
	_open_s = 0.0
	_armed = false
	_fill_view(id, entry)
	_name_plate.text = entry["name"]
	_line.text = entry["line"]
	_facts.text = CodexEntries.facts(entry, _view.weakpoint_ids)
	_beat.text = entry["beat"]
	_hint.visible = false
	_root.visible = true
	_previous_mouse_mode = Input.mouse_mode
	_phase = Phase.CARD
	get_tree().paused = true
	shown.emit(id)


func _to_card() -> void:
	if _anim != null:
		# The card holds the last pose.
		_anim.seek(_length_s, true, true)
	if not _slammed:
		_slam()
	_phase = Phase.CARD
	_open_s = 0.0
	_armed = false
	_card.visible = true
	_shade.visible = true
	_dim.visible = _shot == null
	UiSfx.play(&"pause_open")


func _advance_entrance(delta: float) -> void:
	_open_s += delta
	var speed := 1.0
	if _slow_left > 0.0:
		_slow_left -= delta
		speed = SLOW_SPEED
	_entrance_s += delta * speed
	if _anim != null:
		_anim.advance(delta * speed)
	if not _slammed and _entrance_s >= _plate_at:
		_slam()
		_slow_left = SLOW_S
	if _entrance_s >= _length_s:
		_to_card()


func _slam() -> void:
	_slammed = true
	_name_plate.visible = true
	_border.visible = true
	_name_plate.pivot_offset = _name_plate.size * 0.5
	_name_plate.scale = Vector2(1.7, 1.7)
	var tween: Tween = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_name_plate, "scale", Vector2.ONE, 0.12) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# The punch-in: the lens (or the model) jumps closer and settles back.
	if _shot_camera != null:
		var fov: float = _shot_camera.fov
		_shot_camera.fov = fov * 0.88
		tween.tween_property(_shot_camera, "fov", fov, 0.25)
	else:
		_view_slot.pivot_offset = _view_slot.size * 0.5
		_view_slot.scale = Vector2(1.12, 1.12)
		tween.tween_property(_view_slot, "scale", Vector2.ONE, 0.25)
	UiSfx.play(&"pause_open", 0.6)
	name_slammed.emit(_id)


## Deferred: the wave is still being set up while the signal runs.
func _on_wave_started(arena_id: StringName, wave: int) -> void:
	_prebuild_wave.call_deferred(arena_id, wave)


## Building an entrance takes 100-200 ms, so each unmet enemy of the wave gets its own built now, while
## the chutes play their tell, not on the frame the camera cuts to it (#2165).
func _prebuild_wave(arena_id: StringName, wave: int) -> void:
	if DisplayServer.get_name() == "headless" and not bool(codex.get(&"intros_in_headless")):
		return
	if not bool(SettingsScript.shared().get_value(&"enemy_intros")):
		return
	for node: Node in get_tree().get_nodes_in_group(&"arena_checkpoint_source"):
		var arena := node as Arena
		if arena == null or arena.resolved_arena_id() != arena_id or wave > arena.waves.size() \
				or arena.waves[wave - 1] == null:
			continue
		for spawn: Resource in arena.waves[wave - 1].spawns:
			if spawn == null or not spawn.call(&"is_valid"):
				continue
			var scene: PackedScene = spawn.get(&"enemy_scene")
			var id: StringName = CodexEntries.id_for_scene(scene.resource_path)
			if id == &"" or id == _id or _prebuilt.has(id) or bool(codex.call(&"has_seen", id)):
				continue
			var shot: Node3D = _build_shot(id, CodexEntries.find(id))
			if shot != null:
				shot.visible = false
				shot.process_mode = Node.PROCESS_MODE_DISABLED
				_prebuilt[id] = shot


## The entrance of `id` as a child of this node, or null if it has none.
func _build_shot(id: StringName, entry: Dictionary) -> Node3D:
	var path: String = shot_paths.get(id, String(entry["scene"]).get_base_dir() + "/hero_shot.tscn")
	if not ResourceLoader.exists(path):
		return null
	var shot := (load(path) as PackedScene).instantiate() as Node3D
	if shot != null:
		add_child(shot)
	return shot


## Puts the enemy's hero shot where the enemy stands. False = no usable shot.
func _start_shot(id: StringName, entry: Dictionary, enemy: Node3D) -> bool:
	_previous_camera = get_viewport().get_camera_3d()
	# In the tree before the check: a shot may build its animation in `_ready` (the Kite's does).
	var shot: Node3D = _prebuilt.get(id)
	_prebuilt.erase(id)
	if shot == null:
		shot = _build_shot(id, entry)
	if shot == null:
		return false
	shot.transform = enemy.global_transform.orthonormalized()
	shot.position.y = _floor_under(enemy)
	shot.visible = true
	shot.process_mode = Node.PROCESS_MODE_INHERIT
	var camera := shot.get_node_or_null(^"Shot") as Camera3D
	var players: Array[Node] = shot.find_children("*", "AnimationPlayer", false, false)
	var anim: AnimationPlayer = players[0] as AnimationPlayer if not players.is_empty() else null
	if camera == null or anim == null or not anim.has_animation(&"hero"):
		push_warning("EnemyIntro: %s does not follow the hero shot contract" % shot.scene_file_path)
		remove_child(shot)
		shot.free()
		return false
	_shot = shot
	_shot_camera = camera
	_anim = anim
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_length_s = _anim.get_animation(&"hero").length
	_plate_at = clampf(float(_shot.get_meta(&"plate_at", _length_s * 0.5)), 0.0, _length_s)
	_anim.play(&"hero")
	var blocked: bool = _path_blocked(enemy)
	_anim.seek(0.0, true, true)
	_enemy_was_visible = enemy.visible
	enemy.visible = false
	if blocked:
		_move_to_own_world()
	_shot_camera.make_current()
	_shifted_basis = Basis()
	_shifted_position = Vector3(INF, INF, INF)
	_anim.advance(0.0)
	_light_enemy()
	_shift_camera()
	if not RenderingServer.frame_pre_draw.is_connected(_shift_camera):
		RenderingServer.frame_pre_draw.connect(_shift_camera)
	return true


## Turns the shot camera left of what the animation aimed, so the enemy sits right of the plates, and
## points the lit pass at the same view. The animation rewrites the pose when it plays or seeks, so a value
## that is not the one set here last is a fresh one to frame from (never framed twice).
func _shift_camera() -> void:
	if _shot_camera == null or not is_instance_valid(_shot_camera):
		return
	var weight: float = _card_weight()
	if _shot_camera.basis != _shifted_basis:
		_base_basis = _shot_camera.basis
	if _shot_camera.position != _shifted_position:
		_base_position = _shot_camera.position
	var yaw: float = deg_to_rad(float(_shot.get_meta(&"shift_deg", CARD_SHIFT_DEG)))
	var tilt: float = deg_to_rad(float(_shot.get_meta(&"card_tilt_deg", 0.0))) * weight
	_shot_camera.basis = _base_basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	_shifted_basis = _shot_camera.basis
	var back: float = float(_shot.get_meta(&"card_back_m", 0.0)) * weight
	_shot_camera.position = _base_position + _base_basis.z.normalized() * back
	_shifted_position = _shot_camera.position
	if _lit != null:
		_lit.sync()


## 0 until the name slams in, 1 on the card.
func _card_weight() -> float:
	if _phase == Phase.CARD:
		return 1.0
	return smoothstep(_plate_at, maxf(_length_s, _plate_at + 0.01), _entrance_s)


## The dark, coarse comic dot screen over the world, as one repeating cell: two values, no soft glow. A
## plain texture, so it has no shader of its own to compile on the first entrance.
static func _dot_screen() -> ImageTexture:
	var cell := Image.create_empty(5, 5, false, Image.FORMAT_RGBA8)
	cell.fill(Color(0.05, 0.03, 0.04, 0.82))
	cell.fill_rect(Rect2i(1, 1, 3, 3), Color(0.05, 0.03, 0.04, 0.95))
	return ImageTexture.create_from_image(cell)


## The world goes dark and dotted; the enemy is drawn again over it, lit (`EntranceLight`).
func _light_enemy() -> void:
	_lit = EntranceLight.new()
	if not _lit.setup(_shot, _shot_camera, Vector2i(get_viewport().get_visible_rect().size)):
		_lit.free()
		_lit = null
		return
	_enemy_view.texture = _lit.texture
	_enemy_view.visible = true
	if _world_dim.texture == null:
		_world_dim.texture = _dot_screen()
	_world_dim.visible = true


## The height a shot's root stands at: the floor under the enemy, so a flyer's shot keeps its ground
## (the Kite ends hovering above its root). The enemy's own height if there is no floor below.
func _floor_under(enemy: Node3D) -> float:
	var from: Vector3 = enemy.global_position + Vector3.UP * 0.3
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0, WORLD_MASK)
	var space: PhysicsDirectSpaceState3D = enemy.get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for attempt: int in 4:
		query.exclude = skip
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			break
		if not hit["collider"] is CharacterBody3D and hit["collider"] != enemy:
			return (hit["position"] as Vector3).y
		skip.append(hit["rid"])
	return enemy.global_position.y


## Walks the camera through the whole animation: does it cross or end up behind level geometry?
func _path_blocked(enemy: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = _shot.get_world_3d().direct_space_state
	var height: Variant = enemy.get(&"hit_center_height_m")
	var heart: Vector3 = enemy.global_position + Vector3.UP * (float(height) if height != null else 1.0)
	var last: Vector3 = heart
	for i: int in PATH_SAMPLES + 1:
		_anim.seek(_length_s * i / PATH_SAMPLES, true, true)
		var at: Vector3 = _shot_camera.global_position
		if _hits_level(space, heart, at, enemy) or (i > 0 and _hits_level(space, last, at, enemy)):
			return true
		last = at
	return false


func _hits_level(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, enemy: Node3D) -> bool:
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK))
	# Walls here are StaticBody3D, CSG shapes or grid maps; only characters don't count as level.
	return not hit.is_empty() and not hit["collider"] is CharacterBody3D \
			and hit["collider"] != enemy and not enemy.is_ancestor_of(hit["collider"])


## A world of its own with the level's sky and sun, shown full screen.
func _move_to_own_world() -> void:
	var level: World3D = _shot.get_world_3d()
	_shot_viewport = SubViewport.new()
	_shot_viewport.own_world_3d = true
	_shot_viewport.msaa_3d = Viewport.MSAA_2X
	_shot_viewport.size = Vector2i(get_viewport().get_visible_rect().size)
	add_child(_shot_viewport)
	var environment: Environment = level.environment
	if environment == null:
		environment = level.fallback_environment
	if environment != null:
		var world := WorldEnvironment.new()
		world.environment = environment
		_shot_viewport.add_child(world)
	for node: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var sun := node as DirectionalLight3D
		if sun.get_world_3d() == level and sun.is_visible_in_tree():
			var copy := sun.duplicate() as DirectionalLight3D
			copy.transform = sun.global_transform
			_shot_viewport.add_child(copy)
			break
	remove_child(_shot)
	_shot_viewport.add_child(_shot)
	_hero_view.texture = _shot_viewport.get_texture()
	_hero_view.visible = true


func _release() -> void:
	_id = &""
	_phase = Phase.NONE
	_root.visible = false
	_view.clear()
	_view_id = &""
	if _shot != null:
		var was_own_world: bool = _shot_viewport != null
		_shot.get_parent().remove_child(_shot)
		_shot.queue_free()
		_shot = null
		_shot_camera = null
		_anim = null
		_lit = null
		if RenderingServer.frame_pre_draw.is_connected(_shift_camera):
			RenderingServer.frame_pre_draw.disconnect(_shift_camera)
		if not was_own_world and is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
			_previous_camera.make_current()
	_enemy_view.texture = null
	_enemy_view.visible = false
	_world_dim.visible = false
	if _shot_viewport != null:
		_shot_viewport.queue_free()
		_shot_viewport = null
		_hero_view.texture = null
		_hero_view.visible = false
	if is_instance_valid(_enemy):
		_enemy.visible = _enemy_was_visible
	_enemy = null
	_enemy_was_visible = true
	_previous_camera = null
	if is_inside_tree():
		get_tree().paused = false
	Input.mouse_mode = _previous_mouse_mode


## Freezes the enemies (not their hitboxes) for a moment after the card, so nobody attacks a player
## whose eyes are only just back.
func _start_hold() -> void:
	_end_hold()
	_hold_left = HOLD_S
	for node: Node in get_tree().get_nodes_in_group(&"enemy"):
		var bodies: Array[Node] = node.find_children("*", "CollisionObject3D", true, false)
		if node is CollisionObject3D:
			bodies.append(node)
		var saved: Array = []
		for body: Node in bodies:
			var object := body as CollisionObject3D
			saved.append([object, object.disable_mode])
			object.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		_held.append({"node": node, "mode": node.process_mode, "bodies": saved})
		node.process_mode = Node.PROCESS_MODE_DISABLED


func _end_hold() -> void:
	_hold_left = 0.0
	for entry: Dictionary in _held:
		if not is_instance_valid(entry["node"]):
			continue
		(entry["node"] as Node).process_mode = entry["mode"]
		for pair: Array in entry["bodies"]:
			if is_instance_valid(pair[0]):
				(pair[0] as CollisionObject3D).disable_mode = pair[1]
	_held.clear()


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	var wait: float = SKIP_DELAY_S if _phase == Phase.ENTRANCE else Tune.data.codex_intro_close_delay_s
	if event.is_echo() or _open_s < wait:
		return
	if event.is_pressed():
		_armed = true
	elif _armed:
		if _phase == Phase.ENTRANCE:
			_to_card()
		else:
			close()


func _on_respawned() -> void:
	_dead = false
	_grappling = false


func _in_view(camera: Camera3D, enemy: Node3D) -> bool:
	var height: Variant = enemy.get(&"hit_center_height_m")
	var at: Vector3 = enemy.global_position + Vector3.UP * (float(height) if height != null else 1.0)
	if camera.global_position.distance_to(at) > Tune.data.codex_intro_range_m:
		return false
	if not camera.is_position_in_frustum(at):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, at, WORLD_MASK)
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	# Only level geometry hides an enemy; other bodies (the player, other enemies) don't.
	return hit.is_empty() or not hit["collider"] is StaticBody3D or enemy.is_ancestor_of(hit["collider"])


func _fit() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
	_hero_view.size = view
	if _shot_viewport != null:
		_shot_viewport.size = Vector2i(view)
