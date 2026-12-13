extends AudioStreamPlayer3D
## The Pouncer's own crouch cue: the recorded whistle take (#874), pitched to last exactly as long as the
## tell. `JackalPouncerAudio` mutes this node in every level and plays its own voices; this one is what a
## scene without it hears. The parry cue is the fixed chime file, which the Pouncer asks for 0.15 s before
## predicted contact, so the parry is timed by that, not by the whistle.

const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const WHISTLE_ID := &"sfx_enemy_pouncer_whistle"
const CHIME: AudioStreamWAV = preload("res://audio/sfx/jackal_pouncer/chime.res")


func play_rising(duration_s: float) -> void:
	var takes: Array = TakesScript.load_takes(WHISTLE_ID)
	if takes.is_empty() or duration_s <= 0.0:
		return
	stream = takes[0]
	pitch_scale = stream.get_length() / duration_s
	play()


## Short "thwip" plus a bell-like chime, ~0.2 s: the parry cue.
func play_chime() -> void:
	stream = CHIME
	pitch_scale = 1.0
	play()
