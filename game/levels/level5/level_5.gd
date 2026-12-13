class_name Level5
extends Node3D
## Level 5 assembled from its pieces (#603): Breach Intake -> A1 Furnace Foundry -> Spine Catwalk -> the sealed
## boss hall door. Same approach as `Level1` / `Level2`: the pieces are instanced whole and, before they enter the
## tree, this node removes what only makes sense stand-alone (extra environments, their own Player + HUD, closet
## and end walls at the joints). Piece scene files are untouched; the patch nodes in `level_5.tscn`
## (`IntakeWalls`, `CatwalkPatch`) close the joints again around the openings.
##
## Level 5 has no `LevelExit`: the level ends when the boss dies. The boss task connects the boss's death to
## `complete_level()`, which emits `Events.level_completed(&"level_5", time_sec)` exactly once.

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"C5AIntake": [
		"PlayerSpawn",
		"Geometry/Walls/WallWest", "Geometry/Walls/WallEast", "Geometry/Walls/WallFoundryFar",
		"Geometry/Floors/FoundryCatchFloor", "Geometry/Floors/OverlookRail", "FoundryOverlookFrame",
		# the cables drop straight through the Foundry hall (#1980); it has its own
		"Cables/Cable_L1_W_Drop", "Cables/Cable_L1_E_Drop", "Cables/Cable_L2_W_Drop", "Cables/Cable_L2_E_Drop",
		"Cables/Cable_L3_W_Drop", "Cables/Cable_L3_E_Drop", "Cables/Cable_L4_W_Drop", "Cables/Cable_L4_E_Drop",
	],
	&"A1Foundry": [
		"WorldEnvironment", "Player", "HUD", "PlayerSpawn",
		"Geometry/Entry/AlcoveBack", "Geometry/ExitStub/StubEnd",
	],
	&"C5BCatwalk": [
		"WorldEnvironment", "DirectionalLight3D", "PlayerSpawn",
		"Geometry/Walls/WallBack", "Geometry/Walls/WallFar",
		"Geometry/Floors/ExitRailBack", "BossHallEntryFrame",
	],
	&"BossHall": [
		"WorldEnvironment", "Player", "HUD", "PlayerSpawn",
	],
}

## Baked CSG meshes with a bounding box diagonal under this (metres) do not cast shadows.
const SHADOW_MIN_SIZE_M: float = 8.0

## Inside of the Foundry hall and its entry alcove, in Foundry space (#1980).
const FOUNDRY_INSIDE := AABB(Vector3(-21.0, -3.9, -18.0), Vector3(42.0, 18.9, 48.35))

## Level id sent to `Events.level_completed`.
@export var level_id: StringName = &"level_5"

## Seconds of play since the level entered the tree (stops counting once completed).
var elapsed_s: float = 0.0
var _completed: bool = false
var _boss_dead: bool = false
var _player_died: bool = false


func _enter_tree() -> void:
	for piece_name: StringName in STRIP:
		var piece: Node = get_node_or_null(NodePath(String(piece_name)))
		if piece == null:
			continue
		for rel: String in STRIP[piece_name]:
			var victim: Node = piece.get_node_or_null(NodePath(rel))
			if victim != null:
				victim.get_parent().remove_child(victim)
				victim.free()
	_open_boss_tunnel()
	if not Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.connect(_on_boss_defeated)
	if not Events.player_died.is_connected(_on_player_died):
		Events.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.disconnect(_on_boss_defeated)
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)


## The Heart is dead: the cables go slack, silence, then the level ends (D-004). Real-time wait (the last
## phase may still be easing out of slow motion); a death inside the wait cancels it.
func _on_boss_defeated() -> void:
	if _boss_dead or _completed:
		return
	_boss_dead = true
	_player_died = false
	await get_tree().create_timer(Tune.data.boss_end_silence_s, false, false, true).timeout
	if not is_inside_tree() or _player_died:
		_boss_dead = false
		return
	complete_level()


func _on_player_died() -> void:
	_player_died = true


func _ready() -> void:
	# The CSG nodes compute their meshes in a deferred call queued when they entered the tree; this call is queued
	# after those, so the meshes exist when it runs.
	_bake_csg.call_deferred()
	_clear_foundry_of_intake_dressing()
	_connect_wake()


## The Intake's art dresser draws its furnace arches, manifold cage and overlook rail where the Foundry now
## stands: walk-through shapes in the hall, the pit and the entry alcove (#1980). Its children are ready
## before this node, so what reaches inside the hall is freed here.
func _clear_foundry_of_intake_dressing() -> void:
	var dressing := get_node_or_null(^"C5AIntake/WreckDressing") as Node3D
	var foundry := get_node_or_null(^"A1Foundry") as Node3D
	if dressing == null or foundry == null:
		return
	for n: Node in dressing.find_children("*", "GeometryInstance3D", true, false):
		var shown := n as GeometryInstance3D
		var box: AABB = foundry.global_transform.affine_inverse() * shown.global_transform * shown.get_aabb()
		if box.intersects(FOUNDRY_INSIDE):
			shown.get_parent().remove_child(shown)
			shown.free()


## Wires the catwalk wake to the ambience drop.
func _connect_wake() -> void:
	# The audio lane does not reach into the level (#606).
	var catwalk := get_node_or_null(^"C5BCatwalk") as L5C5BSpineCatwalk
	var ambience := get_node_or_null(^"TraversalAmbience") as TraversalAmbience
	if catwalk != null and ambience != null:
		catwalk.wreck_woke.connect(ambience.play_wake_drop)


