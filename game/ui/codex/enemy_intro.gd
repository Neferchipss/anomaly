class_name EnemyIntro
extends CanvasLayer
## #1953 / #2019 / #2255: the first time an enemy type comes into view (within
## `Tune.data.codex_intro_range_m`) the fight freezes and the camera travels from the player's eyes to
## the enemy's entrance, `res://enemies/<id>/hero_shot.tscn` (root `HeroShot`, `Camera3D` `Shot`,
## animation `hero`, meta `plate_at`). Its name slams in on a plate, then the Codex look sits on the
## live enemy (amber line to the weak point, cyan line to the parry tell, the short notes) for
## `CARD_S`, and the camera travels back to the gun. Instanced by the HUD, whose combat parts slide
## away and back. Once per save (`EnemyCodex`), never during a parry tell, a grapple or a death.
## Any key skips to the way back; it acts on release, so the press never reaches the game. After it,
## enemies stay still for `HOLD_S`. With the `enemy_intros` option off the enemy is only recorded.

signal shown(id: StringName)
signal closed(id: StringName)
## The hit of the name landing, for audio.
signal name_slammed(id: StringName)

enum Phase { NONE, TRAVEL_OUT, ENTRANCE, CARD, TRAVEL_BACK }

const SettingsScript := preload("res://ui/options/settings.gd")
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const SCAN_S := 0.2
const WORLD_MASK := 1
## Nobody attacks for this long after the card closes.
const HOLD_S := 0.6
## A key pressed in the first instants is a mashed fight key, not a skip.
const SKIP_DELAY_S := 0.25
## The camera's way from the player's eyes to the shot, and back.
const TRAVEL_S := 0.55
## The camera's last step onto the live enemy when the entrance ends.
const SETTLE_S := 0.35
## How long the Codex look holds before it leaves by itself.
const CARD_S := 2.0
const FADE_S := 0.3
## How far the combat HUD slides down as it leaves (design pixels).
const HUD_SLIDE := 90.0
## Heights tried, in turn, to carry the camera over cover that stands on its straight way.
## Under 1 the arc climbs and drops steeply: a view just behind cover is still cleared.
const ARC_SHAPE := 0.3
const LIFTS: Array[float] = [0.0, 0.8, 1.6, 2.4, 3.2, 4.5]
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
## How far the HUD has slid out on the way out (0 = in place, 1 = gone); the way back starts from here (#2287).
var _hud_out := 0.0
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
## Entrances built when their wave started, waiting hidden for the cut (#2165).
var _prebuilt: Dictionary[StringName, Node3D] = {}

var _lit: EntranceLight
## The intro's own eyes: every move between the player, the shot and the live enemy is this camera.
var _rig: Camera3D
## {at, turn, fov, h, v}: the move in progress, and how long it takes.
var _from: Dictionary = {}
var _to: Dictionary = {}
var _move_s := 0.0
var _move_t := 0.0
## How high the move in progress arcs.
var _lift := 0.0
var _entry: Dictionary = {}
var _shot_fov := 75.0
var _blocked := false
## The Codex look sits on this: the live enemy, or the shot when it has a world of its own.
var _subject: Node3D
## The HUD's `Root`, where it was before it slid away.
var _hud: Control
var _hud_at := Vector2.ZERO
var _hud_alpha := 1.0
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
@onready var _name_plate: Label = %NamePlate
@onready var _callouts: Control = %Callouts
@onready var _notes: Control = %Notes
@onready var _weak_note: PlateLabel = %WeakNote
@onready var _weak_heading: Label = %WeakHeading
@onready var _weak_line: Label = %WeakLine
@onready var _parry_note: PlateLabel = %ParryNote
@onready var _parry_heading: Label = %ParryHeading
@onready var _parry_line: Label = %ParryLine


func _ready() -> void:
	if codex == null:
		codex = EnemyCodex
	add_to_group(&"enemy_intro")
	_rig = Camera3D.new()
	add_child(_rig)
	_callouts.draw.connect(_draw_callouts)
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


## The entrance built ahead for `id` and not yet shown, or null.
func prebuilt_shot(id: StringName) -> Node3D:
	return _prebuilt.get(id)


## True while the Codex look holds.
func is_card_shown() -> bool:
	return _phase == Phase.CARD


## True while the entrance animation plays.
func is_shot_playing() -> bool:
	return _phase == Phase.ENTRANCE and _shot != null


