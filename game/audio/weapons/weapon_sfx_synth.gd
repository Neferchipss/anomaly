class_name WeaponSfxSynth
extends RefCounted
## Deterministic 5-layer procedural weapon SFX synthesizer and PCM WAV tool (`#242`).
##
## Architecture follows `kb/references/gun-sound-layering.md` (DOOM Eternal / ULTRAKILL):
##   1. Transient crack  (<= 1.5 ms attack, high-frequency snap)
##   2. Sub / LFE thump  (pitch-swept low-end chest punch)
##   3. Saturated body   (band-shaped distorted chamber bark / scatter roar)
##   4. Mechanical foley (slide ping, automatic bolt clack, breech rack, rail transform lock)
##   5. Tight arena tail (damped multi-tap wasteland slap decay)
##
## All outputs are 44.1 kHz 16-bit signed PCM mono WAVs owned 100% by the project (original DSP).

const SAMPLE_RATE: int = 44100
const SOUND_PISTOL := &"pistol"
const SOUND_RIFLE := &"rifle"
const SOUND_VOLLEY := &"volley"
const SOUND_SWITCH := &"mode_switch"

const WAV_PATHS: Dictionary = {
	SOUND_PISTOL: "res://audio/sfx/weapons/pistol_shot.wav",
	SOUND_RIFLE: "res://audio/sfx/weapons/rifle_shot.wav",
	SOUND_VOLLEY: "res://audio/sfx/weapons/volley_shot.wav",
	SOUND_SWITCH: "res://audio/sfx/weapons/mode_switch.wav",
}

const TARGET_PEAK_DBFS: Dictionary = {
	SOUND_PISTOL: -2.5,
	SOUND_RIFLE: -4.5, # Extra headroom so 10/s full-auto overlaps never clip
	SOUND_VOLLEY: -1.5, # Biggest, heaviest punch in the arsenal
	SOUND_SWITCH: -5.0,
}

const SOUND_SEEDS: Dictionary = {
	SOUND_PISTOL: 0x24201A1,
	SOUND_RIFLE: 0x24202B2,
	SOUND_VOLLEY: 0x24203C3,
	SOUND_SWITCH: 0x24204D4,
}


## Synthesizes normalized float PCM samples in [-1.0, 1.0] for one of the four weapon sounds.
static func synthesize_samples(sound_id: StringName) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(SOUND_SEEDS.get(sound_id, 0x2420001))
	var samples: PackedFloat32Array
	match sound_id:
		SOUND_PISTOL:
			samples = _synth_pistol(rng)
		SOUND_RIFLE:
			samples = _synth_rifle(rng)
		SOUND_VOLLEY:
			samples = _synth_volley(rng)
		SOUND_SWITCH:
			samples = _synth_mode_switch(rng)
		_:
			return PackedFloat32Array()

	_apply_dc_block(samples)
	_apply_click_free_edges(samples, 0.0004, 0.014)
	var target_db: float = float(TARGET_PEAK_DBFS.get(sound_id, -3.0))
	_normalize_peak_db(samples, target_db)
	return samples


## Builds an in-memory 16-bit PCM `AudioStreamWAV` directly from the synthesizer.
static func build_stream(sound_id: StringName) -> AudioStreamWAV:
	var samples: PackedFloat32Array = synthesize_samples(sound_id)
	return samples_to_stream(samples, SAMPLE_RATE)


## Converts normalized float samples in [-1.0, 1.0] into a 16-bit mono `AudioStreamWAV`.
static func samples_to_stream(samples: PackedFloat32Array, sample_rate: int = SAMPLE_RATE) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = encode_pcm16(samples)
	return stream


## Encodes normalized float samples into little-endian signed 16-bit PCM bytes.
static func encode_pcm16(samples: PackedFloat32Array) -> PackedByteArray:
	var count: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i: int in range(count):
		var clamped: float = clampf(samples[i], -1.0, 1.0)
		var q: int = clampi(int(roundf(clamped * 32767.0)), -32768, 32767)
		var u: int = q & 0xFFFF
		var off: int = i * 2
		bytes[off] = u & 0xFF
		bytes[off + 1] = (u >> 8) & 0xFF
	return bytes


