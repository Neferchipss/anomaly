extends SceneTree
## #383 proof helper: mixes the Pouncer cues in order (idle, whistle, whoosh, landing, yelp, burst, death)
## into one WAV for the waveform/spectrogram image.
## Run: godot --headless --path game --script res://audio/dev/task383_proof_dump.gd

const Synth := preload("res://audio/combat_sfx_synth.gd")
const SR := 44100


func _initialize() -> void:
	var tune: Object = load("res://core/tuning.gd").new()
	var events: Array = [ # [stream, start s, dB]
		[Synth.build_pouncer_hiss_loop(), 0.0, tune.jackal_pouncer_audio_idle_db],
		[Synth.build_pouncer_hiss_loop(), 1.6, tune.jackal_pouncer_audio_idle_db],
		[Synth.build_pouncer_whistle(tune.pouncer_tell_s), 2.0, tune.jackal_pouncer_audio_whistle_db],
		[Synth.build_pouncer_whoosh(), 2.7, tune.jackal_pouncer_audio_whoosh_db],
		[Synth.build_pouncer_landing(), 3.12, tune.jackal_pouncer_audio_landing_db],
		[Synth.build_pouncer_yelp(), 3.7, tune.jackal_pouncer_audio_parried_db],
		[Synth.build_pouncer_bottle_burst(), 4.5, tune.jackal_pouncer_audio_burst_db],
		[Synth.build_pouncer_death(), 5.3, tune.jackal_pouncer_audio_death_db],
	]
	var total: int = int(6.4 * SR)
	var mix := PackedFloat32Array()
	mix.resize(total)
	for e: Array in events:
		var wav: AudioStreamWAV = e[0]
		var gain: float = db_to_linear(e[2])
		var offset: int = int(float(e[1]) * SR)
		var n: int = wav.data.size() / 2
		for i: int in n:
			if offset + i < total:
				mix[offset + i] += float(wav.data.decode_s16(i * 2)) / 32767.0 * gain
	var peak: float = 0.0
	for v: float in mix:
		peak = maxf(peak, absf(v))
	var pcm := PackedByteArray()
	pcm.resize(total * 2)
	for i: int in total:
		pcm.encode_s16(i * 2, clampi(int(mix[i] / maxf(peak, 1.0) * 32767.0), -32767, 32767))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = SR
	out.data = pcm
	var err: int = out.save_to_wav("res://proof_out/task-383-pouncer-sequence.wav")
	print("saved err=%d peak=%.2f" % [err, peak])
	quit()
