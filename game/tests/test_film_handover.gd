extends RefCounted
## #2235: the opening film's last frame and Level 1's first are the same view: the fov the film hands over is the
## player's own, so nothing zooms when the black bars go.

const PLAYER := preload("res://ui/film/film_player.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_last_shot_hands_over_the_players_fov() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var shot := FilmShot.new()
	shot.scene_path = "res://levels/cinematics/film/s14.tscn"
	shot.length = 5.5
	var film := FilmScript.new()
	film.shots = [shot] as Array[FilmShot]
	var player := PLAYER.instantiate() as FilmPlayer
	player.auto_advance = false
	player.keep_last_camera = true
	player.clock_source = func() -> float: return -1.0
	var handed: Array[float] = []
	player.handover.connect(func(_view: Transform3D, fov: float) -> void: handed.append(fov))
	tree.root.add_child(player)
	await tree.process_frame
	player.play(film)
	var frames: int = 0
	while player.is_preparing() and frames < 600:
		frames += 1
		await tree.process_frame
	for i: int in 70:
		player.advance(0.1)
	if handed.size() != 1:
		fail("the film must hand over once, got %d" % handed.size())
	elif absf(handed[0] - Tune.data.player_fov_deg) > 0.2:
		fail("hand-over fov %.1f, Level 1 is %.1f" % [handed[0], Tune.data.player_fov_deg])
	player.queue_free()
	await tree.process_frame


## NEW GAME's `launch` belongs to the title screen, which the level replaces while the film still plays: the run
## must still wait for the level and skip its flyover, not fade off like a replay.
func test_the_end_of_the_film_still_takes_over_once_the_title_is_gone() -> void:
	var title := Node.new()
	var run := OpeningRun.new()
	run.launch = Callable(title, &"get_name")
	run.launched = true
	run.plays_film = true
	title.free()
	run.call(&"_on_comic_finished")
	if float(run.get(&"_fading")) >= 0.0:
		fail("the run fades straight away: Level 1 is left in its flyover")
	run.free()