## Writes a standard 44-byte header RIFF/WAVE 16-bit PCM mono file to `res://` or OS path.
static func save_wav(path: String, samples: PackedFloat32Array, sample_rate: int = SAMPLE_RATE) -> Error:
	var abs_path: String = ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		return dir_err

	var pcm: PackedByteArray = encode_pcm16(samples)
	var data_size: int = pcm.size()
	var file: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()

	file.big_endian = false
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data_size)
	file.store_buffer("WAVE".to_ascii_buffer())
	file.store_buffer("fmt ".to_ascii_buffer())
	file.store_32(16) # PCM format chunk size
	file.store_16(1) # PCM = 1
	file.store_16(1) # Mono = 1 channel
	file.store_32(sample_rate)
	file.store_32(sample_rate * 2) # Byte rate
	file.store_16(2) # Block align
	file.store_16(16) # Bits per sample
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data_size)
	file.store_buffer(pcm)
	file.close()
	return OK


## Bakes all 4 weapon WAV files into `game/audio/sfx/weapons/`.
static func bake_all_wavs() -> Dictionary:
	var report: Dictionary = {}
	for sound_id: StringName in WAV_PATHS:
		var wav_path: String = str(WAV_PATHS[sound_id])
		var samples: PackedFloat32Array = synthesize_samples(sound_id)
		var err: Error = save_wav(wav_path, samples, SAMPLE_RATE)
		report[sound_id] = {
			"path": wav_path,
			"error": err,
			"stats": measure_stats(samples, SAMPLE_RATE),
		}
	return report


## Reads normalized float samples from a 16-bit PCM WAV file on disk.
static func read_wav_samples(path: String) -> PackedFloat32Array:
	var abs_path: String = ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path
	var file: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if file == null:
		return PackedFloat32Array()
	file.big_endian = false
	var riff: String = file.get_buffer(4).get_string_from_ascii()
	if riff != "RIFF":
		file.close()
		return PackedFloat32Array()
	file.get_32() # chunk size
	var wave: String = file.get_buffer(4).get_string_from_ascii()
	if wave != "WAVE":
		file.close()
		return PackedFloat32Array()

	var channels: int = 1
	var bits: int = 16
	var pcm_bytes := PackedByteArray()
	while file.get_position() + 8 <= file.get_length():
		var chunk_id: String = file.get_buffer(4).get_string_from_ascii()
		var chunk_size: int = file.get_32()
		if chunk_id == "fmt ":
			var fmt_start: int = file.get_position()
			file.get_16() # audio format
			channels = file.get_16()
			file.get_32() # sample rate
			file.get_32() # byte rate
			file.get_16() # block align
			bits = file.get_16()
			file.seek(fmt_start + chunk_size)
		elif chunk_id == "data":
			pcm_bytes = file.get_buffer(chunk_size)
			break
		else:
			file.seek(file.get_position() + chunk_size)
	file.close()

	if bits != 16 or pcm_bytes.is_empty():
		return PackedFloat32Array()
	return decode_pcm16(pcm_bytes, channels)


## Decodes signed 16-bit little-endian PCM bytes into normalized mono float samples.
static func decode_pcm16(pcm_bytes: PackedByteArray, channels: int = 1) -> PackedFloat32Array:
	var stride: int = maxi(channels, 1) * 2
	var frame_count: int = pcm_bytes.size() / stride
	var out := PackedFloat32Array()
	out.resize(frame_count)
	for i: int in range(frame_count):
		var off: int = i * stride
		var raw: int = int(pcm_bytes[off]) | (int(pcm_bytes[off + 1]) << 8)
		if raw >= 32768:
			raw -= 65536
		out[i] = float(raw) / 32768.0
	return out


## Extracts normalized float samples from an `AudioStreamWAV`.
static func stream_to_samples(stream: AudioStreamWAV) -> PackedFloat32Array:
	if stream == null or stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return PackedFloat32Array()
	return decode_pcm16(stream.data, 2 if stream.stereo else 1)


