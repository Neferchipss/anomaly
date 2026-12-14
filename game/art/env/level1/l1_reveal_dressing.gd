extends Node3D
## #2154: what Level 1's walk found unfinished, fixed with the Level 1 kit. Visual only: no collision.
## As a node in `l1_onboarding.tscn` it dresses the opening path's two 150 m walls (wall bays, pipe runs,
## rubble and brush at the foot, decals). `level_1.gd` uses the statics for the two dark
## yards and the stand-in sign words.

const PropScript := preload("res://art/env/level1/dry_cistern_prop.gd")
const L1Decals := preload("res://art/env/level1/l1_decals.gd")
const KIT := "res://art/env/level1/%s.glb"
const ARROW := "res://art/env/level1/textures/decals/decal_arrow.png"
## The path's walls stand with their inner faces here (west is -, east is +).
const FACE_X := 6.0
## The floor runs flat to here, then drops to the Dry Cistern's door.
const RAMP_Z := -110.0
const RAMP_SLOPE := 0.1
const RAMP_DROP := 3.5

## Props: [glb, side, z, out from the wall (+ = into the path), height over the floor, scale, extra yaw deg]
const PROPS: Array[Array] = [
	# wall bays, staggered so the two sides never mirror each other
	["wall_panel_a", 1, -6.0, -0.08, 0.0, 0.82, 0.0],
	["wall_panel_cracked", -1, -19.0, -0.08, 0.0, 0.8, 0.0],
	["wall_panel_a", 1, -34.0, -0.08, 0.0, 0.86, 0.0],
	["wall_panel_a", -1, -52.0, -0.08, 0.0, 0.82, 0.0],
	["wall_panel_cracked", 1, -55.0, -0.08, 0.0, 0.84, 0.0],
	["wall_panel_cracked", -1, -77.0, -0.08, 0.0, 0.86, 0.0],
	["wall_panel_a", 1, -86.0, -0.08, 0.0, 0.8, 0.0],
	["wall_panel_a", -1, -108.0, -0.08, 0.0, 0.84, 0.0],
	["wall_panel_cracked", 1, -115.0, -0.08, 0.0, 0.82, 0.0],
	["wall_panel_a", -1, -132.0, -0.08, 0.0, 0.8, 0.0],
	# old water pipes along the walls
	["pipe_run_straight", -1, -29.0, 0.22, 2.5, 1.0, 0.0],
	["pipe_run_straight", -1, -31.4, 0.22, 2.5, 1.0, 0.0],
	["pipe_run_straight", -1, -33.8, 0.22, 2.5, 1.0, 0.0],
	["pipe_run_straight", -1, -36.2, 0.22, 2.5, 1.0, 0.0],
	["pipe_run_straight", 1, -68.0, 0.22, 1.9, 1.0, 0.0],
	["pipe_run_straight", 1, -70.4, 0.22, 1.9, 1.0, 0.0],
	["pipe_run_straight", 1, -72.8, 0.22, 1.9, 1.0, 0.0],
	["pipe_run_straight", -1, -95.0, 0.22, 2.9, 1.0, 0.0],
	["pipe_run_straight", -1, -97.4, 0.22, 2.9, 1.0, 0.0],
	["pipe_run_straight", -1, -99.8, 0.22, 2.9, 1.0, 0.0],
	["pipe_run_straight", 1, -96.0, 0.22, 2.3, 1.0, 0.0],
	["pipe_run_straight", 1, -98.4, 0.22, 2.3, 1.0, 0.0],
	["pipe_run_straight", 1, -123.0, 0.22, 2.6, 1.0, 0.0],
	["pipe_run_straight", 1, -125.4, 0.22, 2.6, 1.0, 0.0],
	# the foot of the walls
	["rubble_cluster_a", 1, -16.0, 0.45, 0.0, 0.8, 30.0],
	["dead_brush_a", -1, -27.0, 0.55, 0.0, 0.9, 0.0],
	["rubble_cluster_b", -1, -41.0, 0.45, 0.0, 0.75, 140.0],
	["dead_brush_b", 1, -45.0, 0.55, 0.0, 1.0, 70.0],
	["rubble_cluster_a", -1, -61.0, 0.45, 0.0, 0.9, 210.0],
	["dead_brush_a", 1, -63.0, 0.55, 0.0, 0.8, 160.0],
	["rubble_cluster_b", 1, -92.0, 0.45, 0.0, 0.85, 75.0],
	["dead_brush_b", -1, -86.0, 0.55, 0.0, 0.9, 250.0],
	["dead_brush_a", -1, -117.0, 0.55, 0.0, 1.1, 40.0],
	["rubble_cluster_a", 1, -133.0, 0.45, 0.0, 0.8, 300.0],
	["rubble_cluster_b", -1, -141.0, 0.45, 0.0, 0.8, 15.0],
]

