extends Control
## #785 proof: for one cue each of the Brute, Herald and boss, the synthesized waveform (top) next to the
## baked WAV (bottom) with their max sample difference. `game/tools/shots/task-785.json`.

const CombatSynth := preload("res://audio/combat_sfx_synth.gd")
const BruteSynth := preload("res://audio/sfx/brute/brute_sfx_synth.gd")
const HeraldSynth := preload("res://audio/sfx/herald/herald_sfx_synth.gd")
const BossSynth := preload("res://audio/sfx/boss/boss_sfx_synth.gd")
const PICKS := [
	["Brute  stomp_land", BruteSynth, &"stomp_land", "res://audio/sfx/brute/stomp_land.wav"],
	["Herald  tell", HeraldSynth, &"tell", "res://audio/sfx/herald/tell.wav"],
	["Boss  slam_impact", BossSynth, &"slam_impact", "res://audio/sfx/boss/slam_impact.wav"],
]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#1c171a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.position = Vector2(30.0, 20.0)
	box.size = Vector2(1220.0, 680.0)
	add_child(box)
	for pick: Array in PICKS:
		var synth: AudioStreamWAV = pick[1].build(pick[2])
		var baked: AudioStreamWAV = AudioStreamWAV.load_from_file(pick[3])
		var a: PackedByteArray = synth.data
		var b: PackedByteArray = baked.data
		var diff: int = 0
		for i in range(0, mini(a.size(), b.size()) - 1, 2):
			diff = maxi(diff, absi(a.decode_s16(i) - b.decode_s16(i)))
		var label := Label.new()
		label.text = "%s   synthesized %d samples | baked %d samples | max sample difference %d / 32768" % [
			pick[0], a.size() / 2, b.size() / 2, diff]
		box.add_child(label)
		for s: AudioStreamWAV in [synth, baked]:
			var plot := WaveformPlot.new()
			plot.custom_minimum_size = Vector2(1200.0, 60.0)
			box.add_child(plot)
			var info: Dictionary = CombatSynth.analyze_stream(s, 240)
			plot.set_waveform(info["envelope_bins"], Color("#36f0ff") if s == synth else Color("#ffb21f"))