## Simulates rapid full-auto overlapping playback with pitch variation, per-voice gain trim,
## and SFX bus soft-limiting (matching `WeaponAudio` + `default_bus_layout.tres`).
static func simulate_full_auto_mix(
	shot_samples: PackedFloat32Array,
	shot_count: int,
	fire_rate_hz: float,
	pitch_scales: PackedFloat32Array,
	base_volume_db: float = -3.0,
	voice_trim_db: float = 1.0,
	limiter_ceiling_db: float = -1.0,
	sample_rate: int = SAMPLE_RATE,
) -> PackedFloat32Array:
	if shot_samples.is_empty() or shot_count <= 0 or fire_rate_hz <= 0.0:
		return PackedFloat32Array()

	var step_samples: int = int(roundf(float(sample_rate) / fire_rate_hz))
	var max_src_len: int = int(ceilf(float(shot_samples.size()) / 0.85))
	var total_len: int = maxi(1, (shot_count - 1) * step_samples + max_src_len)
	var mix := PackedFloat32Array()
	mix.resize(total_len)
	mix.fill(0.0)

	var voice_ends: PackedInt32Array = PackedInt32Array()
	for s: int in range(shot_count):
		var start_idx: int = s * step_samples
		var active_overlap: int = 0
		for end_idx: int in voice_ends:
			if end_idx > start_idx:
				active_overlap += 1
		var trim_db: float = minf(float(active_overlap) * voice_trim_db, 4.5)
		var gain: float = db_to_linear(base_volume_db - trim_db)
		var pitch: float = pitch_scales[s % pitch_scales.size()] if not pitch_scales.is_empty() else 1.0
		pitch = maxf(pitch, 0.5)
		var resampled_len: int = int(floorf(float(shot_samples.size() - 1) / pitch))
		voice_ends.append(start_idx + resampled_len)
		for k: int in range(resampled_len):
			var src_f: float = float(k) * pitch
			var i0: int = int(src_f)
			var frac: float = src_f - float(i0)
			var val: float = lerpf(shot_samples[i0], shot_samples[i0 + 1], frac)
			var dst_idx: int = start_idx + k
			if dst_idx < total_len:
				mix[dst_idx] += val * gain

	# Apply SFX bus soft-clipping limiter model (matches AudioEffectLimiter ceiling -1.0 dB).
	var ceiling: float = db_to_linear(limiter_ceiling_db)
	var thresh: float = db_to_linear(limiter_ceiling_db - 1.5)
	var headroom: float = maxf(ceiling - thresh, 0.001)
	for i: int in range(total_len):
		var x: float = mix[i]
		var ax: float = absf(x)
		if ax > thresh:
			var excess: float = (ax - thresh) / headroom
			var limited: float = thresh + headroom * tanh(excess)
			mix[i] = signf(x) * minf(limited, ceiling)
	return mix


## Measures peak, RMS, duration, clipped sample count (>= 0.999), and average zero-crossing rate.
static func measure_stats(samples: PackedFloat32Array, sample_rate: int = SAMPLE_RATE) -> Dictionary:
	var n: int = samples.size()
	if n == 0:
		return {
			"samples": 0,
			"duration_s": 0.0,
			"peak_linear": 0.0,
			"peak_dbfs": -96.0,
			"rms_dbfs": -96.0,
			"clipped_samples": 0,
			"zero_crossing_hz": 0.0,
		}
	var peak: float = 0.0
	var sum_sq: float = 0.0
	var clipped: int = 0
	var crossings: int = 0
	var prev: float = samples[0]
	for i: int in range(n):
		var v: float = samples[i]
		var av: float = absf(v)
		if av > peak:
			peak = av
		if av >= 0.999:
			clipped += 1
		sum_sq += v * v
		if (v >= 0.0 and prev < 0.0) or (v < 0.0 and prev >= 0.0):
			crossings += 1
		prev = v
	var rms: float = sqrt(sum_sq / float(n))
	var duration_s: float = float(n) / float(sample_rate)
	return {
		"samples": n,
		"duration_s": duration_s,
		"peak_linear": peak,
		"peak_dbfs": linear_to_db(maxf(peak, 0.00001)),
		"rms_dbfs": linear_to_db(maxf(rms, 0.00001)),
		"clipped_samples": clipped,
		"zero_crossing_hz": (float(crossings) * 0.5) / maxf(duration_s, 0.001),
	}


