extends SceneTree
## Writes the five placeholder loops of a music theme as OGG files (#244). Needs `ffmpeg` on PATH.
## Run from the repo root, then re-import:
##   godot --headless --path game --script res://audio/music/tools/make_placeholders.gd
##   godot --headless --path game --import
## Never run it once the Suno files are in: it overwrites them.

const Synth := preload("res://audio/music/tools/metal_loop_synth.gd")

const OUT_DIR := "res://audio/music/arena_l1"
const BPM: float = 140.0
const BARS: int = 16
const OUT_RATE: int = 48000


func _init() -> void:
	var stems: Dictionary = Synth.get_placeholder_stems(BPM, BARS)
	var out_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	var temp_dir: String = OS.get_cache_dir().path_join("anomaly_music")
	DirAccess.make_dir_recursive_absolute(temp_dir)

	var wavs: Dictionary = {}
	for key: StringName in stems:
		wavs[key] = temp_dir.path_join("%s.wav" % key)
		(stems[key] as AudioStreamWAV).save_to_wav(wavs[key])

	var ok: bool = _encode([wavs[&"ambience"]], out_dir.path_join("ambience.ogg"))
	ok = _encode([wavs[&"wave_1"]], out_dir.path_join("wave1.ogg")) and ok
	ok = _encode([wavs[&"wave_2"]], out_dir.path_join("wave2.ogg")) and ok
	ok = _encode([wavs[&"wave_3"]], out_dir.path_join("wave3.ogg")) and ok
	# The Rage file is a complete mix: it replaces the wave stack while Rage runs.
	var full: Array[String] = [wavs[&"wave_1"], wavs[&"wave_2"], wavs[&"wave_3"], wavs[&"rage_peak"]]
	ok = _encode(full, out_dir.path_join("rage.ogg")) and ok
	quit(0 if ok else 1)


## Mixes `inputs`, resamples and trims to exactly `BARS` bars.
func _encode(inputs: Array, out_path: String) -> bool:
	var samples: int = int(round(float(BARS * 4) * 60.0 / BPM * float(OUT_RATE)))
	var args: PackedStringArray = ["-y", "-v", "error"]
	for path: String in inputs:
		args.append_array(["-i", path])
	var filter: String = "aresample=%d,atrim=end_sample=%d" % [OUT_RATE, samples]
	if inputs.size() > 1:
		filter = "amix=inputs=%d:normalize=0,alimiter=limit=0.95:level=false,%s" % [inputs.size(), filter]
	args.append_array(["-filter_complex", filter, "-c:a", "libvorbis", "-q:a", "4", out_path])
	var output: Array = []
	var code: int = OS.execute("ffmpeg", args, output, true)
	if code != 0:
		printerr("ffmpeg failed (%d) for %s: %s" % [code, out_path, str(output)])
		return false
	print("wrote %s (%d samples)" % [out_path, samples])
	return true
