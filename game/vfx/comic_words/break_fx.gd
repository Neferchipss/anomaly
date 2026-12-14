class_name BreakFx
extends Node
## Smash feel for Breakable props (#631, `kb/references/smash-feel.md`, D-006 proposal C). Mounted in
## every level by `CombatFx`, as a child of its `combat_audio.tscn`: levels place nothing. It hooks the `broken` signal of every Breakable in the tree (and of
## each one added later) and never edits them. On a break it
## - plays the kind's recorded break (`audio/sfx/world/sfx_break_*.ogg`, #887) at the prop, 3D, on `SFX`,
##   and `sfx_break_prop_hit` when a hit is held;
## - flashes a comic word ("KRAK", "CLANG", "SMASH"...) for `WORD_LIFE_S` at the prop's screen point:
##   ink outline, off-white body, a hard pop-in and a tilt. It is pushed out of the crosshair's
##   screen radius (`CROSSHAIR_CLEAR_FRAC` of the viewport height) so it never covers the aim point.
## With several copies in the tree (a proof or test scene's own), only the last in tree order answers.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const BreakableScript := preload("res://systems/breakable/breakable.gd")

## The material each Breakable `kind` breaks with.
const KIND_MATERIAL := {
	"crate": &"wood",
	"cover_crate": &"cover",
	"drum": &"metal",
	"lamp": &"glass",
	"jar": &"glass",
	"junk": &"junk",
}
## The recorded break (#887) per Breakable `kind`.
const KIND_SOUND := {
	"crate": &"sfx_break_wood_crate",
	"cover_crate": &"sfx_break_cover_crate",
	"drum": &"sfx_break_metal_drum",
	"lamp": &"sfx_break_glass_lamp",
	"jar": &"sfx_break_jar",
	"junk": &"sfx_break_junk",
}
const HIT_SOUND := &"sfx_break_prop_hit"
## How long the comic word is on screen.
const WORD_LIFE_S := 0.3
## Radius around the screen centre (the crosshair) kept free of words, as a share of viewport height.
const CROSSHAIR_CLEAR_FRAC := 0.2
const EDGE_MARGIN_FRAC := 0.06
const WORD_SIZE_PX := 64
const WORD_OUTLINE_PX := 14
const INK := Color("141012")
const BODY := Color("f4ecdf")
## The word per Breakable `kind`.
const WORDS := {
	"crate": "KRAK",
	"cover_crate": "THUD",
	"drum": "CLANG",
	"lamp": "SMASH",
	"jar": "CRASH",
	"junk": "CLUNK",
}
const SOUND_DB := -3.0
const HIT_DB := -6.0
const GROUP := &"break_fx"

## A break was handled: the prop, the material cue and the word shown ("" when it was off screen).
signal break_shown(prop: Node, material: StringName, word: String)

var _layer: CanvasLayer
var _words: Array[Dictionary] = [] # {label, age, base, tilt}
var _rng := RandomNumberGenerator.new()


## Where a word centred on `point` may sit: its whole box (`half` = half extents, with pop and tilt
## allowed for) pushed out of the crosshair's radius, and kept on screen.
static func clear_of_crosshair(point: Vector2, view: Vector2, half: Vector2 = Vector2.ZERO) -> Vector2:
	var centre: Vector2 = view * 0.5
	var radius: float = view.y * CROSSHAIR_CLEAR_FRAC
	var offset: Vector2 = point - centre
	if _box_gap(offset, half) < radius:
		# dead centre has no direction: send it up, the way a damage number rises
		var dir: Vector2 = Vector2.UP if offset.length() < 0.001 else offset.normalized()
		var lo: float = 0.0
		var hi: float = radius + half.length()
		for _i: int in 24:
			var mid: float = (lo + hi) * 0.5
			if _box_gap(dir * mid, half) < radius:
				lo = mid
			else:
				hi = mid
		point = centre + dir * hi
	var margin: float = view.y * EDGE_MARGIN_FRAC
	return Vector2(clampf(point.x, margin, view.x - margin), clampf(point.y, margin, view.y - margin))


## Distance from the origin to the nearest point of a box centred on `offset`.
static func _box_gap(offset: Vector2, half: Vector2) -> float:
	return Vector2(maxf(absf(offset.x) - half.x, 0.0), maxf(absf(offset.y) - half.y, 0.0)).length()


func _ready() -> void:
	_rng.randomize()
	add_to_group(GROUP)
	_layer = CanvasLayer.new()
	_layer.name = "Words"
	_layer.layer = 0
	add_child(_layer)
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "StaticBody3D", true, false):
		_on_node_added(node)