# ---------------------------------------------------------------------------
# Sound Recipes (5-Layer DOOM Eternal / ULTRAKILL Synthesis)
# ---------------------------------------------------------------------------

## 1. PISTOL: Tight, heavy-caliber comic hand-cannon (280 ms).
## Crisp metallic snap + weighty 195->46 Hz chest punch + saturated mid bark + slide ring.
static func _synth_pistol(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var duration_s: float = 0.28
	var n: int = int(roundf(duration_s * float(SAMPLE_RATE)))
	var dry := PackedFloat32Array()
	dry.resize(n)

	var sub_phase: float = 0.0
	var lp_hi: float = 0.0
	var bp_low: float = 0.0
	var bp_band: float = 0.0
	var chest_low: float = 0.0
	var chest_band: float = 0.0
	var mech_low: float = 0.0
	var mech_band: float = 0.0

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var f_mid: float = _svf_f(980.0)
	var f_chest: float = _svf_f(410.0)
	var f_mech: float = _svf_f(2250.0)
	var alpha_hp: float = _one_pole_alpha(2500.0)

	for i: int in range(n):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)

		# Layer 1: Razor high-pass transient crack + 3.1 kHz pin impulse (0..8 ms).
		lp_hi += alpha_hp * (white - lp_hi)
		var hp_noise: float = white - lp_hi
		var transient_env: float = exp(-t / 0.0038)
		var pin_ping: float = sin(TAU * 3120.0 * t) * exp(-t / 0.0045)
		var layer_transient: float = (hp_noise * 0.92 + pin_ping * 0.42) * transient_env

		# Layer 2: Heavy-caliber sub/LFE pitch sweep (195 Hz -> 46 Hz).
		var sub_freq: float = 46.0 + 149.0 * exp(-t / 0.015)
		sub_phase += TAU * sub_freq * inv_sr
		var sub_env: float = exp(-t / 0.036)
		var sub_wave: float = sin(sub_phase) + 0.24 * sin(2.0 * sub_phase) + 0.09 * sin(3.0 * sub_phase)
		var layer_sub: float = tanh(sub_wave * 2.1) * sub_env * 0.88

		# Layer 3: Band-shaped saturated chamber bark (mid + chest resonance).
		var mid_high: float = white - bp_low - 0.85 * bp_band
		bp_band += f_mid * mid_high
		bp_low += f_mid * bp_band

		var ch_high: float = white - chest_low - 0.55 * chest_band
		chest_band += f_chest * ch_high
		chest_low += f_chest * chest_band

		var body_env: float = exp(-t / 0.044)
		var body_raw: float = bp_band * 1.35 + chest_band * 1.15
		var layer_body: float = _asym_clip(body_raw * body_env, 2.6, 0.12) * 0.86

		# Layer 4: Metallic hand-cannon ring + crisp slide clack at 26 ms.
		var ring_env: float = exp(-t / 0.052) * minf(t / 0.002, 1.0)
		var ring: float = (
			sin(TAU * 1480.0 * t) * 0.50
			+ sin(TAU * 2410.0 * t) * 0.34
			+ sin(TAU * 3890.0 * t) * 0.16
		) * ring_env * 0.20

		var slide_clack: float = 0.0
		var ts: float = t - 0.026
		if ts >= 0.0 and ts < 0.035:
			var mh: float = white - mech_low - 0.65 * mech_band
			mech_band += f_mech * mh
			mech_low += f_mech * mech_band
			slide_clack = (mech_band * 0.85 + sin(TAU * 2680.0 * ts) * 0.35) * exp(-ts / 0.0065) * 0.42

		dry[i] = _asym_clip(layer_transient * 0.85 + layer_sub + layer_body + ring + slide_clack, 1.65, 0.06)

	# Layer 5: Tight wasteland slap-echo tail.
	return _add_wasteland_tail(
		dry,
		PackedFloat32Array([0.017, 0.036, 0.063, 0.094]),
		PackedFloat32Array([0.24, 0.16, 0.10, 0.05]),
		1250.0,
	)