## Where each callout line ends on the enemy, on screen: `weak` and `parry`, each present only while
## its note shows and the point is in front of the camera.
func callout_ends() -> Dictionary:
	var ends: Dictionary = {}
	if _phase != Phase.CARD or not is_instance_valid(_subject):
		return ends
	var camera: Camera3D = _shot_camera if _shot_viewport != null else get_viewport().get_camera_3d()
	if camera == null:
		return ends
	var points: Dictionary = {"weak": _weak_points(), "parry": _parry_points()}
	var notes: Dictionary = {"weak": _weak_note, "parry": _parry_note}
	for key: String in points:
		var at: PackedVector3Array = points[key]
		if (notes[key] as Control).visible and not at.is_empty() and not camera.is_position_behind(at[0]):
			ends[key] = camera.unproject_position(at[0])
	return ends


func showing_id() -> StringName:
	return _id


## The hero shot playing or frozen behind the card, or null.
func hero_shot() -> Node3D:
	return _shot


## True when the shot's camera path hit a wall and it plays in its own world.
func is_in_own_world() -> bool:
	return _shot_viewport != null


func _process(delta: float) -> void:
	match _phase:
		Phase.TRAVEL_OUT:
			_advance_travel_out(delta)
			return
		Phase.ENTRANCE:
			_advance_entrance(delta)
			return
		Phase.CARD:
			_advance_card(delta)
			return
		Phase.TRAVEL_BACK:
			_advance_travel_back(delta)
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


## The whole sequence: travel, entrance, name slam, the Codex look, travel back. `enemy` null = no
## camera moves at all (the plates alone).
func play(id: StringName, enemy: Node3D = null) -> void:
	var entry: Dictionary = CodexEntries.find(id)
	if entry.is_empty() or is_open():
		return
	_previous_camera = get_viewport().get_camera_3d()
	_enemy = enemy
	_open(id, entry)
	_phase = Phase.ENTRANCE
	if enemy != null and _prepare_shot(id, entry, enemy):
		if _previous_camera != null:
			_phase = Phase.TRAVEL_OUT
			_hud_out = 0.0
			_take_rig(_previous_camera)
			_move(_pose(_shot_camera), TRAVEL_S)
		else:
			_enter_shot()
	else:
		_length_s = FALLBACK_S.get(id, 3.0)
		_plate_at = _length_s * FALLBACK_SLAM


## The Codex plates at once, without an entrance.
func show_card(id: StringName) -> void:
	var entry: Dictionary = CodexEntries.find(id)
	if entry.is_empty() or is_open():
		return
	_open(id, entry)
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
	_entry = entry
	_open_s = 0.0
	_armed = false
	_entrance_s = 0.0
	_slow_left = 0.0
	_slammed = false
	_name_plate.text = entry["name"]
	var weak: Array = entry.get("weak_note", [])
	var parry: Array = entry.get("parry_note", [])
	_weak_heading.text = str(weak[0]) if weak.size() == 2 else ""
	_weak_line.text = str(weak[1]) if weak.size() == 2 else ""
	_parry_heading.text = str(parry[0]) if parry.size() == 2 else ""
	_parry_line.text = str(parry[1]) if parry.size() == 2 else ""
	_weak_note.visible = weak.size() == 2
	_parry_note.visible = parry.size() == 2
	for control: CanvasItem in [_name_plate, _border, _notes, _callouts, _dim, _shade, _world_dim, _enemy_view]:
		control.visible = false
		control.modulate.a = 1.0
	_root.visible = true
	_previous_mouse_mode = Input.mouse_mode
	_phase = Phase.CARD
	get_tree().paused = true
	shown.emit(id)


## The entrance is over (or there is none): the Codex look on the live enemy.
func _to_card() -> void:
	if _anim != null:
		# The entrance ends in its last pose.
		_anim.seek(_length_s, true, true)
	if not _slammed:
		_slam()
	_phase = Phase.CARD
	_open_s = 0.0
	_armed = false
	_shade.visible = true
	_notes.visible = true
	_callouts.visible = true
	_disconnect_shift()
	_subject = _enemy
	if _shot != null:
		_shift_camera()
		if _shot_viewport != null:
			# A shot in its own world keeps its actor: the live enemy is not in that world.
			_subject = _shot
		elif _previous_camera != null:
			_hand_to_live_enemy()
	elif is_instance_valid(_enemy) and _previous_camera != null:
		_take_rig(_previous_camera)
		_light_live_enemy()
		_move(_framing_of(_enemy), TRAVEL_S)
	_order_notes()
	_callouts.queue_redraw()
	UiSfx.play(&"pause_open")