func _process(delta: float) -> void:
	for i: int in range(_words.size() - 1, -1, -1):
		var word: Dictionary = _words[i]
		var label: Label = word["label"]
		if not is_instance_valid(label):
			_words.remove_at(i)
			continue
		var age: float = word["age"] + delta
		word["age"] = age
		if age >= WORD_LIFE_S:
			label.queue_free()
			_words.remove_at(i)
			continue
		var u: float = age / WORD_LIFE_S
		# hard pop: 1.5x to 1x in the first 25%, then a slow drift up and a fade over the last 30%
		var pop: float = lerpf(1.5, 1.0, minf(u / 0.25, 1.0))
		label.scale = Vector2.ONE * pop
		label.position = (word["base"] as Vector2) - label.size * 0.5 + Vector2.UP * 18.0 * u
		label.modulate.a = 1.0 if u < 0.7 else (1.0 - (u - 0.7) / 0.3)


## Words on screen right now (tests, proof scenes).
func active_words() -> Array[Label]:
	var out: Array[Label] = []
	for word: Dictionary in _words:
		if is_instance_valid(word["label"]):
			out.append(word["label"])
	return out


## The screen point a word's centre is held at, by label.
func word_centre(label: Label) -> Vector2:
	for word: Dictionary in _words:
		if word["label"] == label:
			return word["base"]
	return Vector2(-1, -1)


func _on_node_added(node: Node) -> void:
	if node is BreakableScript and not node.broken.is_connected(_on_broken):
		node.broken.connect(_on_broken)
		node.hit_held.connect(_on_hit_held)


func _on_hit_held(prop: Node) -> void:
	if not is_inside_tree() or get_tree().get_nodes_in_group(GROUP).back() != self:
		return
	_play_sound(HIT_SOUND, (prop as Node3D).global_position + Vector3.UP * 0.4, HIT_DB)


func _on_broken(prop: Node) -> void:
	# `CombatFx` parks its copy outside the tree while a local `combat_audio` exists
	if not is_inside_tree() or get_tree().get_nodes_in_group(GROUP).back() != self:
		return
	var kind: String = prop.get(&"kind")
	var material: StringName = KIND_MATERIAL.get(kind, &"junk")
	var at: Vector3 = (prop as Node3D).global_position + Vector3.UP * 0.4
	_play_sound(KIND_SOUND.get(kind, &"sfx_break_junk"), at, SOUND_DB)
	var word: String = _show_word(String(WORDS.get(kind, "SMASH")), at)
	break_shown.emit(prop, material, word)


func _play_sound(id: StringName, at: Vector3, volume_db: float) -> void:
	var stream: AudioStream = WorldSfx.next(id)
	if stream == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	player.volume_db = volume_db
	player.max_db = volume_db
	player.unit_size = 8.0
	player.max_distance = 50.0
	player.pitch_scale = WorldSfx.pitch()
	add_child(player)
	player.global_position = at
	player.play()
	player.finished.connect(player.queue_free)
	# Dummy audio driver (headless) never reports `finished`
	get_tree().create_timer(stream.get_length() + 0.2).timeout.connect(player.queue_free)


## Returns the word shown, or "" when the prop is off screen or behind the camera.
func _show_word(text: String, at: Vector3) -> String:
	var viewport: Viewport = get_viewport()
	var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
	if camera == null or camera.is_position_behind(at):
		return ""
	var view: Vector2 = viewport.get_visible_rect().size
	var point: Vector2 = camera.unproject_position(at)
	if point.x < 0.0 or point.y < 0.0 or point.x > view.x or point.y > view.y:
		return ""
	var scale_px: float = view.y / 720.0
	var settings := LabelSettings.new()
	settings.font_size = int(WORD_SIZE_PX * scale_px)
	settings.font_color = BODY
	settings.outline_size = int(WORD_OUTLINE_PX * scale_px)
	settings.outline_color = INK
	var label := ComicWord.new()
	label.text = text
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.pivot_offset = Vector2.ZERO
	label.rotation = deg_to_rad(_rng.randf_range(-9.0, 9.0))
	_layer.add_child(label)
	label.pivot_offset = label.size * 0.5
	var half: Vector2 = label.size * 0.5 * 1.6 + Vector2(0.0, 18.0 * scale_px)
	var base: Vector2 = clear_of_crosshair(point, view, half)
	_words.append({"label": label, "age": 0.0, "base": base})
	label.position = base - label.size * 0.5
	return text
