extends AudioStreamPlayer3D
## Silent stand-in for the old placeholder Kite sound (#374). The real sounds now come from
## `ScrapKiteAudio` (`res://audio/scrap_kite_audio.tscn`, #398), which listens to the Kite's signals;
## this node only keeps the calls in `scrap_kite.gd` valid and plays nothing.


func play_flight() -> void:
	pass


func stop_flight() -> void:
	pass


func play_ratchet(_duration_s: float) -> void:
	pass


func stop_ratchet() -> void:
	pass
