extends Node3D
## Proof (#1003): the rigged Herald in the Level 4 Checkpoint Rampart, one visual per frozen moment:
## idle, two walk frames, cable cast, horn-blast wind-up, horn slam. Player-height camera from the rig.

const RampartScene := preload("res://levels/level4/l4_a1_checkpoint_rampart.tscn")
const VisualScript := preload("res://enemies/herald/herald_visual.gd")
const STEP := 1.0 / 60.0
const ROW_Z := 6.5
const SPACING_M := 2.5


func _ready() -> void:
	var rampart: Node = RampartScene.instantiate()
	add_child(rampart)
	for n: String in ["Player", "HUD"]:
		var node: Node = rampart.get_node_or_null(n)
		if node != null:
			rampart.remove_child(node)
			node.free()
	var labels: Array[String] = ["IDLE", "WALK", "WALK", "CABLE CAST", "BLAST TELL 0.7 s", "HORN SLAM"]
	for i: int in labels.size():
		var visual: HeraldVisual = VisualScript.new()
		add_child(visual)
		visual.position = Vector3((i - (labels.size() - 1) * 0.5) * SPACING_M, 0.0, ROW_Z)
		visual.rotation.y = PI - 0.45 # three-quarter, facing the camera
		_pose(visual, i)
		var tag := Label3D.new()
		tag.text = labels[i]
		tag.font_size = 56
		tag.outline_size = 16
		tag.pixel_size = 0.004
		tag.no_depth_test = true
		tag.billboard =BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = visual.position + Vector3(0.0, 4.2, 0.0)
		add_child(tag)


func _advance(visual: HeraldVisual, seconds: float, moving: float = 0.0) -> void:
	for i: int in int(round(seconds / STEP)):
		visual.update_pose(STEP, moving)


func _pose(visual: HeraldVisual, i: int) -> void:
	_advance(visual, 0.4)
	match i:
		1:
			_advance(visual, 0.9, 1.0)
		2:
			_advance(visual, 1.15, 1.0)
		3:
			visual.play_cast()
			_advance(visual, 0.3)
		4:
			visual.set_blast_lean(true)
			visual.set_blast_progress(1.0)
			_advance(visual, 0.3)
		5:
			visual.set_blast_lean(true)
			visual.set_blast_progress(1.0)
			_advance(visual, 0.3)
			visual.set_blast_lean(false)
			visual.play_blast()
			_advance(visual, 0.2)
