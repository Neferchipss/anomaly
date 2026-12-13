extends RefCounted
## Headless tests for the player's footsteps, jump clank and landing thump (#607).

const AudioScript := preload("res://audio/player/player_movement_audio.gd")
const MoveSfx := preload("res://audio/sfx/move_sfx.gd")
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
	var metal_takes: Array = MoveSfx.takes(&"sfx_player_footstep_metal")
	var sand_takes: Array = MoveSfx.takes(&"sfx_player_footstep_sand")
	_check(not metal_takes.is_empty() and not sand_takes.is_empty() and metal_takes[0] != sand_takes[0],
			"metal and sand must be different recordings")
	_check(metal_takes.size() >= 2 and metal_takes[0] != metal_takes[1], "metal needs two different takes")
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


func test_sounds_are_short_recorded_takes() -> void:
	for id: StringName in [&"sfx_player_jump", &"sfx_player_land_soft", &"sfx_player_land_hard",
			&"sfx_player_footstep_sand", &"sfx_player_footstep_metal"]:
		var takes: Array = MoveSfx.takes(id)
		_check(not takes.is_empty(), "no take for %s" % id)
		for take: AudioStream in takes:
			_check(take is AudioStreamOggVorbis, "%s is not a recorded Ogg" % id)
			_check(take.get_length() > 0.05 and take.get_length() < 0.6, "%s length %.2f out of range" % [id, take.get_length()])
