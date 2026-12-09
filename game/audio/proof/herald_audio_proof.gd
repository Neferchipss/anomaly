extends Node3D
## Proof scene (#474): a Herald mid blast tell with its `HeraldAudio` controller node, and a panel
## that prints the Herald's scene tree with every audio player's live state.

const HeraldScene := preload("res://enemies/herald/herald.tscn")


func _ready() -> void:
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", false)
	herald.set("apply_gravity", false)
	add_child(herald)
	await get_tree().process_frame
	herald.emit_signal(&"blast_tell_started", 0.7)
	await get_tree().process_frame
	_add_panel(herald)


func _add_panel(herald: Node) -> void:
	var lines: Array[String] = ["Herald (blast tell)"]
	for child: Node in herald.get_children():
		var tag: String = "   <-- controller node" if child.name == &"HeraldAudio" else ""
		lines.append("  +- %s (%s)%s" % [child.name, child.get_class(), tag])
		if child.name == &"HeraldAudio":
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
