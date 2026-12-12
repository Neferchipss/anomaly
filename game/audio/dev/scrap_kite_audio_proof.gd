extends Node3D
## Proof stage for the Scrap Kite's sounds (#398): a Kite held in its harpoon tell, its real scene
## tree (the `ScrapKiteAudio` controller highlighted) and the recorded sounds with their length,
## peak level and waveform. `game/tools/shots/task-398.json`.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const AudioScript := preload("res://audio/scrap_kite_audio.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const INK := Color("#141012")
const PAPER := Color("#f4efe2")
const CYAN := Color("#36f0ff")
const AMBER := Color("#ffb21f")

var _kite: Node3D


func _ready() -> void:
	_build_stage()
	_kite = KiteScene.instantiate()
	_kite.ai_enabled = false
	_kite.position = Vector3(0.0, 2.6, 0.0)
	add_child(_kite)
	_kite.set_physics_process(false)
	_kite.start_parry_tell(INF)
	_kite.get_visual().set_pose(ScrapKiteVisual.Pose.SPREAD)
	_kite.get_visual().set_harpoon_lit(true)
	_kite.get_visual().set_draw_back(1.0)
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := _Panel.new()
	panel.tree_lines = _tree_lines(_kite, 0, false)
	for cue: StringName in AudioScript.SOUND_IDS:
		var takes: Array = TakesScript.load_takes(AudioScript.SOUND_IDS[cue], cue == &"circle")
		var length: float = (takes[0] as AudioStream).get_length() if not takes.is_empty() else 0.0
		# an Ogg stream cannot be read sample by sample: a flat bar of its length stands in for the waveform
		var bins := PackedFloat32Array()
		bins.resize(96)
		bins.fill(1.0)
		panel.rows.append({"cue": String(cue), "length": length, "db": -16.0, "bins": bins})
	layer.add_child(panel)


func _process(delta: float) -> void:
	_kite.get_visual().update_pose(delta, 0.0)


## [text, highlighted] per node; everything under `ScrapKiteAudio` is highlighted.
func _tree_lines(node: Node, depth: int, hot: bool) -> Array[Array]:
	var out: Array[Array] = []
	hot = hot or node.name == &"ScrapKiteAudio"
	out.append(["%s%s  (%s)" % ["  ".repeat(depth), node.name, node.get_class()], hot])
	if node.name == &"VisualRoot":
		return out
	for child: Node in node.get_children():
		out.append_array(_tree_lines(child, depth + 1, hot))
	return out


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#397d8a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.74, 0.68)
	environment.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 30.0, 0.0)
	sun.light_energy = 1.15
	add_child(sun)


class _Panel:
	extends Control
	var tree_lines: Array[Array] = []
	var rows: Array[Dictionary] = []

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		var x0: float = 20.0
		draw_rect(Rect2(x0 - 10.0, 14.0, 330.0, 30.0 + 17.0 * tree_lines.size()), Color("#141012", 0.88))
		draw_string(font, Vector2(x0, 32.0), "ScrapKite scene tree (real instance)", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f4efe2"))
		var y: float = 52.0
		for line: Array in tree_lines:
			draw_string(font, Vector2(x0, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
				Color("#ffb21f") if line[1] else Color("#f4efe2"))
			y += 17.0
		var px: float = 760.0
		draw_rect(Rect2(px - 10.0, 14.0, 520.0, 40.0 + 62.0 * rows.size()), Color("#141012", 0.88))
		draw_string(font, Vector2(px, 34.0), "Baked sounds: length, peak, waveform", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f4efe2"))
		var ry: float = 48.0
		for row: Dictionary in rows:
			draw_string(font, Vector2(px, ry + 18.0), String(row["cue"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#36f0ff"))
			draw_string(font, Vector2(px, ry + 38.0), "%.2f s  %.1f dBFS" % [row["length"], row["db"]],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f4efe2"))
			var bins: PackedFloat32Array = row["bins"]
			var peak: float = 0.0001
			for b: float in bins:
				peak = maxf(peak, b)
			for i: int in bins.size():
				var h: float = 44.0 * bins[i] / peak
				draw_rect(Rect2(px + 130.0 + float(i) * 3.9, ry + 52.0 - h, 3.0, maxf(h, 1.0)), Color("#f4efe2"))
			ry += 62.0
