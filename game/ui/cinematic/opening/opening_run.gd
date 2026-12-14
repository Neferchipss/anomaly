class_name OpeningRun
extends Node
## #2038: plays the opening comic (`opening.tres`) and hands over to the flyover that NEW GAME's Level 1 opens with.
##
## Lives under the tree's root, so it outlasts the title screen. While panel 10 plays, NEW GAME's own launch
## (`launch`) starts loading Level 1; the loading cover and the shader warm-up run under the comic. When the comic
## ends, its last picture holds until the level is up, then fades off the flyover's first frame. Holding a key
## skips the comic and the flyover, straight to the gun coming up. A replay (from the credits) only plays the comic.
##
## D-014: the full-screen film (`FILM_PATH`) plays instead once every one of its shots is in the game; until then the
## comic does. The film has its own flight to the machine and ends in Nine's eyes, so the flyover is skipped after it.
## Its shots and then the level load behind the loading screen before it starts (#2235): the level coming up froze the
## picture for four seconds, and the shots took ten seconds of black.

## Once, when the run is over: in the level (NEW GAME) or back on the title (a replay).
signal done

const OPENING_PATH := "res://ui/cinematic/opening/opening.tres"
const PLAYER_SCENE := preload("res://ui/cinematic/comic_player.tscn")
const FILM_PATH := "res://ui/film/opening/opening_film.tres"
const FILM_PLAYER_SCENE := preload("res://ui/film/film_player.tscn")
## Over the loading cover (layer 100), so the load is never seen.
const LAYER := 110
## Panel (0-based) whose start launches the level load: about 12 s before the end, enough to load behind it.
const LAUNCH_AT_PANEL := 9
## The film's shot (0-based) that does the same: s11, the flight along the cable, 17 s before the end.
const LAUNCH_AT_SHOT := 14
## The part of the loading bar that the film's shots fill; the level fills the rest.
const SHOTS_SHARE := 0.6
## The last picture fades off the flyover's first frame.
const FADE_S := 0.45

## Off: the level is not loaded ahead while the comic plays (tests that never go to the level).
static var preload_level: bool = true
## The film to play. Empty: always the comic (its tests).
static var film_path: String = FILM_PATH

## Starts the level (`MainMenu.start_new_game`). Empty for a replay.
var launch: Callable
## After the comic, the last picture waits this long at most for the level, then fades anyway.
var max_wait_s: float = 25.0
## A `FilmPlayer` or a `ComicPlayer`: both have `playing`, `index`, `time`, `skip()` and `%Screen`.
var player: CanvasLayer
var plays_film: bool = false
var skipped: bool = false
var launched: bool = false

var _level_path: String = ""
## The level waits for the panels: they share scripts with it, and loading both at once can break either.
var _preload_wanted: bool = false
var _preload_requested: bool = false
var _level_packed: PackedScene
var _comic_over: bool = false
var _fading: float = -1.0
var _finished: bool = false
var _handed_over: bool = false
## The level came up while the comic still plays: the tree stays paused (flyover, music, enemies) until it ends.
var _holding_level: bool = false
var _waited_s: float = 0.0
## The loading screen over the film while its shots and the level load. Null once the film starts.
var _cover: LoadingScreen
var _cover_s: float = 0.0
## The level under the film is not drawn: the film needs the graphics card.
var _level_hidden: bool = false


## Plays the opening for NEW GAME: `launch_level` starts the level, `level_path` is preloaded meanwhile.
static func new_game(tree: SceneTree, launch_level: Callable, level_path: String) -> OpeningRun:
	var run := new()
	run.name = "OpeningRun"
	run.launch = launch_level
	run._level_path = level_path
	tree.root.add_child(run)
	run.start()
	return run


## Plays the opening again over the title screen.
static func replay(tree: SceneTree) -> OpeningRun:
	var run := new()
	run.name = "OpeningReplay"
	tree.root.add_child(run)
	run.start()
	return run


static func opening() -> ComicScript:
	return load(OPENING_PATH) as ComicScript


