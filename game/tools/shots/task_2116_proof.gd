extends Node
## #2116 proof: each enemy's entrance card in its real first arena (rig camera x = 2 * index picks it).
## Prints brightness, plate overlap and GPU time of the frozen card with and without the lit pass.

const SAVE := "user://task_2116_proof.cfg"
## Short enough that one card's numbers are done well inside the rig's settle frames for that shot.
const SAMPLES := 10
const ROUNDS := 4
## id, arena, spawn marker, metres stepped from the marker toward the player's spawn.
const CASES: Array[Array] = [
	[&"jackal_claw", "res://levels/level1/l1_a1_dry_cistern.tscn", "jackal_claw_archway_west", 3.0],
	[&"jackal_pouncer", "res://levels/level2/l2_a1_crusher_pit.tscn", "jackal_pouncer_ne_roof", 6.0],
	[&"scrap_kite", "res://levels/level2/l2_a2_hanging_derrick.tscn", "jackal_pouncer_ne_berm", 6.0],
	[&"brute", "res://levels/level3/l3_a2_overpass_plaza.tscn", "brute_north_tunnel", 7.0],
	[&"herald", "res://levels/level4/l4_a1_checkpoint_rampart.tscn", "herald_bridge_east", 0.0],
]

var _state := -1
var _arena: Node


func _ready() -> void:
	get_parent().process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.remove_absolute(SAVE)
	EnemyCodex.save_path = SAVE
	EnemyCodex.load_from_disk()


func _process(_delta: float) -> void:
	var rig_camera: Camera3D = get_parent().get(&"_camera")
	if rig_camera == null:
		return
	var state: int = roundi(rig_camera.global_position.x / 2.0)
	if state == _state or state < 0 or state >= CASES.size():
		return
	_state = state
	_run(state)


func _run(state: int) -> void:
	var intro := $Hud.find_child("EnemyIntro", true, false) as EnemyIntro
	intro.set_process(false)
	intro.close()
	if _arena != null:
		_arena.queue_free()
	var id: StringName = CASES[state][0]
	_arena = (load(CASES[state][1]) as PackedScene).instantiate()
	for extra: String in ["Player", "HUD", "Hud"]:
		var node: Node = _arena.get_node_or_null(extra)
		if node != null:
			_arena.remove_child(node)
			node.free()
	_arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_arena)
	for _i: int in 4:
		await get_tree().physics_frame
	var marker := _arena.find_child(CASES[state][2], true, false) as Node3D
	var spawn := _arena.find_child("PlayerSpawn", true, false) as Node3D
	var toward: Vector3 = spawn.global_position - marker.global_position
	toward.y = 0.0
	toward = toward.normalized()
	var enemy := (load(CodexEntries.find(id)["scene"]) as PackedScene).instantiate() as Node3D
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(enemy)
	enemy.global_position = marker.global_position + toward * float(CASES[state][3])
	enemy.look_at(enemy.global_position + toward, Vector3.UP)
	for _i: int in 2:
		await get_tree().physics_frame
	intro.play(id, enemy)
	var t := 0.0
	while t < 30.0 and not intro.is_card_shown():
		intro._process(0.05)
		t += 0.05
	intro._process(0.6)
	print("CARD %s own_world=%s" % [id, intro.is_in_own_world()])
	await _measure(intro, id)
	enemy.queue_free()


## One batch of GPU frame times (all the card's viewports added up), after the pass has had time to settle.
func _gpu_batch(viewports: Array[Viewport], out: Array[float]) -> void:
	for viewport: Viewport in viewports:
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
	for _i: int in 6:
		await RenderingServer.frame_post_draw
	for _i: int in SAMPLES:
		await RenderingServer.frame_post_draw
		var total := 0.0
		for viewport: Viewport in viewports:
			total += RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid())
		out.append(total)


func _median(values: Array[float]) -> float:
	values.sort()
	return values[floori(values.size() * 0.5)]