## 2. ASSAULT RIFLE: Tight, aggressive staccato industrial bark built for 10 shots/s (220 ms).
## Ultra-fast transient + tight 155->58 Hz kick + crunchy mid bark + 22 ms reciprocating bolt clack.
static func _synth_rifle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var duration_s: float = 0.22
	var n: int = int(roundf(duration_s * float(SAMPLE_RATE)))
	var dry := PackedFloat32Array()
	dry.resize(n)

	var sub_phase: float = 0.0
	var lp_hi: float = 0.0
	var bp_low: float = 0.0
	var bp_band: float = 0.0
	var bark_low: float = 0.0
	var bark_band: float = 0.0
	var bolt_low: float = 0.0
	var bolt_band: float = 0.0

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var f_mid: float = _svf_f(1420.0)
	var f_bark: float = _svf_f(560.0)
	var f_bolt: float = _svf_f(2850.0)
	var alpha_hp: float = _one_pole_alpha(3200.0)

	for i: int in range(n):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)

		# Layer 1: Razor-short crack (0..4 ms) so 10/s rapid fire stays super articulate.
		lp_hi += alpha_hp * (white - lp_hi)
		var hp_noise: float = white - lp_hi
		var transient_env: float = exp(-t / 0.0028)
		var snap_tone: float = sin(TAU * 3650.0 * t) * exp(-t / 0.0032)
		var layer_transient: float = (hp_noise * 0.98 + snap_tone * 0.45) * transient_env

		# Layer 2: Fast, punchy low-end kick (155->58 Hz) with short decay to avoid 10 Hz low-end mud.
		var sub_freq: float = 58.0 + 97.0 * exp(-t / 0.0095)
		sub_phase += TAU * sub_freq * inv_sr
		var sub_env: float = exp(-t / 0.022)
		var sub_wave: float = sin(sub_phase) + 0.28 * sin(2.0 * sub_phase)
		var layer_sub: float = tanh(sub_wave * 2.2) * sub_env * 0.72

		# Layer 3: Aggressive industrial mid-bark (1420 Hz + 560 Hz chamber punch).
		var mid_high: float = white - bp_low - 0.95 * bp_band
		bp_band += f_mid * mid_high
		bp_low += f_mid * bp_band

		var bk_high: float = white - bark_low - 0.65 * bark_band
		bark_band += f_bark * bk_high
		bark_low += f_bark * bark_band

		var body_env: float = exp(-t / 0.030)
		var layer_body: float = _asym_clip((bp_band * 1.45 + bark_band * 1.05) * body_env, 3.1, 0.14) * 0.85

		# Layer 4: Mechanical reciprocating bolt clack at 22 ms.
		var layer_bolt: float = 0.0
		var tb: float = t - 0.022
		if tb >= 0.0 and tb < 0.032:
			var bh: float = white - bolt_low - 0.55 * bolt_band
			bolt_band += f_bolt * bh
			bolt_low += f_bolt * bolt_band
			var metal: float = sin(TAU * 1840.0 * tb) * 0.55 + sin(TAU * 3190.0 * tb) * 0.45
			layer_bolt = (bolt_band * 0.90 + metal * 0.42) * exp(-tb / 0.0055) * 0.52

		dry[i] = _asym_clip(layer_transient * 0.92 + layer_sub + layer_body + layer_bolt, 1.75, 0.08)

	# Layer 5: Crisp, short high-passed tail so consecutive full-auto shots stay distinct.
	var wet: PackedFloat32Array = _add_wasteland_tail(
		dry,
		PackedFloat32Array([0.015, 0.033, 0.056]),
		PackedFloat32Array([0.20, 0.12, 0.06]),
		1650.0,
	)
	_apply_gentle_highpass(wet, 45.0)
	return wet


