extends Node3D
## Proof scene (#413): a Brute frozen mid-sweep with its `BruteAudio` controller node, and a panel
## that prints the Brute's scene tree with every audio player's live state.

const BruteScene := preload("res://enemies/brute/brute.tscn")


func _ready() -> void:
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	brute.set("apply_gravity", false)
	add_child(brute)
	await get_tree().process_frame
	brute.call(&"get_visual").call(&"set_spinup", 1.0)
	brute.emit_signal(&"gatling_sweep_started", 1.6)
	brute.call(&"get_visual").call(&"set_firing", true, 0.35)
	await get_tree().process_frame
	_add_panel(brute)


func _add_panel(brute: Node) -> void:
	var lines: Array[String] = ["Brute (mid-sweep)"]
	for child: Node in brute.get_children():
		var tag: String = "   <-- controller node" if child.name == &"BruteAudio" else ""
		lines.append("  +- %s (%s)%s" % [child.name, child.get_class(), tag])
		if child.name == &"BruteAudio":
			for player: Node in child.get_children():
				var p := player as AudioStreamPlayer3D
				var state: String = "PLAYING" if p.playing else "idle"
				lines.append("       +- %s: %s, %.1f dB, %.2f s" % [p.name, state, p.volume_db, p.stream.get_length()])
	var label := Label.new()
	label.text = "\n".join(lines)
	label.add_theme_font_size_override(&"font_size", 20)
	label.add_theme_color_override(&"font_color", Color.WHITE)
	var box := PanelContainer.new()
	box.position = Vector2(20.0, 20.0)
	box.add_child(label)
	var layer := CanvasLayer.new()
	layer.add_child(box)
	add_child(layer)
