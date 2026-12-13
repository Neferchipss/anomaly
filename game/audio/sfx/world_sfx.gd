extends RefCounted
## Recorded world, pickup, breakable, Ledger and skill sounds (#887, #890): finds `<id>_NN.ogg` in
## `res://audio/sfx/world/` (or `skills/`, `ledger/`, `player/` by the id's second word), picks a random take that is never the same
## twice in a row per id, and gives a pitch within +-3%.

const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const WORLD_DIR := "res://audio/sfx/world"
const DIRS := {"skill": "res://audio/sfx/skills", "ledger": "res://audio/sfx/ledger",
		"player": "res://audio/sfx/player"}
const MAX_TAKES := 4

static var _cache: Dictionary = {} # id|loop -> Array[AudioStream]
static var _picker: RefCounted = null


static func takes(id: StringName, loop: bool = false) -> Array:
	var key := "%s|%s" % [id, loop]
	if _cache.has(key):
		return _cache[key]
	var dir: String = DIRS.get(String(id).get_slice("_", 1), WORLD_DIR)
	var out: Array = []
	for n: int in range(1, MAX_TAKES + 1):
		var stream: AudioStream = TakesScript._load("%s/%s_%02d.ogg" % [dir, id, n])
		if stream == null:
			continue
		if loop and stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		out.append(stream)
	_cache[key] = out
	return out


static func next(id: StringName, loop: bool = false) -> AudioStream:
	return _shared().call(&"pick", id, takes(id, loop))


## 1.0 +- 3%.
static func pitch() -> float:
	return _shared().call(&"pitch")


## Loads the next take of `id` into an `AudioStreamPlayer` / `AudioStreamPlayer3D` and plays it.
static func play(player: Node, id: StringName, loop: bool = false, pitch_mult: float = 1.0) -> void:
	player.set(&"stream", next(id, loop))
	player.set(&"pitch_scale", pitch_mult * pitch())
	player.call(&"play")


static func _shared() -> RefCounted:
	if _picker == null:
		_picker = TakesScript.new()
	return _picker