## Decals on the walls: [name, side, z, height over the floor, width]
const WALL_DECALS: Array[Array] = [
	["rust_streak_a", -1, -8.0, 2.6, 1.8], ["grime_a", -1, -13.0, 0.5, 2.4], ["crack_b", 1, -12.0, 1.9, 2.2],
	["grime_b", 1, -20.0, 0.5, 2.4], ["crack_c", -1, -25.0, 2.2, 2.0], ["bullets_ring", 1, -29.0, 1.5, 1.3],
	["rust_streak_b", 1, -40.0, 2.5, 1.7], ["crack_a", -1, -45.0, 1.8, 2.3], ["grime_a", -1, -48.0, 0.5, 2.6],
	["bullets_scatter", -1, -58.0, 1.6, 1.4], ["rust_streak_c", 1, -61.0, 2.5, 2.0], ["grime_b", 1, -48.0, 0.5, 2.4],
	["crack_b", 1, -76.0, 2.1, 2.4], ["rust_streak_a", -1, -70.0, 2.6, 1.8], ["grime_a", -1, -82.0, 0.5, 2.4],
	["crack_c", -1, -88.0, 1.7, 2.1], ["bullets_ring", 1, -91.0, 1.6, 1.2], ["grime_b", 1, -104.0, 0.5, 2.6],
	["rust_streak_b", 1, -109.0, 2.6, 1.8], ["crack_a", -1, -114.0, 2.0, 2.2], ["rust_streak_c", -1, -124.0, 2.5, 1.9],
	["crack_b", 1, -130.0, 1.8, 2.0], ["grime_a", -1, -138.0, 0.5, 2.4],
]

## How much of a grime decal shows over the wall.
const GRIME_MIX := 0.5

## Fill light for the two yards whose walls read as black: [spot in piece space, range, energy]
const GAP_LIGHTS: Array[Array] = [
	[Vector3(0, 9, -70), 24.0, 4.0], [Vector3(0, 9, -90), 24.0, 4.0], [Vector3(0, 9, -110), 24.0, 4.0],
	[Vector3(0, 9, -130), 24.0, 4.0], [Vector3(0, 9, -150), 24.0, 4.0],
]
const PIT_LIGHTS: Array[Array] = [
	[Vector3(-7, 9, 8), 22.0, 3.5], [Vector3(7, 9, 8), 22.0, 3.5],
	[Vector3(-7, 9, -8), 22.0, 3.5], [Vector3(7, 9, -8), 22.0, 3.5],
]
## Plain warm white: none of the four signal colours.
const FILL_COLOR := Color(1.0, 0.94, 0.86)


func _ready() -> void:
	# #2325: a level has moved its secret pockets by now; no piece stands in one or in its door's way.
	var rooms: Array[Transform3D] = keep_outs(self)
	for row: Array in PROPS:
		var prop: Node3D = _prop(row)
		add_child(prop)
		for mesh: Node in prop.find_children("*", "MeshInstance3D", true, false):
			var drawn := mesh as MeshInstance3D
			if reaches(rooms, drawn.global_transform * drawn.get_aabb()):
				remove_child(prop)
				prop.free()
				break
	var painter: Node3D = L1Decals.new()  # only for its decal builder; never enters the tree
	for row: Array in WALL_DECALS:
		var side: float = row[1]
		var z: float = row[2]
		var spot := Vector3(side * FACE_X, floor_y(z) + float(row[3]), z)
		var decal := painter.call(&"_make", row[0], spot, Vector3(-side, 0, 0), row[4]) as Decal
		# Grime at full strength reads as a black blob on these shaded walls.
		if String(row[0]).begins_with("grime"):
			decal.albedo_mix = GRIME_MIX
		add_child(decal)
		# a decal paints whatever is in its box, a room's lining included; flat, so no door to block
		if reaches(rooms, decal.global_transform * AABB(-decal.size * 0.5, decal.size), false):
			remove_child(decal)
			decal.free()
	painter.free()