## 3. VOLLEY GUN: Earth-shaking comic scatter cannon + heavy 2-step breech rack (520 ms).
## 8-pellet micro-staggered blast + massive 155->32 Hz LFE boom + thick roar + 195/295 ms rack.
static func _synth_volley(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var duration_s: float = 0.52
	var n: int = int(roundf(duration_s * float(SAMPLE_RATE)))
	var dry := PackedFloat32Array()
	dry.resize(n)

	var sub_phase: float = 0.0
	var rumble_phase: float = 0.0
	var lp_hi: float = 0.0
	var roar_low: float = 0.0
	var roar_band: float = 0.0
	var mid_low: float = 0.0
	var mid_band: float = 0.0
	var rack_low: float = 0.0
	var rack_band: float = 0.0

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var f_roar: float = _svf_f(320.0)
	var f_rack: float = _svf_f(1750.0)
	var alpha_hp: float = _one_pole_alpha(2100.0)
	# 8 micro-staggered pellet detonation offsets across 0..16 ms.
	var pellet_times: PackedFloat32Array = PackedFloat32Array([
		0.0000, 0.0014, 0.0031, 0.0050, 0.0074, 0.0098, 0.0126, 0.0155,
	])

	for i: int in range(n):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)

		# Layer 1: Massive initial detonation + 8-pellet scatter crackle grains.
		lp_hi += alpha_hp * (white - lp_hi)
		var hp_noise: float = white - lp_hi
		var main_crack: float = (white * 0.65 + hp_noise * 0.75) * exp(-t / 0.0075)
		var pellet_burst: float = 0.0
		if t < 0.026:
			for pt: float in pellet_times:
				var dt: float = t - pt
				if dt >= 0.0 and dt < 0.007:
					pellet_burst += hp_noise * exp(-dt / 0.0016) * 0.22
		var layer_transient: float = main_crack + pellet_burst

		# Layer 2: Huge deep sub-bass cannon drop (155->32 Hz) + sub rumble (58->28 Hz).
		var sub_freq: float = 32.0 + 123.0 * exp(-t / 0.036)
		sub_phase += TAU * sub_freq * inv_sr
		var sub_env: float = exp(-t / 0.095)
		var sub_wave: float = sin(sub_phase) + 0.30 * sin(2.0 * sub_phase) + 0.14 * sin(3.0 * sub_phase)

		var rumble_freq: float = 28.0 + 30.0 * exp(-t / 0.070)
		rumble_phase += TAU * rumble_freq * inv_sr
		var rumble_wave: float = sin(rumble_phase) * exp(-t / 0.135)
		var layer_sub: float = tanh((sub_wave * sub_env + rumble_wave * 0.45) * 2.4) * 1.15

		# Layer 3: Sweeping thick scatter roar (2.6 kHz -> 340 Hz LPF + 320 Hz growl).
		var sweep_cutoff: float = 340.0 + 2260.0 * exp(-t / 0.055)
		var f_sweep: float = _svf_f(sweep_cutoff)
		var mh: float = white - mid_low - 0.80 * mid_band
		mid_band += f_sweep * mh
		mid_low += f_sweep * mid_band

		var rh: float = white - roar_low - 0.70 * roar_band
		roar_band += f_roar * rh
		roar_low += f_roar * roar_band

		var body_env: float = exp(-t / 0.088)
		var layer_body: float = _asym_clip((mid_low * 1.25 + roar_band * 1.15) * body_env, 2.9, 0.15) * 0.95

		# Layer 4: Chunky mechanical breech vent + 2-stage pump/breech rack (195 ms pull, 295 ms lock).
		var layer_rack: float = 0.0
		if t >= 0.155 and t < 0.380:
			var rkh: float = white - rack_low - 0.60 * rack_band
			rack_band += f_rack * rkh
			rack_low += f_rack * rack_band

			# Brief pressurized barrel vent hiss (165..220 ms).
			var tv: float = t - 0.165
			if tv >= 0.0 and tv < 0.065:
				layer_rack += hp_noise * exp(-tv / 0.022) * minf(tv / 0.005, 1.0) * 0.16

			# Breech pull clunk (195 ms).
			var t1: float = t - 0.195
			if t1 >= 0.0 and t1 < 0.070:
				var thump1: float = sin(TAU * (85.0 + 130.0 * exp(-t1 / 0.012)) * t1) * exp(-t1 / 0.018)
				var metal1: float = (sin(TAU * 1380.0 * t1) * 0.5 + sin(TAU * 2440.0 * t1) * 0.5) * exp(-t1 / 0.014)
				layer_rack += (thump1 * 0.34 + metal1 * 0.24 + rack_band * 0.55 * exp(-t1 / 0.012)) * 0.65

			# Breech slam lock (295 ms).
			var t2: float = t - 0.295
			if t2 >= 0.0 and t2 < 0.080:
				var thump2: float = sin(TAU * (98.0 + 175.0 * exp(-t2 / 0.010)) * t2) * exp(-t2 / 0.016)
				var metal2: float = (sin(TAU * 1740.0 * t2) * 0.55 + sin(TAU * 3140.0 * t2) * 0.45) * exp(-t2 / 0.016)
				layer_rack += (thump2 * 0.40 + metal2 * 0.32 + rack_band * 0.65 * exp(-t2 / 0.010)) * 0.72

		dry[i] = _asym_clip(layer_transient * 0.90 + layer_sub + layer_body + layer_rack, 1.85, 0.08)

	# Layer 5: Broad wasteland canyon bloom decaying cleanly by 520 ms.
	return _add_wasteland_tail(
		dry,
		PackedFloat32Array([0.024, 0.053, 0.092, 0.145, 0.210]),
		PackedFloat32Array([0.30, 0.22, 0.15, 0.09, 0.04]),
		920.0,
	)


