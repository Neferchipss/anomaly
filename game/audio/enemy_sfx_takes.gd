class_name EnemySfxTakes
extends RefCounted
## Recorded enemy sounds (ElevenLabs takes, #874): finds `<id>_NN.ogg` in `res://audio/sfx/enemies/`,
## picks a random take that is never the same twice in a row, and gives a pitch within +-3%.

const DIR := "res://audio/sfx/enemies"
const PITCH_JITTER := 0.03
const MAX_TAKES := 8

static var _cache: Dictionary = {} # id -> Array[AudioStream]

var _last: Dictionary = {} # id -> take index
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## Every take of sound `id`, loaded once. Loops get their loop flag set here (the stream is the same object
## the import made, so this does not depend on the `.import` file).
static func load_takes(id: StringName, loop: bool = false, dir: String = DIR) -> Array:
	var key := "%s|%s|%s" % [dir, id, loop]
	if _cache.has(key):
		return _cache[key]
	var takes: Array = []
	for n: int in range(1, MAX_TAKES + 1):
		var path := "%s/%s_%02d.ogg" % [dir, id, n]
		var stream: AudioStream = _load(path)
		if stream == null:
			continue
		if loop and stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		takes.append(stream)
	_cache[key] = takes
	return takes


## A random take of `takes` that differs from the last one picked for `id` when there are 2 or more.
func pick(id: StringName, takes: Array) -> AudioStream:
	if takes.is_empty():
		return null
	var take: int = _rng.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and take == int(_last.get(id, -1)):
		take = (take + 1 + _rng.randi_range(0, takes.size() - 2)) % takes.size()
	_last[id] = take
	return takes[take]


## 1.0 +- 3%.
func pitch() -> float:
	return 1.0 + _rng.randf_range(-PITCH_JITTER, PITCH_JITTER)


## A fresh checkout may not have imported the files yet (feel lane gotcha).
static func _load(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	if FileAccess.file_exists(path):
		return AudioStreamOggVorbis.load_from_file(path)
	return null