func _process(delta: float) -> void:
	if not _completed:
		elapsed_s += delta


## Ends the level: emits `Events.level_completed(level_id, time_sec)` once; later calls do nothing.
## Returns true on the call that emitted. The boss task calls this when the boss dies.
func complete_level() -> bool:
	if _completed:
		return false
	_completed = true
	Events.level_completed.emit(level_id, maxf(elapsed_s, 0.001))
	return true


func is_completed() -> bool:
	return _completed


## The boss hall's entry stub is closed by a 0.6 m cap on its outer end (it was built as a stand-alone
## spawn closet). Cut the cap away so the catwalk's top deck runs straight into the tunnel.
func _open_boss_tunnel() -> void:
	# Baked (#792): the hall is cut through to the outside, and the cap is its own node that is removed here.
	var cap: Node = get_node_or_null(^"BossHall/Geometry/EntryTunnelCap")
	if cap == null:
		return
	cap.get_parent().remove_child(cap)
	cap.free()


## Replaces every CSG shape of the assembled level with a static `MeshInstance3D` (same name, transform, visibility,
## layers, groups and non-CSG children) and, where the CSG had `use_collision`, a `StaticBody3D` with simple shapes: a
## `BoxShape3D` / `CylinderShape3D` for a plain box / cylinder, one baked trimesh only for the few combined shapes
## (boss hall shell, slag floor, the two catwalk patch walls). The perf budget (#777) allows no CSG node at run time:
## each one rebuilds a mesh and a physics body through the CPU. The piece scenes stay CSG, so they still open and edit
## on their own; only this assembled level pays for the bake once, at load.
func _bake_csg() -> void:
	var roots: Array[CSGShape3D] = []
	for n: Node in find_children("*", "CSGShape3D", true, false):
		var csg := n as CSGShape3D
		if csg.is_root_shape():
			roots.append(csg)
	for csg: CSGShape3D in roots:
		_bake_one(csg)
	_thin_out_shadow_casters()


## The only shadow-casting light in the assembled level is the Intake's sun. Past the Intake (Foundry, Catwalk, boss
## hall) the big shapes (roofs, walls, floors) still cast and block it; props under `SHADOW_MIN_SIZE_M` stop casting.
func _thin_out_shadow_casters() -> void:
	for piece_name: StringName in [&"A1Foundry", &"C5BCatwalk", &"BossHall"]:
		var piece: Node = get_node_or_null(NodePath(String(piece_name)))
		if piece == null:
			continue
		for n: Node in piece.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_aabb().size.length() < SHADOW_MIN_SIZE_M:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bake_one(csg: CSGShape3D) -> void:
	var parent: Node = csg.get_parent()
	if parent == null:
		return
	var mesh: Mesh = csg.bake_static_mesh()
	var inst := MeshInstance3D.new()
	inst.name = csg.name
	inst.transform = csg.transform
	inst.visible = csg.visible
	inst.layers = csg.layers
	inst.cast_shadow = csg.cast_shadow
	inst.gi_mode = csg.gi_mode
	inst.mesh = mesh
	# Props under 8 m across (rail posts, cable runs, fuse banks) throw no shadow: a shadow-caster draw each is what
	# kept the assembled level over its caster budget, and nothing at that size reads in a 60 m shadow cascade.
	if mesh != null and mesh.get_aabb().size.length() < SHADOW_MIN_SIZE_M:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key: StringName in csg.get_meta_list():
		inst.set_meta(key, csg.get_meta(key))
	for g: StringName in csg.get_groups():
		if not String(g).begins_with("_"):
			inst.add_to_group(g, true)
	var body: StaticBody3D = null
	if csg.use_collision:
		body = StaticBody3D.new()
		body.name = &"Body"
		body.collision_layer = csg.collision_layer
		body.collision_mask = csg.collision_mask
		var cs := CollisionShape3D.new()
		cs.name = &"Shape"
		cs.shape = _simple_shape(csg)
		body.add_child(cs)
		if cs.shape == null:
			body.free()
			body = null
	var index: int = csg.get_index()
	var kids: Array[Node] = []
	for ch: Node in csg.get_children():
		if not (ch is CSGShape3D):
			kids.append(ch)
	for ch: Node in kids:
		csg.remove_child(ch)
	parent.remove_child(csg)
	csg.free()
	parent.add_child(inst)
	parent.move_child(inst, index)
	if body != null:
		inst.add_child(body)
	for ch: Node in kids:
		inst.add_child(ch)


## Collision for a baked CSG root: a plain primitive keeps a primitive; a combined shape gets its baked trimesh.
func _simple_shape(csg: CSGShape3D) -> Shape3D:
	var combined: bool = not csg.find_children("*", "CSGShape3D", false, false).is_empty()
	if not combined and csg is CSGBox3D:
		var box := BoxShape3D.new()
		box.size = (csg as CSGBox3D).size
		return box
	if not combined and csg is CSGCylinder3D and not (csg as CSGCylinder3D).cone:
		var cyl := CylinderShape3D.new()
		cyl.radius = (csg as CSGCylinder3D).radius
		cyl.height = (csg as CSGCylinder3D).height
		return cyl
	return csg.bake_collision_shape()