## 4. MODE SWITCH: Tactile 3-stage mechanical barrel transform (240 ms).
## Detent click (0 ms) -> rising electro-mech rail slide (24..155 ms) -> steel lock clunk (155 ms).
static func _synth_mode_switch(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var duration_s: float = 0.24
	var n: int = int(roundf(duration_s * float(SAMPLE_RATE)))
	var out := PackedFloat32Array()
	out.resize(n)

	var rail_phase: float = 0.0
	var slide_low: float = 0.0
	var slide_band: float = 0.0
	var lock_low: float = 0.0
	var lock_band: float = 0.0
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var f_lock: float = _svf_f(2300.0)

	for i: int in range(n):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)
		var sample: float = 0.0

		# Stage 1: Crisp metallic detent release click (0..32 ms).
		if t < 0.036:
			var click_env: float = exp(-t / 0.0065)
			var detent: float = (
				sin(TAU * 1950.0 * t) * 0.46
				+ sin(TAU * 3420.0 * t) * 0.34
				+ sin(TAU * 5120.0 * t) * 0.20
				+ white * 0.35 * exp(-t / 0.0022)
			)
			sample += detent * click_env * 0.62

		# Stage 2: Rising barrel-morph mechanical rail slide (22..158 ms).
		if t >= 0.022 and t < 0.162:
			var u: float = (t - 0.022) / 0.140
			var glide_env: float = sin(PI * clampf(u, 0.0, 1.0)) * 0.85
			var rail_freq: float = lerpf(240.0, 740.0, u * u)
			rail_phase += TAU * rail_freq * inv_sr
			var servo: float = (sin(rail_phase) * 0.62 + sin(2.0 * rail_phase) * 0.28 + sin(3.0 * rail_phase) * 0.10)
			# Filtered sliding-steel friction sweeping 950 Hz -> 2400 Hz.
			var f_slide: float = _svf_f(lerpf(950.0, 2400.0, u))
			var sh: float = white - slide_low - 0.50 * slide_band
			slide_band += f_slide * sh
			slide_low += f_slide * slide_band
			sample += (servo * 0.40 + slide_band * 0.42) * glide_env

		# Stage 3: Heavy steel magnetic lock-in clunk (152..236 ms).
		var tl: float = t - 0.152
		if tl >= 0.0:
			var lh: float = white - lock_low - 0.55 * lock_band
			lock_band += f_lock * lh
			lock_low += f_lock * lock_band
			var thump_freq: float = 72.0 + 115.0 * exp(-tl / 0.010)
			var thump: float = sin(TAU * thump_freq * tl) * exp(-tl / 0.019)
			var latch: float = (
				sin(TAU * 1620.0 * tl) * 0.45
				+ sin(TAU * 2840.0 * tl) * 0.35
				+ sin(TAU * 4210.0 * tl) * 0.20
			) * exp(-tl / 0.018)
			var snap: float = lock_band * exp(-tl / 0.0075)
			sample += (thump * 0.78 + latch * 0.58 + snap * 0.48)

		out[i] = _asym_clip(sample, 1.5, 0.05)

	return out


