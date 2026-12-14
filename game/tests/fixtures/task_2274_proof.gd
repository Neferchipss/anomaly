extends Node3D
## #2274 proof: the arena with its entrance door shut, as during the fight, and a player-sized green body
## where the West Tower hook's long pull comes to rest.

const REST := Vector3(1.85, 4.58, 23.57)


func _ready() -> void:
	($Bazaar/Arena/Doors/EntranceDoor as ArenaDoor).lock(true)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.2, 1.0, 0.3)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	capsule.material = paint
	body.mesh = capsule
	body.position = REST + Vector3.UP * 0.9
	add_child(body)