## The lit pass on and off in turns, so a clock change or another program's load hits both alike.
func _measure(intro: EnemyIntro, id: StringName) -> void:
	for _i: int in 30:
		await RenderingServer.frame_post_draw
	var lit: EntranceLight = intro._lit
	if lit == null:
		print("LIT %s no lit pass" % id)
		return
	var views: Array[Viewport] = [get_viewport()]
	if intro._shot_viewport != null:
		views.append(intro._shot_viewport)
	var with_lit: Array[Viewport] = views.duplicate()
	with_lit.append(lit._viewport)
	var on: Array[float] = []
	var off: Array[float] = []
	for _round: int in ROUNDS:
		_set_lit(intro, false)
		await _gpu_batch(views, off)
		_set_lit(intro, true)
		await _gpu_batch(with_lit, on)
	for _i: int in 6:
		await RenderingServer.frame_post_draw
	var before: float = _median(off)
	var after: float = _median(on)
	_report("GPU %s before=%.3f ms after=%.3f ms added=%.3f ms" % [id, before, after, after - before], id, "gpu")
	_pixels(intro, id)


func _set_lit(intro: EnemyIntro, on: bool) -> void:
	intro._enemy_view.visible = on
	intro._world_dim.visible = on
	intro._lit._key.visible = on
	intro._lit._rim.visible = on
	intro._lit._viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## Enemy (lit pass alpha) luminance against the rest, its screen box and how much of it sits under plates.
func _pixels(intro: EnemyIntro, id: StringName) -> void:
	var mask: Image = intro._lit.texture.get_image()
	var screen: Image = get_viewport().get_texture().get_image()
	screen.resize(mask.get_width(), mask.get_height())
	var plates: Array[Rect2] = []
	var root: Control = intro._root
	var to_mask: float = mask.get_width() / get_viewport().get_visible_rect().size.x
	for path: String in ["NamePlate", "Card/Text/LineLabel", "Card/Text/FactsLabel", "Card/Text/BeatLabel",
			"Card/FightPlate", "Card/HintLabel"]:
		var plate := root.get_node(path) as Control
		var rect: Rect2 = plate.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, plate.size)
		plates.append(Rect2(rect.position * to_mask, rect.size * to_mask))
	var sums := [0.0, 0.0]
	var counts := [0, 0]
	var covered := 0
	var lo := Vector2i(mask.get_width(), mask.get_height())
	var hi := Vector2i.ZERO
	var edges := [0, 0, 0, 0]
	for y: int in range(0, mask.get_height(), 2):
		for x: int in range(0, mask.get_width(), 2):
			var c: Color = screen.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var on: bool = mask.get_pixel(x, y).a > 0.5
			var under := false
			for rect: Rect2 in plates:
				if rect.has_point(Vector2(x, y)):
					under = true
			if on:
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
				if under:
					covered += 1
				if x < 2:
					edges[0] += 1
				if x >= mask.get_width() - 2:
					edges[1] += 1
				if y < 2:
					edges[2] += 1
				if y >= mask.get_height() - 2:
					edges[3] += 1
			if not under:
				var k: int = 0 if on else 1
				sums[k] += luma
				counts[k] += 1
	if counts[0] == 0:
		_report("LIT %s no enemy pixels" % id, id, "lit")
		return
	var enemy: float = sums[0] / counts[0]
	var other: float = sums[1] / counts[1]
	var w := float(mask.get_width())
	var h := float(mask.get_height())
	_report("LIT %s enemy=%.3f background=%.3f ratio=%.2f covered=%d box_x=%.2f..%.2f box_y=%.2f..%.2f edges_lrtb=%s" % [
			id, enemy, other, enemy / maxf(other, 0.0001), covered, lo.x / w, hi.x / w, lo.y / h, hi.y / h,
			edges], id, "lit")


func _report(line: String, id: StringName, kind: String) -> void:
	print(line)
	var file := FileAccess.open("res://proof_out/task2116_%s_%s.txt" % [kind, id], FileAccess.WRITE)
	if file != null:
		file.store_line(line)
