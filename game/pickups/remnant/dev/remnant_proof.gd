extends Node3D
## Proof scene (#653): a stand-in player follows the active camera, so a screenshot's distance is
## the player's distance. Left: an unfound Remnant. Right: one already in the Ledger (ghost).
## Never writes the Ledger save.

const REMNANT := preload("res://pickups/remnant/remnant_pickup.tscn")

var _body: CharacterBody3D
var _label: Label


func _ready() -> void:
	Ledger.autosave = false
	Ledger.reset()
	Ledger.report_remnant(&"level_1", &"l1_boot")
	_place(&"l1_ration_tag", Vector3.ZERO)
	_place(&"l1_boot", Vector3(1.8, 0, 0))

	_body = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	_body.add_child(shape)
	var unlocks := Node.new()
	unlocks.name = "ToolUnlocks"
	_body.add_child(unlocks)
	_body.add_to_group(&"player")
	_body.position = Vector3(0, 0, 30)
	add_child(_body)

	var layer := CanvasLayer.new()
	_label = Label.new()
	_label.position = Vector2(32, 24)
	_label.add_theme_font_size_override(&"font_size", 30)
	layer.add_child(_label)
	add_child(layer)


func _physics_process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	# The screenshot rig's camera sits at the origin until its first shot: don't walk in there.
	if camera == null or camera.global_position.is_zero_approx():
		return
	_body.global_position = Vector3(camera.global_position.x, 0.0, camera.global_position.z)
	_label.text = "Distance to the tag: %.1f m    Ledger, level 1 Remnants: %d / 5" % [
		_body.global_position.length(), Ledger.get_level(&"level_1")["remnants"]]


func _place(remnant_id: StringName, at: Vector3) -> void:
	var pickup: Node3D = REMNANT.instantiate()
	pickup.set(&"level_id", &"level_1")
	pickup.set(&"remnant_id", remnant_id)
	pickup.position = at
	add_child(pickup)