## The film, or null while any of its shots is missing.
static func opening_film() -> FilmScript:
	if film_path.is_empty() or not ResourceLoader.exists(film_path):
		return null
	var film := load(film_path) as FilmScript
	if film == null or film.shots.is_empty():
		return null
	for shot: FilmShot in film.shots:
		if not ResourceLoader.exists(shot.scene_path):
			return null
	return film


func start() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# #2357: the title menu still holds the mouse under this.
	MouseOwner.blank(self)
	_preload_wanted = preload_level and launch.is_valid() and not _level_path.is_empty() \
			and ResourceLoader.exists(_level_path)
	var film: FilmScript = opening_film()
	plays_film = film != null
	if plays_film:
		var film_player := FILM_PLAYER_SCENE.instantiate() as FilmPlayer
		player = film_player
		film_player.layer = LAYER
		film_player.keep_last_camera = true
		add_child(film_player)
		film_player.shot_started.connect(_on_panel_started)
		film_player.handover.connect(func(_view: Transform3D, _fov: float) -> void: _handed_over = true)
		film_player.finished.connect(_on_comic_finished)
		if _preload_wanted:
			film_player.hold_start = true
			_show_cover()
		film_player.play(film)
		return
	var comic_player := PLAYER_SCENE.instantiate() as ComicPlayer
	player = comic_player
	comic_player.layer = LAYER
	add_child(comic_player)
	comic_player.panel_started.connect(_on_panel_started)
	comic_player.handover.connect(func(_view: Transform3D) -> void: _handed_over = true)
	comic_player.finished.connect(_on_comic_finished)
	comic_player.play(opening())


func is_finished() -> bool:
	return _finished


func _on_panel_started(index: int) -> void:
	if index >= _launch_at():
		_launch()


func _launch_at() -> int:
	return LAUNCH_AT_SHOT if plays_film else LAUNCH_AT_PANEL


func _player_loading() -> bool:
	return (player as FilmPlayer).is_preparing() if plays_film else (player as ComicPlayer).is_loading()


## The loading screen for the level that comes after the film.
func _show_cover() -> void:
	_cover = (load(LoadingScreen.SCENE_PATH_LOADING) as PackedScene).instantiate() as LoadingScreen
	_cover.layer = LAYER + 1
	add_child(_cover)
	var loader: Node = get_tree().root.get_node_or_null(^"SceneLoader")
	_cover.show_level(loader.get_script().call(&"level_title", _level_path) if loader != null else {})
	_cover.start_tips(LoadingTips.owned_tools(Progress.shared()), InputGlyphs.using_gamepad(get_tree()))
	_cover.set_active(true)
	_cover.set_progress(0.0)


## The shots fill the first part of the bar, the level the rest. Then the film starts, with nothing left to load.
func _update_cover(delta: float) -> void:
	var film_player := player as FilmPlayer
	if not film_player.is_waiting():
		_cover.set_progress(film_player.prepared_share() * SHOTS_SHARE)
		return
	var loader: Node = get_tree().root.get_node_or_null(^"SceneLoader")
	var panel: Node = loader.get(&"panel") if loader != null else null
	if panel != null and is_instance_valid(panel):
		_cover.set_progress(lerpf(SHOTS_SHARE, 1.0, (panel.get_node(^"%Progress") as Range).ratio))
	_cover_s += minf(delta, 0.1)
	if launched and (_holding_level or _level_path.is_empty()) or _cover_s >= max_wait_s:
		_cover.queue_free()
		_cover = null
		film_player.hold_start = false


func _hide_level(hide: bool) -> void:
	if _level_hidden != hide:
		_level_hidden = hide
		get_tree().root.disable_3d = hide


func _player_index() -> int:
	return (player as FilmPlayer).index if plays_film else (player as ComicPlayer).index


func _on_comic_finished() -> void:
	_comic_over = true
	# Played out, the last panel pushes in and hands its view over; a skip does not.
	skipped = not _handed_over
	# A launched run waits for `_process` to hand over: the title screen behind `launch` is freed by then.
	if not launched:
		if launch.is_valid():
			_launch()
		else:
			_fading = 0.0


