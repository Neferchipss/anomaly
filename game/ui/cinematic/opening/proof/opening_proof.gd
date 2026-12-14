extends Node3D
## #2038 proof capture only: the assembled opening, each page filled. Shot 0 page 1 (panel 4 about to turn the
## page), 1 page 2 (panel 7 before the white-out), 2 page 3 (panel 10 before the long blink), 3 page 4 (the hand
## on the gun), 4 the last panel pushing in to hand over to the flyover.

const PLAYER_SCENE := preload("res://ui/cinematic/comic_player.tscn")
## Comic seconds for each shot.
const TIMES: Array[float] = [19.85, 32.3, 47.6, 53.6, 54.8]
## Comic seconds moved on per frame on the way there.
const STEP_S := 0.25
const STEPS_PER_FRAME := 2

var _rig: Node
var _player: ComicPlayer
var _target: float = 0.0
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	if _rig != null:
		_rig.process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = PLAYER_SCENE.instantiate() as ComicPlayer
	_player.auto_advance = false
	add_child(_player)
	_player.play(OpeningRun.opening())


func _process(_delta: float) -> void:
	var index: int = int(_rig.get(&"_shot_index")) if _rig != null else 0
	if index != _applied and index >= 0 and index < TIMES.size():
		_applied = index
		_target = TIMES[index]
	for i: int in STEPS_PER_FRAME:
		if _player.playing and _player.time < _target - 0.001:
			_player.advance(minf(STEP_S, _target - _player.time))