## Into the space of each `SecretPocket` in the same scene as `node` (#2325).
static func keep_outs(node: Node) -> Array[Transform3D]:
	var top: Node = node
	while top.get_parent() != null and top.get_parent() != node.get_tree().root:
		top = top.get_parent()
	var out: Array[Transform3D] = []
	for found: Node in top.find_children("*", "Node3D", true, false):
		if found is SecretPocket:
			out.append((found as Node3D).global_transform.affine_inverse())
	return out


## Whether `box` (world space) reaches into a pocket's room or its door frame, or (`with_swing`) the floor its
## door swings over.
static func reaches(rooms: Array[Transform3D], box: AABB, with_swing: bool = true) -> bool:
	var size: Vector3 = Tune.data.secret_kit_pocket_size
	var half: float = size.x / 2.0 + SecretPocket.FRAME_W
	var keep := AABB(Vector3(-half, 0.0, -size.z), Vector3(half * 2.0, size.y, size.z + (size.x if with_swing else 0.0)))
	for into: Transform3D in rooms:
		if (into * box).intersects(keep):
			return true
	return false


## Height of the opening path's floor at `z`.
static func floor_y(z: float) -> float:
	return -clampf((RAMP_Z - z) * RAMP_SLOPE, 0.0, RAMP_DROP)


func _prop(row: Array) -> Node3D:
	var prop := Node3D.new()
	prop.set_script(PropScript)
	prop.set("glb_path", KIT % row[0])
	var side: float = row[1]
	var z: float = row[2]
	prop.position = Vector3(side * (FACE_X - float(row[3])), floor_y(z) + float(row[4]), z)
	# The kit faces +Z: turn it to face into the path.
	prop.rotation_degrees.y = -90.0 * side + float(row[6])
	prop.scale = Vector3.ONE * float(row[5])
	return prop


static func light_yard(piece: Node3D, lights: Array[Array]) -> void:
	if piece == null:
		return
	for i: int in lights.size():
		var lamp := OmniLight3D.new()
		lamp.name = "RevealFill%d" % i
		lamp.position = lights[i][0]
		lamp.omni_range = lights[i][1]
		lamp.light_energy = lights[i][2]
		lamp.light_color = FILL_COLOR
		lamp.light_specular = 0.0
		# The toon steps swallow a soft falloff: keep the fill flat over its range.
		lamp.omni_attenuation = 0.4
		lamp.shadow_enabled = false
		piece.add_child(lamp)


## A board that still says "SIGN TEXT nn" (the real lines are NEFER's, `art/props/signs/sign_texts.gd`)
## shows a painted arrow pointing on up the path instead.
static func paint_over_stand_in_signs(level: Node) -> void:
	for node: Node in level.find_children("*", "Label3D", true, false):
		var label := node as Label3D
		if not label.text.begins_with("SIGN TEXT"):
			continue
		label.visible = false
		var arrow := Sprite3D.new()
		arrow.name = "PaintedArrow"
		arrow.texture = load(ARROW) as Texture2D
		arrow.transform = label.transform
		# The drawing points up and right: turned to point straight up, "on you go".
		arrow.rotate_object_local(Vector3.BACK, deg_to_rad(45.0))
		arrow.pixel_size = 0.7 / float(arrow.texture.get_width())
		arrow.modulate = Color(0.16, 0.12, 0.11)
		arrow.shaded = false
		label.get_parent().add_child(arrow)
