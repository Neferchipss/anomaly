extends AudioStreamPlayer3D
## Placeholder Kite sound (lane `feel` replaces it): a seamless looping creak of rusty hinges with a
## slow wing flap for flight, and a winch ratchet that speeds up and ends in a hard clank for the
## harpoon tell. Both are synthesised, so there are no audio files.

const MIX_RATE := 22050
const LOOP_S := 2.0
## Flap rate of the flight loop (one beat per LOOP_S / FLAPS_PER_LOOP).
const FLAPS_PER_LOOP := 3
const RATCHET_START_HZ := 7.0
const RATCHET_END_HZ := 30.0

var _flight: AudioStreamWAV
var _ratchet_player: AudioStreamPlayer3D


func _ready() -> void:
	if AudioServer.get_bus_index(&"SFX") >= 0:
		bus = &"SFX"
	unit_size = 8.0
	max_distance = 60.0


## Starts the looping flight creak (distinct from every other enemy's presence loop).
func play_flight() -> void:
	if _flight == null:
		_flight = make_flight_loop()
	stream = _flight
	play()


func stop_flight() -> void:
	stop()


## Winch ratchet over `duration_s`, accelerating, ending in a clank. Plays on its own player so the
## flight loop keeps going underneath.
func play_ratchet(duration_s: float) -> void:
	if _ratchet_player == null:
		_ratchet_player = AudioStreamPlayer3D.new()
		_ratchet_player.name = "Ratchet"
		_ratchet_player.unit_size = unit_size
		_ratchet_player.max_distance = max_distance
		if AudioServer.get_bus_index(&"SFX") >= 0:
			_ratchet_player.bus = &"SFX"
		add_child(_ratchet_player)
	_ratchet_player.stream = make_ratchet(duration_s)
	_ratchet_player.play()


func stop_ratchet() -> void:
	if _ratchet_player != null:
		_ratchet_player.stop()


static func make_flight_loop() -> AudioStreamWAV:
	var count: int = int(LOOP_S * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 374
	var noise: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(count)
		# Hinge creak: two detuned saw-ish tones, a wobble whose period divides the loop exactly.
		var wobble: float = sin(TAU * t * 2.0)
		var f1: float = 310.0 + 40.0 * wobble
		var creak: float = signf(sin(TAU * f1 * float(i) / float(MIX_RATE))) * 0.25 \
				+ sin(TAU * 463.0 * float(i) / float(MIX_RATE)) * 0.18
		creak *= 0.5 + 0.5 * sin(TAU * t * 3.0 + 1.0)
		# Wing flap: a low whoomp each beat from filtered noise.
		var beat: float = fmod(t * float(FLAPS_PER_LOOP), 1.0)
		var flap_env: float = exp(-beat * 7.0)
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.08)
		var flap: float = noise * flap_env * 1.6 + sin(TAU * 62.0 * beat) * flap_env * 0.5
		var sample: float = clampf(creak * 0.55 + flap * 0.6, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 9000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav


static func make_ratchet(duration_s: float) -> AudioStreamWAV:
	var count: int = int(duration_s * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3741
	var click_phase: float = 0.0
	var click_age: float = 1.0
	var clank_start: int = maxi(0, count - int(0.12 * MIX_RATE))
	for i: int in count:
		var t: float = float(i) / float(count)
		click_phase += lerpf(RATCHET_START_HZ, RATCHET_END_HZ, t * t) / float(MIX_RATE)
		if click_phase >= 1.0:
			click_phase -= 1.0
			click_age = 0.0
		click_age += 1.0 / float(MIX_RATE)
		var click: float = exp(-click_age * 260.0) * (sin(TAU * 1700.0 * click_age) * 0.7 + rng.randf_range(-0.3, 0.3))
		var sample: float = click * lerpf(0.5, 1.0, t)
		if i >= clank_start:
			var age: float = float(i - clank_start) / float(MIX_RATE)
			sample += exp(-age * 30.0) * (sin(TAU * 220.0 * age) * 0.8 + sin(TAU * 647.0 * age) * 0.5)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 14000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	return wav