## Starts the level once, after the preload (if any) is in hand: the loader then finds it in the cache.
func _launch() -> void:
	if launched or not launch.is_valid() or not _preload_done():
		return
	launched = true
	var result: Variant = launch.call()
	# No level is coming: the comic simply fades when it ends.
	if result is int and int(result) != OK:
		_level_path = ""


func _preload_done() -> bool:
	if _preload_wanted:
		if _player_loading():
			return false
		_preload_wanted = false
		_preload_requested = ResourceLoader.load_threaded_request(_level_path) == OK
	if not _preload_requested or _level_packed != null:
		return true
	var status: int = ResourceLoader.load_threaded_get_status(_level_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_level_packed = ResourceLoader.load_threaded_get(_level_path) as PackedScene
	else:
		_preload_requested = false
	return true


func _process(delta: float) -> void:
	if _finished:
		return
	# Input goes to the last node under the root first: stay ahead of the level and the loading cover.
	if get_index() != get_parent().get_child_count() - 1:
		get_parent().move_child.call_deferred(self, -1)
	if _preload_wanted:
		_preload_done()
	if launch.is_valid() and not launched and (_comic_over or _cover != null or _player_index() >= _launch_at()):
		_launch()
	if _cover != null:
		_update_cover(delta)
	if _comic_over and _fading < 0.0:
		_waited_s += minf(delta, 0.1)
		if launched and (_level_path.is_empty() or _waited_s >= max_wait_s):
			_fading = 0.0
	if _fading < 0.0 and launched and not _level_path.is_empty() and _level_ready():
		if _comic_over:
			_take_over_flyover()
			_fading = 0.0
		else:
			_holding_level = true
			get_tree().paused = true
			_hide_level(plays_film)
	if _fading >= 0.0:
		_fading += minf(delta, 0.1)
		var k: float = clampf(_fading / FADE_S, 0.0, 1.0)
		player.get_node(^"%Screen").modulate.a = 1.0 - k
		if k >= 1.0:
			_end()


## The level is the current scene and the loading cover is gone.
func _level_ready() -> bool:
	var tree: SceneTree = get_tree()
	var loader: Node = tree.root.get_node_or_null(^"SceneLoader")
	if loader != null and bool(loader.call(&"is_loading")):
		return false
	var scene: Node = tree.current_scene
	return scene != null and scene.scene_file_path == _level_path


## A skip goes past the flyover too, to the gun coming up; so does the film, which flew there itself.
func _take_over_flyover() -> void:
	_hide_level(false)
	if _holding_level:
		_holding_level = false
		get_tree().paused = _pause_card_open()
	var flyover: Node = get_tree().current_scene.get_node_or_null(^"Flyover")
	if (skipped or plays_film) and flyover != null and flyover.has_method(&"skip"):
		flyover.call(&"skip")
	# The film played out shows the gun already up: the level must not draw it a second time.
	if plays_film and not skipped:
		_settle_gun()


## A focus loss during the load or the film opened a pause card: stay paused behind it (as `SceneLoader` does).
func _pause_card_open() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"pause_menu"):
		if node.call(&"is_menu_open"):
			return true
	return false


## Runs the gun animator past its draw, as s14 does for the gun in the film's last picture.
func _settle_gun() -> void:
	var animator: Node = get_tree().current_scene.get_node_or_null(^"Player/Camera/MultiF/Anim")
	if animator != null:
		animator.call(&"_physics_process", 0.0)
		animator.call(&"_physics_process", 3.0)


## Keys and buttons while the last picture holds belong to the comic: not to the title behind it, nor to the
## flyover (which would skip on them).
func _input(event: InputEvent) -> void:
	if _finished or (player != null and bool(player.get(&"playing"))):
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _end() -> void:
	_finished = true
	_hide_level(false)
	if _holding_level:
		get_tree().paused = _pause_card_open()
	if player != null:
		player.queue_free()
		player = null
	done.emit()
	queue_free()


func _exit_tree() -> void:
	_hide_level(false)