# ---------------------------------------------------------------------------
# DSP Primitives
# ---------------------------------------------------------------------------

static func _svf_f(cutoff_hz: float) -> float:
	return clampf(2.0 * sin(PI * cutoff_hz / float(SAMPLE_RATE)), 0.001, 0.85)


static func _one_pole_alpha(cutoff_hz: float) -> float:
	var dt: float = 1.0 / float(SAMPLE_RATE)
	var rc: float = 1.0 / maxf(TAU * cutoff_hz, 0.001)
	return clampf(dt / (rc + dt), 0.0001, 0.999)


static func _asym_clip(x: float, drive: float, bias: float) -> float:
	return tanh(drive * (x + bias)) - tanh(drive * bias)


static func _add_wasteland_tail(
	dry: PackedFloat32Array,
	tap_delays_s: PackedFloat32Array,
	tap_gains: PackedFloat32Array,
	lpf_hz: float,
) -> PackedFloat32Array:
	var n: int = dry.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var alpha: float = _one_pole_alpha(lpf_hz)
	var lp_state: float = 0.0
	var tap_offsets := PackedInt32Array()
	for d: float in tap_delays_s:
		tap_offsets.append(int(roundf(d * float(SAMPLE_RATE))))

	for i: int in range(n):
		var refl: float = 0.0
		for k: int in range(tap_offsets.size()):
			var idx: int = i - tap_offsets[k]
			if idx >= 0:
				refl += dry[idx] * tap_gains[k]
		lp_state += alpha * (refl - lp_state)
		out[i] = dry[i] + lp_state
	return out


static func _apply_dc_block(samples: PackedFloat32Array) -> void:
	var prev_x: float = 0.0
	var prev_y: float = 0.0
	for i: int in range(samples.size()):
		var x: float = samples[i]
		var y: float = x - prev_x + 0.995 * prev_y
		prev_x = x
		prev_y = y
		samples[i] = y


static func _apply_gentle_highpass(samples: PackedFloat32Array, cutoff_hz: float) -> void:
	var alpha: float = _one_pole_alpha(cutoff_hz)
	var lp: float = 0.0
	for i: int in range(samples.size()):
		var x: float = samples[i]
		lp += alpha * (x - lp)
		samples[i] = x - lp


static func _apply_click_free_edges(samples: PackedFloat32Array, fade_in_s: float, fade_out_s: float) -> void:
	var n: int = samples.size()
	var in_n: int = mini(n, int(roundf(fade_in_s * float(SAMPLE_RATE))))
	for i: int in range(in_n):
		var t: float = float(i) / float(maxi(in_n, 1))
		samples[i] *= t
	var out_n: int = mini(n, int(roundf(fade_out_s * float(SAMPLE_RATE))))
	for i: int in range(out_n):
		var t: float = float(i) / float(maxi(out_n, 1))
		var idx: int = n - 1 - i
		samples[idx] *= t * t


static func _normalize_peak_db(samples: PackedFloat32Array, target_dbfs: float) -> void:
	var peak: float = 0.0
	for v: float in samples:
		peak = maxf(peak, absf(v))
	if peak <= 0.00001:
		return
	var target_lin: float = db_to_linear(target_dbfs)
	var scale: float = target_lin / peak
	for i: int in range(samples.size()):
		samples[i] = clampf(samples[i] * scale, -0.999, 0.999)
