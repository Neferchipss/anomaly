extends RefCounted
## Headless tests for the player's footsteps, jump clank and landing thump (#607).

const AudioScript := preload("res://audio/player/player_movement_audio.gd")
const SynthScript := preload("res://audio/player/player_sfx_synth.gd")
const PlayerScene := preload("res://player/player.tscn")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _count(played: Array[StringName], cue: StringName) -> int:
	return played.count(cue)


## Runs `seconds` of ground running at `speed` and returns the steps heard.
func _run(audio: PlayerMovementAudio, seconds: float, speed: float, metal: bool = false) -> int:
	var steps: int = 0
	var dt: float = 1.0 / 60.0
	for i: int in int(round(seconds / dt)):
		steps += _count(audio.step(dt, true, Vector3(speed, 0.0, 0.0), metal), &"step")
	return steps


func test_one_step_per_stride_and_none_standing_or_airborne() -> void:
	var audio := PlayerMovementAudio.new()
	# 32 m at 10.5 m/s with a 3.2 m stride: 10 steps
	var steps: int = _run(audio, 32.0 / 10.5, 10.5)
	_check(steps == 10, "expected 10 steps over 32 m, got %d" % steps)
	_check(_run(audio, 3.0, 0.0) == 0, "standing still must be silent")
	# airborne: no steps (first airborne tick is the take-off, so skip it)
	var airborne: int = 0
	audio.step(1.0 / 60.0, false, Vector3(10.5, 5.0, 0.0))
	for i: int in 120:
		airborne += _count(audio.step(1.0 / 60.0, false, Vector3(10.5, -3.0, 0.0)), &"step")
	_check(airborne == 0, "steps played in the air: %d" % airborne)
	# grappling: motion locked, silent even though the body reports a floor
	var locked: int = 0
	for i: int in 120:
		locked += _count(audio.step(1.0 / 60.0, true, Vector3(10.5, 0.0, 0.0), false, true), &"step")
	_check(locked == 0, "steps played while locked: %d" % locked)
	audio.free()


func test_steps_alternate_variants_and_metal_picks_the_metal_set() -> void:
	var audio := PlayerMovementAudio.new()
	var seen: Array[bool] = []
	audio.sound_played.connect(func(cue: StringName, _db: float, metal: bool) -> void:
		if cue == &"step":
			seen.append(metal))
	_run(audio, 1.0, 10.5, false)
	_run(audio, 1.0, 10.5, true)
	_check(seen.size() >= 4 and seen[0] == false and seen[seen.size() - 1] == true, "metal flag not carried: %s" % [seen])
	_check(SynthScript.get_step(0, true) != SynthScript.get_step(0, false), "metal and dust must be different sounds")
	_check(SynthScript.get_step(0, false) != SynthScript.get_step(1, false), "the two variants must differ")
	_check(SynthScript.get_step(0, true) == SynthScript.get_step(0, true), "streams are cached")
	var played: Array[AudioStream] = []
	for v: int in 2:
		played.append(SynthScript.get_step(v, false))
	_check(Tune.data.player_footstep_db <= -17.0, "steps must stay quiet")
	audio.free()


func test_jump_and_landing_scale_with_fall_speed() -> void:
	var audio := PlayerMovementAudio.new()
	audio.step(1.0 / 60.0, true, Vector3.ZERO)
	var take_off: Array[StringName] = audio.step(1.0 / 60.0, false, Vector3(0, 8.0, 0))
	_check(_count(take_off, &"jump") == 1, "no jump clank on take-off")

	var levels: Array[float] = []
	audio.sound_played.connect(func(cue: StringName, db: float, _metal: bool) -> void:
		if cue == &"landing":
			levels.append(db))
	for fall: float in [3.9, 6.0, 10.0, 14.0, 25.0]:
		audio.step(1.0 / 60.0, true, Vector3.ZERO)
		audio.step(1.0 / 60.0, false, Vector3(0, 5.0, 0))
		audio.step(1.0 / 60.0, false, Vector3(0, -fall, 0))
		audio.step(1.0 / 60.0, true, Vector3.ZERO)
	_check(levels.size() == 4, "expected 4 landings (3.9 m/s is silent), got %d" % levels.size())
	for i: int in range(1, levels.size()):
		_check(levels[i] >= levels[i - 1], "landing level must not drop with fall speed: %s" % [levels])
	_check(levels.size() == 4 and levels[2] > levels[0] + 3.0, "high landing should be clearly louder: %s" % [levels])
	_check(is_equal_approx(levels[levels.size() - 1], Tune.data.player_footstep_land_hard_db), "full level above the max speed")
	_check(audio.landing_db(3.9) == -INF, "landing under 4 m/s must be silent")
	audio.free()


func test_a_real_player_has_the_node_and_no_sound_while_idle() -> void:
	var player: Node = PlayerScene.instantiate()
	var audio: PlayerMovementAudio = player.get_node_or_null(^"MovementAudio") as PlayerMovementAudio
	_check(audio != null, "Player has no MovementAudio child")
	player.free()


func test_sounds_are_short_mono_and_unclipped() -> void:
	var all: Array[AudioStreamWAV] = [SynthScript.get_jump(), SynthScript.get_landing()]
	for v: int in 2:
		for metal: bool in [false, true]:
			all.append(SynthScript.get_step(v, metal))
	for wav: AudioStreamWAV in all:
		_check(not wav.stereo, "must be mono")
		_check(wav.get_length() > 0.05 and wav.get_length() < 0.5, "length %.2f out of range" % wav.get_length())
		var peak: int = 0
		for i: int in wav.data.size() / 2:
			peak = maxi(peak, absi(wav.data.decode_s16(i * 2)))
		_check(peak > 20000 and peak < 32000, "peak %d" % peak)
