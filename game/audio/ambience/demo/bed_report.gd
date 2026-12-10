extends SceneTree
## Prints every bed and layer with length and peak (#487 proof).
## Run: godot --headless --path game --script res://audio/ambience/demo/bed_report.gd

const Beds := preload("res://audio/ambience/ambience_bed_synth.gd")
const Synth := preload("res://audio/ambience/ambience_synth.gd")


func _initialize() -> void:
	for bed: StringName in [Beds.BED_OUTSKIRTS, Beds.BED_JUNKYARD, Beds.BED_DEAD_STREET]:
		print("== %s ==" % bed)
		var all: Array = [&"wind"]
		all.append_array(Beds.kinds(bed))
		for kind: StringName in all:
			var variants: Array = Beds.streams(bed, kind)
			for i: int in range(variants.size()):
				var wav: AudioStreamWAV = variants[i]
				var data: PackedFloat32Array = Synth.samples(wav)
				var top: float = 0.0
				for v: float in data:
					top = maxf(top, absf(v))
				var label: String = String(Beds.LABELS.get(bed, {}).get(kind, kind))
				print("| %s | %s #%d | %.2f s | %.1f dBFS peak |" % [bed, label, i + 1, float(data.size()) / Beds.RATE, 20.0 * log(maxf(top, 0.00001)) / log(10.0)])
	quit()
