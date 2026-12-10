extends SceneTree
## Proof for #607: mixes a 6 s timeline (run, jump, air, blast-jump landing, run again) into a WAV.
## Run: godot --headless --path game --script res://audio/proof/player_movement_clip.gd
## Writes res://proof_out/task-607-run-jump-land.wav (git-ignored); ffmpeg turns it into a clip.

const SynthScript := preload("res://audio/player/player_sfx_synth.gd")
const LEN_S := 6.0


func _mix(buf: PackedFloat32Array, cue: String, at_s: float, db: float, pitch: float = 1.0) -> void:
	var samples: PackedFloat32Array = SynthScript.samples_of(cue)
	var peak: float = 0.0001
	for s: float in samples:
		peak = maxf(peak, absf(s))
	var gain: float = db_to_linear(db) / peak
	var start: int = int(at_s * SynthScript.SAMPLE_RATE)
	for i: int in int(samples.size() / pitch):
		var j: int = start + i
		if j >= buf.size():
			break
		buf[j] += samples[int(i * pitch)] * gain


func _initialize() -> void:
	var buf := PackedFloat32Array()
	buf.resize(int(LEN_S * SynthScript.SAMPLE_RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 607
	# Run at 10.5 m/s, a step every 3.2 m = 0.305 s.
	var stride: float = 3.2 / 10.5
	var t: float = 0.2
	var n: int = 0
	while t < 2.0:
		_mix(buf, "step_%d_dust" % (n % 2), t, -18.0, 1.0 + rng.randf_range(-0.04, 0.04))
		t += stride
		n += 1
	_mix(buf, "jump", 2.1, -14.0)
	# Airborne 2.1..3.6 s: silence. Then a blast-jump landing (14+ m/s).
	_mix(buf, "land", 3.6, -6.0)
	t = 3.9
	while t < 5.6:
		_mix(buf, "step_%d_metal" % (n % 2), t, -18.0, 1.0 + rng.randf_range(-0.04, 0.04))
		t += stride
		n += 1
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SynthScript.SAMPLE_RATE
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i: int in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	wav.data = bytes
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proof_out"))
	var path: String = ProjectSettings.globalize_path("res://proof_out/task-607-run-jump-land.wav")
	print("wrote ", path, " ", wav.save_to_wav(path))
	quit()
