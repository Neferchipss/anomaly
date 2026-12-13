extends RefCounted
## Recorded takes for the player's moves and abilities (#886): finds `<id>_NN.ogg` in the folder for
## the id, picks a random take that is never the same twice in a row, and gives a pitch within +-3%.

const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const MAX_TAKES := 4
## id prefix -> folder under `res://audio/sfx/`
const DIRS := {
	"sfx_player_": "player",
	"sfx_weapon_": "weapons",
	"sfx_combat_": "combat",
	"sfx_grapple_": "abilities",
	"sfx_satchel_": "abilities",
	"sfx_rage_": "abilities",
}

static var _cache: Dictionary = {} # id -> Array[AudioStream]
static var _picker: RefCounted = null


static func dir_of(id: StringName) -> String:
	for prefix: String in DIRS:
		if String(id).begins_with(prefix):
			return "res://audio/sfx/%s" % DIRS[prefix]
	return ""


static func takes(id: StringName, loop: bool = false) -> Array:
	if not _cache.has(id):
		var found: Array = []
		for n: int in range(1, MAX_TAKES + 1):
			var stream: AudioStream = TakesScript._load("%s/%s_%02d.ogg" % [dir_of(id), id, n])
			if stream != null:
				found.append(stream)
		_cache[id] = found
	if loop:
		for stream: AudioStream in _cache[id]:
			(stream as AudioStreamOggVorbis).loop = true
	return _cache[id]


static func next(id: StringName, loop: bool = false) -> AudioStream:
	return _shared().call(&"pick", id, takes(id, loop))


## 1.0 +- 3%.
static func pitch() -> float:
	return _shared().call(&"pitch")


## Loads the next take of `id` into an `AudioStreamPlayer` / `AudioStreamPlayer3D` and plays it.
static func play(player: Node, id: StringName, loop: bool = false) -> void:
	player.set(&"stream", next(id, loop))
	player.set(&"pitch_scale", pitch())
	if player.is_inside_tree():
		player.call(&"play")


static func _shared() -> RefCounted:
	if _picker == null:
		_picker = TakesScript.new()
	return _picker
