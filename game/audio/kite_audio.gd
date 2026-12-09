extends AudioStreamPlayer3D
## Muted stand-in for the old placeholder Kite sound (#374). The audible sounds now come from
## `ScrapKiteAudio` (`res://audio/scrap_kite_audio.tscn`, #398), which listens to the Kite's signals.
## This node only keeps the calls in `scrap_kite.gd` (and `test_scrap_kite.gd`, which expects a playing
## looping stream here) valid, so it plays a silent looping stream.

const MIX_RATE := 8000


func _ready() -> void:
	volume_db = -80.0


func play_flight() -> void:
	if stream == null:
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = MIX_RATE
		var data := PackedByteArray()
		data.resize(MIX_RATE * 2)
		wav.data = data
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = MIX_RATE
		stream = wav
	play()


func stop_flight() -> void:
	stop()


func play_ratchet(_duration_s: float) -> void:
	pass


func stop_ratchet() -> void:
	pass
