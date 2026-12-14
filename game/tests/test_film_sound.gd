extends RefCounted
## #2300: the opening film's music is heard from the first shot, sits 8 to 10 dB under each line, and every shot
## has effects on their own track on the SFX bus. Levels are read from the shipped files, decoded by the engine.

const PLAYER_PATH := "res://ui/film/film_player.tscn"

var _failed: Array[String] = []
var _cache: Dictionary = {}


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _film() -> FilmScript:
	return load(OpeningRun.FILM_PATH) as FilmScript


## The whole file as the mixer hears it.
func _frames(path: String) -> PackedVector2Array:
	if not _cache.has(path):
		var data := PackedVector2Array()
		var stream := load(path) as AudioStream if not path.is_empty() and ResourceLoader.exists(path) else null
		if stream != null:
			var playback: AudioStreamPlayback = stream.instantiate_playback()
			playback.start(0.0)
			data = playback.mix_audio(1.0, int(stream.get_length() * AudioServer.get_mix_rate()))
		_cache[path] = data
	return _cache[path]


## RMS in dB of `path` between `from` and `to` seconds.
func _level(path: String, from: float, to: float) -> float:
	var data: PackedVector2Array = _frames(path)
	var rate: float = AudioServer.get_mix_rate()
	var first: int = int(from * rate)
	var last: int = mini(int(to * rate), data.size())
	if last <= first:
		return -120.0
	var sum: float = 0.0
	for i: int in range(first, last):
		sum += (data[i].x * data[i].x + data[i].y * data[i].y) * 0.5
	return linear_to_db(maxf(sqrt(sum / (last - first)), 0.000001))


## The loudest quarter second between `from` and `to`.
func _loudest(path: String, from: float, to: float) -> float:
	var best: float = -120.0
	var at: float = from
	while at < to - 0.01:
		best = maxf(best, _level(path, at, minf(at + 0.25, to)))
		at += 0.125
	return best


func _length(path: String) -> float:
	return (load(path) as AudioStream).get_length()


func test_music_is_audible_from_the_first_shot() -> void:
	var film := _film()
	for second: int in 57:
		var db: float = _level(film.music_path, second, second + 1.0)
		if db < -34.0:
			fail("the music is at %.1f dB in second %d: not audible" % [db, second])


func test_music_is_8_to_10_db_under_every_line() -> void:
	var film := _film()
	for i: int in film.lines.size():
		var line: FilmLine = film.lines[i]
		var long: float = _length(line.voice_path)
		var voice: float = _level(line.voice_path, 0.0, long)
		var music: float = _level(film.music_path, line.start, line.start + long)
		var under: float = voice - music
		print("line %02d  voice %.1f  music %.1f  under %.1f dB" % [i + 1, voice, music, under])
		if under < 7.5 or under > 10.5:
			fail("line %d: music is %.1f dB under the voice, wanted 8 to 10" % [i + 1, under])


func test_music_is_full_on_the_title_and_after_get_up() -> void:
	var film := _film()
	for span: Array in [[46.45, 47.95], [62.0, 64.5]]:
		var db: float = _level(film.music_path, span[0], span[1])
		if db < -18.0:
			fail("music %.1f dB from %.2f s: the hit does not land" % [db, span[0]])


func test_every_shot_has_effects_and_the_big_moments_hit() -> void:
	var film := _film()
	var path: String = film.sfx_path
	if _frames(path).is_empty():
		fail("the film has no effects track")
		return
	if absf(_length(path) - film.total_duration()) > 0.2:
		fail("the effects track is %.2f s, the film %.2f" % [_length(path), film.total_duration()])
	for shot: FilmShot in film.shots:
		var db: float = _loudest(path, shot.start, shot.start + shot.length)
		if db < -34.0:
			fail("%s has no effect to hear (%.1f dB)" % [shot.scene_path.get_file(), db])
	var moments: Dictionary = {"the needle": 31.5, "the veins' heartbeat": 34.85, "the great heart": 36.1,
			"the tank bursting": 26.95, "the foot landing": 42.5, "the DEADPUMP title": 46.45, "the pistol": 63.5}
	for what: String in moments:
		var db: float = _loudest(path, moments[what], moments[what] + 0.5)
		if db < -30.0:
			fail("%s at %.2f s is only %.1f dB" % [what, moments[what], db])


func test_effects_never_bury_a_line() -> void:
	var film := _film()
	for i: int in film.lines.size():
		var line: FilmLine = film.lines[i]
		var long: float = _length(line.voice_path)
		var under: float = _level(line.voice_path, 0.0, long) - _level(film.sfx_path, line.start, line.start + long)
		print("line %02d  effects %.1f dB under the voice" % [i + 1, under])
		if under < 6.0:
			fail("line %d: effects are only %.1f dB under the voice" % [i + 1, under])


func test_the_player_plays_the_effects_on_the_sfx_bus_and_a_skip_stops_them() -> void:
	var player := (load(PLAYER_PATH) as PackedScene).instantiate() as FilmPlayer
	player.auto_advance = false
	player.settings = Settings.new("user://test_film_sound.cfg")
	_tree().root.add_child(player)
	await _tree().process_frame
	player.play(_film())
	var frames: int = 0
	while player.is_preparing() and frames < 600:
		frames += 1
		await _tree().process_frame
	var sfx: AudioStreamPlayer = player.sfx_player()
	if sfx == null or not sfx.playing:
		fail("the effects do not play with the film")
	else:
		if sfx.bus != AudioBuses.BUS_SFX:
			fail("the effects are on %s, the SOUND EFFECTS slider must cover them" % sfx.bus)
		player.skip()
		if sfx.playing:
			fail("a skip leaves the effects playing")
	player.queue_free()
	await _tree().process_frame
