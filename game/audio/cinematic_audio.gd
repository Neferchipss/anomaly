class_name CinematicAudio
extends Node
## #2118: the flyover's and the closing's recorded sound tracks (`audio/cinematic/`), which nothing played.
## Watches for the two cinematics by script file, so this autoload child never loads level code.
## The gains bring each to about -16 LUFS; the Master limiter holds the peaks.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const FLYOVER := preload("res://audio/cinematic/sfx_flyover.ogg")
const HEART_STOPS := preload("res://audio/cinematic/sfx_closing_heart_stops.ogg")
const SECOND_LIGHT := preload("res://audio/cinematic/sfx_closing_second_light.ogg")
const FLYOVER_DB := 2.5
const HEART_STOPS_DB := 7.0
const SECOND_LIGHT_DB := 3.5
## The comic's voice and panel sounds (`ComicPlayer` makes one player per cue).
const COMIC_DB := 1.5
## `ClosingCinematic.SECOND_WAKES_S`.
const SECOND_LIGHT_AT_S := 15.2
## `ClosingCinematic.START_S` (#2297): the film starts after the boss's death, so its clock is that far on.
const CLOSING_START_S := 4.4


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer and _is_comic(node.get_parent()):
		(node as AudioStreamPlayer).volume_db += COMIC_DB
		return
	var script := node.get_script() as Script
	if script == null:
		return
	match script.resource_path.get_file():
		"flyover.gd":
			_stop_with(node, _play("Flyover", FLYOVER, FLYOVER_DB))
		"closing_cinematic.gd":
			_stop_with(node, _play("HeartStops", HEART_STOPS, HEART_STOPS_DB))
			var light := _player("SecondLight", SECOND_LIGHT, SECOND_LIGHT_DB)
			_stop_with(node, light)
			var timer := Timer.new()
			timer.one_shot = true
			light.add_child(timer)
			timer.timeout.connect(light.play)
			timer.start(SECOND_LIGHT_AT_S - CLOSING_START_S)


func _is_comic(node: Node) -> bool:
	var script: Script = node.get_script() if node != null else null
	return script != null and script.resource_path.get_file() == "comic_player.gd"


func _player(player_name: String, stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.stream = stream
	player.volume_db = volume_db
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	add_child(player, true)
	return player


func _play(player_name: String, stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := _player(player_name, stream, volume_db)
	player.play()
	return player


## The sound ends with its cinematic: on a skip (`finished`) or when the node goes.
func _stop_with(cinematic: Node, player: AudioStreamPlayer) -> void:
	if cinematic.has_signal(&"finished"):
		cinematic.connect(&"finished", player.queue_free, CONNECT_ONE_SHOT)
	cinematic.tree_exiting.connect(player.queue_free, CONNECT_ONE_SHOT)