## Swaps the shot's actor for the live enemy under the dark, and steps the camera onto it from the
## shot's last view: the same framing, moved by where the live one stands.
func _hand_to_live_enemy() -> void:
	var framed: Dictionary = _pose(_shot_camera)
	var actors: Array[Node3D] = EntranceLight.enemy_nodes(_shot)
	var actor: Vector3 = _centre(actors[0]) if not actors.is_empty() else _centre(_shot)
	_take_rig(_shot_camera)
	_drop_light()
	_shot.visible = false
	_enemy.visible = _enemy_was_visible
	framed["at"] = (framed["at"] as Vector3) + _centre(_visual(_enemy)) - actor
	_light_live_enemy()
	_move(framed, SETTLE_S)


func _advance_travel_out(delta: float) -> void:
	_open_s += delta
	var k: float = _advance_move(delta)
	_hud_out = k
	_slide_hud(k)
	if k >= 1.0:
		_slide_hud_end()
		_phase = Phase.ENTRANCE
		_enter_shot()


func _advance_card(delta: float) -> void:
	_open_s += delta
	_advance_move(delta)
	if _lit != null:
		# Without an entrance the dark has not come over the world yet.
		if _shot == null:
			var dark: float = clampf(_open_s / FADE_S, 0.0, 1.0)
			_world_dim.modulate.a = dark
			_enemy_view.modulate.a = dark
		_lit.sync()
	_callouts.queue_redraw()
	if _open_s >= CARD_S:
		_leave()


## Back to the gun. Without a move to undo, it just closes.
func _leave() -> void:
	var own_world: bool = _shot_viewport != null and _shot_camera.current
	if not is_instance_valid(_previous_camera) or not (_rig.current or own_world):
		close()
		return
	if own_world:
		_take_rig(_shot_camera)
	_disconnect_shift()
	if _shot != null and _shot_viewport == null and _shot.visible:
		# Skipped in the middle of the entrance: the live enemy takes over at once.
		_drop_light()
		_shot.visible = false
	if is_instance_valid(_enemy):
		_enemy.visible = _enemy_was_visible
	# Skipped on the way out: the HUD slides back from where it is, never from "gone".
	if _phase != Phase.TRAVEL_OUT:
		_hud_out = 1.0
	_phase = Phase.TRAVEL_BACK
	_move_t = 0.0
	for control: CanvasItem in [_name_plate, _border, _notes, _callouts, _shade]:
		control.visible = false
	_move(_pose(_previous_camera), TRAVEL_S)


func _advance_travel_back(delta: float) -> void:
	_open_s += delta
	var k: float = _advance_move(delta)
	var left: float = clampf(1.0 - _move_t / FADE_S, 0.0, 1.0)
	for control: CanvasItem in [_world_dim, _enemy_view, _dim]:
		control.modulate.a = minf(control.modulate.a, left)
	_hero_view.modulate.a = 1.0 - k
	if _lit != null:
		_lit.sync()
	_slide_hud(_hud_out * (1.0 - k))
	if k >= 1.0:
		close()


## {at, turn, fov, h, v} of a camera.
func _pose(camera: Camera3D) -> Dictionary:
	return {"at": camera.global_position, "turn": camera.global_basis.get_rotation_quaternion(),
			"fov": camera.fov, "h": camera.h_offset, "v": camera.v_offset}


## Makes the rig the eyes, exactly where `camera` is and seeing what it sees.
func _take_rig(camera: Camera3D) -> void:
	var world: Camera3D = _previous_camera if is_instance_valid(_previous_camera) else camera
	_rig.near = world.near
	_rig.far = world.far
	_rig.cull_mask = world.cull_mask
	_rig.environment = world.environment
	_rig.attributes = world.attributes
	_rig.compositor = world.compositor
	_rig.keep_aspect = world.keep_aspect
	_apply_pose(_pose(camera))
	_rig.make_current()


