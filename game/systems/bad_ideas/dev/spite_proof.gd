extends Node3D
## Proof for #1071 only: the HUD health panel with Paper Skin (one segment), a crate broken under
## Dead Weight (nothing dropped) and a level card with a Paper Skin badge.

const BreakableScript := preload("res://systems/breakable/breakable.gd")
const RowScript := preload("res://ui/menu/level_row_button.gd")


func _ready() -> void:
	BadIdeas.debug_override = true
	BadIdeas.autosave = false
	BadIdeas.set_level(&"level_1")
	BadIdeas.set_active(&"dead_weight", true)
	var floor_body := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_body.mesh = plane
	add_child(floor_body)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	add_child(light)
	var crate: StaticBody3D = BreakableScript.new()
	crate.set(&"use_kit_art", false)
	crate.position = Vector3(0, 0.5, 0)
	add_child(crate)
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel: Control = (load("res://ui/hud/health_panel.tscn") as PackedScene).instantiate()
	layer.add_child(panel)
	panel.position = Vector2(30, 560)
	panel.call(&"set_health", 25.0, 25.0)
	var card := Label.new()
	var data: Dictionary = {"salvage": 7, "remnants": 3, "secrets": 1, "marks": {"remnants": true}, "mark_done": true, "badges": [&"paper_skin"]}
	card.text = "LEVEL 1  " + RowScript.format_card(data)
	card.position = Vector2(30, 30)
	card.add_theme_font_size_override("font_size", 22)
	layer.add_child(card)
	var note := Label.new()
	note.text = "Dead Weight on: waiting"
	note.position = Vector2(30, 90)
	note.add_theme_font_size_override("font_size", 22)
	layer.add_child(note)
	await get_tree().physics_frame
	crate.call(&"apply_damage", 50.0, null)
	for i: int in 5:
		await get_tree().physics_frame
	var drops := 0
	for child: Node in get_children():
		if child is Area3D:
			drops += 1
	note.text = "Dead Weight on: crate broke, pickups dropped: %d" % drops


func _exit_tree() -> void:
	BadIdeas.debug_override = false
	BadIdeas.autosave = true
	BadIdeas.set_active(&"dead_weight", false)
