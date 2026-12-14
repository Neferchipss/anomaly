extends RefCounted
## D-014: the full-screen opening film: its shot table and lines, and NEW GAME's hand-over with the comic as fallback.

const DEMO := "res://ui/film/demo/demo_film.tres"
const LEVEL_1 := "res://levels/level1/level_1.tscn"
const SHOTS: Array[String] = ["s01", "s02", "s03", "s04", "s05a", "s05b", "s06", "s07", "s08a", "s08b", "s09a", "s09b",
	"s09c", "s10", "s11", "s13", "s14"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_the_shots_follow_each_other_for_65_seconds() -> void:
	var film := load(OpeningRun.FILM_PATH) as FilmScript
	var at: float = 0.0
	var ids: Array[String] = []
	for shot: FilmShot in film.shots:
		ids.append(shot.scene_path.get_file().get_basename())
		if not is_equal_approx(shot.start, at):
			fail("%s starts at %.2f, the shot before ends at %.2f" % [ids[-1], shot.start, at])
		at = shot.start + shot.length
	if ids != SHOTS:
		fail("shots out of order: %s" % [ids])
	if not is_equal_approx(at, 65.0):
		fail("the film runs %.2f s, not 65" % at)
	if film.shots[OpeningRun.LAUNCH_AT_SHOT].scene_path.get_file() != "s11.tscn":
		fail("the level must load behind s11, the long flight")
	var score := load(film.music_path) as AudioStream
	if score == null or absf(score.get_length() - at) > 0.2:
		fail("the score must be as long as the film")


func test_the_lines_fit_and_never_overlap() -> void:
	var film := load(OpeningRun.FILM_PATH) as FilmScript
	var end: float = 0.0
	for sub: FilmSubtitle in film.subtitles:
		if sub.start < end:
			fail("'%s' starts before the line before it is gone" % sub.text)
		end = sub.start + sub.length
		if sub.text.length() / sub.length > 18.0:
			fail("'%s' is too fast to read" % sub.text)
	if end > film.total_duration():
		fail("the last line runs past the film")


func test_every_line_is_spoken_inside_its_subtitle() -> void:
	var film := load(OpeningRun.FILM_PATH) as FilmScript
	if film.lines.size() != film.subtitles.size():
		fail("%d recorded lines for %d subtitles" % [film.lines.size(), film.subtitles.size()])
		return
	for i: int in film.lines.size():
		var line: FilmLine = film.lines[i]
		var sub: FilmSubtitle = film.subtitles[i]
		var voice := load(line.voice_path) as AudioStream
		if voice == null:
			fail("no recording at %s" % line.voice_path)
			continue
		var end: float = line.start + voice.get_length()
		var next: float = film.lines[i + 1].start if i + 1 < film.lines.size() else film.total_duration()
		if line.start < sub.start or line.start > sub.start + 0.5:
			fail("line %d starts away from its subtitle" % (i + 1))
		if end > next:
			fail("line %d is still talking when the next one starts" % (i + 1))
		if end > sub.start + sub.length + 0.6:
			fail("line %d talks on after its subtitle is gone" % (i + 1))


## A film with a shot missing never plays: the comic does.
func test_a_missing_shot_falls_back_to_the_comic() -> void:
	OpeningRun.preload_level = false
	var film := (load(DEMO) as FilmScript).duplicate(true) as FilmScript
	film.shots = film.shots.duplicate()
	var gone := FilmShot.new()
	gone.scene_path = "res://levels/cinematics/film/never.tscn"
	film.shots.append(gone)
	var path: String = "user://test_opening_film.tres"
	ResourceSaver.save(film, path)
	OpeningRun.film_path = path
	if OpeningRun.opening_film() != null:
		fail("a film with a missing shot must not play")
	var run: OpeningRun = OpeningRun.replay(_tree())
	if run.plays_film or not run.player is ComicPlayer:
		fail("the comic must play instead")
	run.queue_free()
	await _tree().process_frame
	DirAccess.remove_absolute(path)
	_restore()


func test_the_film_plays_and_a_skip_starts_the_level_once() -> void:
	OpeningRun.preload_level = false
	OpeningRun.film_path = DEMO
	var launched: Array[int] = [0]
	var run: OpeningRun = OpeningRun.new_game(_tree(), func() -> Error:
		launched[0] += 1
		return OK, LEVEL_1)
	if not run.plays_film or not run.player is FilmPlayer:
		fail("a complete film must play")
	var player := run.player as FilmPlayer
	player.auto_advance = false
	run.set_process(false)
	var frames: int = 0
	while player.is_preparing() and frames < 600:
		frames += 1
		await _tree().process_frame
	if launched[0] != 0:
		fail("the level must not start with the film")
	player.skip()
	run._process(0.016)
	if launched[0] != 1 or not run.skipped:
		fail("a skip starts the level once (launched %d, skipped %s)" % [launched[0], run.skipped])
	run.queue_free()
	await _tree().process_frame
	_restore()


func _restore() -> void:
	OpeningRun.film_path = OpeningRun.FILM_PATH
	OpeningRun.preload_level = true