func _apply_pose(pose: Dictionary) -> void:
	_rig.global_transform = Transform3D(Basis(pose["turn"] as Quaternion), pose["at"] as Vector3)
	_rig.fov = pose["fov"]
	_rig.h_offset = pose["h"]
	_rig.v_offset = pose["v"]


func _move(to: Dictionary, seconds: float) -> void:
	_from = _pose(_rig)
	_to = to
	_move_s = seconds
	_move_t = 0.0
	_lift = _clear_lift(_from["at"], to["at"])


## Moves the rig along; the eased share done (1 = arrived, or nothing to do).
func _advance_move(delta: float) -> float:
	if _move_s <= 0.0:
		return 1.0
	_move_t += delta
	var k: float = smoothstep(0.0, 1.0, _move_t / _move_s)
	_apply_pose({"at": _arc(_from["at"], _to["at"], _lift, k),
			"turn": (_from["turn"] as Quaternion).slerp(_to["turn"], k),
			"fov": lerpf(_from["fov"], _to["fov"], k), "h": lerpf(_from["h"], _to["h"], k),
			"v": lerpf(_from["v"], _to["v"], k)})
	return 1.0 if _move_t >= _move_s else k


static func _arc(from: Vector3, to: Vector3, lift: float, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3.UP * lift * pow(maxf(sin(PI * k), 0.0), ARC_SHAPE)


## The lowest of `LIFTS` whose arc crosses no level geometry; straight if none does.
func _clear_lift(from: Vector3, to: Vector3) -> float:
	if not is_instance_valid(_enemy):
		return 0.0
	var space: PhysicsDirectSpaceState3D = _rig.get_world_3d().direct_space_state
	for lift: float in LIFTS:
		var last: Vector3 = from
		var clear := true
		for i: int in range(1, PATH_SAMPLES + 1):
			var at: Vector3 = _arc(from, to, lift, float(i) / PATH_SAMPLES)
			if _hits_level(space, last, at, _enemy):
				clear = false
				break
			last = at
		if clear:
			return lift
	return 0.0


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null or not mesh.visible:
			continue
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
	return box


## The middle of the body: its bones, so an aim beam or a tell ring on the enemy cannot drag it off.
## Without a skeleton, the middle of what it shows.
func _centre(node: Node3D) -> Vector3:
	var sum := Vector3.ZERO
	var bones := 0
	for child: Node in node.find_children("*", "Skeleton3D", true, false):
		var skeleton := child as Skeleton3D
		for bone: int in skeleton.get_bone_count():
			sum += skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			bones += 1
	if bones > 0:
		return sum / float(bones)
	var box: AABB = _bounds(node)
	return box.get_center() if box.size != Vector3.ZERO else node.global_position + Vector3.UP


## For an enemy without an entrance: in front of it, right of the plates.
func _framing_of(enemy: Node3D) -> Dictionary:
	var at: Vector3 = _centre(_visual(enemy))
	var toward: Vector3 = _previous_camera.global_position - at
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.1 else Vector3.BACK
	var fov := 55.0
	var radius: float = maxf(_bounds(_visual(enemy)).size.length() * 0.5, 0.8)
	var from: Vector3 = at + toward * (radius * 1.3 / sin(deg_to_rad(fov * 0.5)))
	var turn: Basis = Basis.looking_at(at - from) * Basis(Vector3.UP, deg_to_rad(CARD_SHIFT_DEG * 1.5))
	return {"at": from, "turn": turn.get_rotation_quaternion(), "fov": fov, "h": 0.0, "v": 0.0}


## The live enemy's visual (or the shot's actor): the part that is drawn and animated.
func _visual(subject: Node3D) -> Node3D:
	if subject == _shot:
		var actors: Array[Node3D] = EntranceLight.enemy_nodes(_shot)
		return actors[0] if not actors.is_empty() else _shot
	var visual := subject.get_node_or_null(^"VisualRoot") as Node3D
	return visual if visual != null else subject


func _light_live_enemy() -> void:
	_lit = EntranceLight.new()
	var roots: Array[Node3D] = [_visual(_enemy)]
	if not _lit.setup(_enemy, _rig, Vector2i(get_viewport().get_visible_rect().size), roots):
		_lit.free()
		_lit = null
		return
	_show_lit()


func _show_lit() -> void:
	_enemy_view.texture = _lit.texture
	_enemy_view.visible = true
	if _world_dim.texture == null:
		_world_dim.texture = _dot_screen()
	_world_dim.visible = true


func _drop_light() -> void:
	if _lit != null:
		_lit.remove()
		_lit = null
	_enemy_view.texture = null
	_enemy_view.visible = false


## The weak points under `root`, one for each weakpoint id.
func _weak_nodes(root: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var ids: Array = []
	for node: Node in root.find_children("*", "Node3D", true, false):
		var id: Variant = node.get(&"weakpoint_id")
		if id != null and bool(node.get(&"is_weakpoint")) and not ids.has(id):
			ids.append(id)
			out.append(node as Node3D)
	return out


## Where the weak points are on the subject, the first one the line's end.
func _weak_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	var nodes: Array[Node3D] = _weak_nodes(_subject)
	# A shot's actor may have no hitboxes of its own: borrow the live enemy's places.
	var borrowed: bool = nodes.is_empty() and _subject == _shot and is_instance_valid(_enemy)
	if borrowed:
		nodes = _weak_nodes(_enemy)
	var visual: Node3D = _visual(_enemy) if borrowed else _visual(_subject)
	for node: Node3D in nodes:
		var at: Vector3 = node.global_position
		var id: StringName = node.get(&"weakpoint_id")
		# The Brute's drum and tank sit where its model says.
		if id == &"feed_drum" and visual.has_method(&"get_drum_center"):
			at = visual.to_global(visual.call(&"get_drum_center"))
		elif id == &"rear_tank" and visual.has_method(&"get_tank_center"):
			at = visual.to_global(visual.call(&"get_tank_center"))
		if borrowed:
			at = _shot.global_transform * (_enemy.global_transform.affine_inverse() * at)
		out.append(at)
	return out


## Where the cyan tell is, from the entry's `parry`; empty = it cannot be parried.
func _parry_points() -> PackedVector3Array:
	var spec: Dictionary = _entry.get("parry", {})
	var model: Node3D = _visual(_subject)
	var found: Node3D = null
	if spec.has("method") and model.has_method(spec["method"]):
		found = model.call(spec["method"]) as Node3D
	elif spec.has("node"):
		found = model.find_child(String(spec["node"]), true, false) as Node3D
	if found == null or not found.is_inside_tree():
		return PackedVector3Array()
	return PackedVector3Array([found.to_global(spec.get("offset", Vector3.ZERO))])


## The note whose point is higher goes on top, so the two lines do not cross.
func _order_notes() -> void:
	var weak: PackedVector3Array = _weak_points() if is_instance_valid(_subject) else PackedVector3Array()
	var parry: PackedVector3Array = _parry_points() if is_instance_valid(_subject) else PackedVector3Array()
	var parry_first: bool = not weak.is_empty() and not parry.is_empty() and parry[0].y > weak[0].y
	_notes.move_child(_parry_note, 0 if parry_first else 1)


func _draw_callouts() -> void:
	var ends: Dictionary = callout_ends()
	var to_local: Transform2D = _callouts.get_global_transform().affine_inverse()
	for key: String in ["weak", "parry"]:
		if not ends.has(key):
			continue
		var color: Color = CodexScreen.AMBER if key == "weak" else CodexScreen.CYAN
		var note: Control = _weak_note if key == "weak" else _parry_note
		var rect: Rect2 = note.get_global_rect()
		var from: Vector2 = to_local * Vector2(rect.end.x, rect.get_center().y)
		var at: Vector2 = to_local * (ends[key] as Vector2)
		var line: PackedVector2Array = CodexScreen.callout_line(at, from, false)
		var width: float = CodexScreen.LINE_WIDTH
		var ring: float = CodexScreen.RING_RADIUS
		_callouts.draw_polyline(line, CodexScreen.INK, width + 4.0, true)
		_callouts.draw_polyline(line, color, width, true)
		_callouts.draw_circle(from, 5.0, color)
		_callouts.draw_arc(at, ring, 0.0, TAU, 40, CodexScreen.INK, width + 4.0, true)
		_callouts.draw_arc(at, ring, 0.0, TAU, 40, color, width, true)
	if ends.has("weak"):
		_draw_other_rings(to_local)


## The other weak points get a ring too, without a line (the Pouncer's second bottle).
func _draw_other_rings(to_local: Transform2D) -> void:
	var camera: Camera3D = _shot_camera if _shot_viewport != null else get_viewport().get_camera_3d()
	var points: PackedVector3Array = _weak_points()
	var radius: float = CodexScreen.RING_RADIUS * 0.8
	var width: float = CodexScreen.LINE_WIDTH
	for i: int in range(1, points.size()):
		if camera.is_position_behind(points[i]):
			continue
		var at: Vector2 = to_local * camera.unproject_position(points[i])
		_callouts.draw_arc(at, radius, 0.0, TAU, 32, CodexScreen.INK, width + 3.0, true)
		_callouts.draw_arc(at, radius, 0.0, TAU, 32, CodexScreen.AMBER, width - 0.5, true)


## The combat HUD goes down and out (`k` 0 = in place, 1 = gone). It hides itself while this is open, so
## it is shown again for the slide.
func _slide_hud(k: float) -> void:
	if _hud == null:
		var parent: Node = get_parent()
		var root: Control = parent.get_node_or_null(^"%Root") as Control if parent != null else null
		if root == null or root == _root:
			return
		_hud = root
		_hud_at = root.position
		_hud_alpha = root.modulate.a
	_hud.visible = k < 1.0
	_hud.position = _hud_at + Vector2(0.0, HUD_SLIDE * k * _hud.scale.y)
	_hud.modulate.a = _hud_alpha * (1.0 - k)


func _slide_hud_end() -> void:
	if _hud == null:
		return
	_hud.position = _hud_at
	_hud.modulate.a = _hud_alpha
	_hud = null


func _advance_entrance(delta: float) -> void:
	_open_s += delta
	var dark: float = clampf(_entrance_s / FADE_S, 0.0, 1.0)
	_world_dim.modulate.a = dark
	_enemy_view.modulate.a = dark
	var speed := 1.0
	if _slow_left > 0.0:
		_slow_left -= delta
		speed = SLOW_SPEED
	_entrance_s += delta * speed
	if _anim != null:
		_anim.advance(delta * speed)
		_shift_camera()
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
	if _shot_camera != null and _phase == Phase.ENTRANCE:
		_shot_camera.fov = _shot_fov * 0.88
		tween.tween_property(_shot_camera, "fov", _shot_fov, 0.25)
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


## Puts the enemy's hero shot where the enemy stands, hidden until the camera gets there.
## False = no usable shot.
func _prepare_shot(id: StringName, entry: Dictionary, enemy: Node3D) -> bool:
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
	_blocked = _path_blocked(enemy)
	_anim.seek(0.0, true, true)
	_shot_fov = _shot_camera.fov
	_shifted_basis = Basis()
	_shifted_position = Vector3(INF, INF, INF)
	_shift_camera()
	_shot.visible = false
	return true


## The camera has arrived: the shot takes the enemy's place.
func _enter_shot() -> void:
	_shot.visible = true
	_enemy_was_visible = _enemy.visible
	_enemy.visible = false
	if _blocked:
		_move_to_own_world()
	_shot_camera.make_current()
	_anim.advance(0.0)
	_light_enemy()
	_shift_camera()
	if not RenderingServer.frame_pre_draw.is_connected(_shift_camera):
		RenderingServer.frame_pre_draw.connect(_shift_camera)


func _disconnect_shift() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_shift_camera):
		RenderingServer.frame_pre_draw.disconnect(_shift_camera)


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
	if _lit != null and _phase == Phase.ENTRANCE:
		_lit.sync()


## 0 until the name slams in, 1 on the card.
func _card_weight() -> float:
	if _phase == Phase.CARD or _phase == Phase.TRAVEL_BACK:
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
	_show_lit()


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
	_slide_hud_end()
	_disconnect_shift()
	_drop_light()
	if (_shot != null or _rig.current) and is_instance_valid(_previous_camera) \
			and _previous_camera.is_inside_tree():
		_previous_camera.make_current()
	if _shot != null:
		_shot.get_parent().remove_child(_shot)
		_shot.queue_free()
		_shot = null
		_shot_camera = null
		_anim = null
	_subject = null
	_move_s = 0.0
	_world_dim.visible = false
	_hero_view.modulate.a = 1.0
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
	var wait: float = Tune.data.codex_intro_close_delay_s if _phase == Phase.CARD else SKIP_DELAY_S
	if _phase == Phase.TRAVEL_BACK or event.is_echo() or _open_s < wait:
		return
	if event.is_pressed():
		_armed = true
	elif _armed:
		_armed = false
		_leave()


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
