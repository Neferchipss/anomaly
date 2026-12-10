extends "res://systems/bad_ideas/look_effect.gd"
## Pinata Dead: killed enemies burst into scrap chips. Visual only: no drops, no pickups.

const CHIP_COLORS: Array[Color] = [
	Color(0.85, 0.35, 0.12), Color(0.9, 0.78, 0.2), Color(0.55, 0.58, 0.6), Color(0.75, 0.2, 0.25),
]


func _burst(origin: Vector3, _by_weakpoint: bool) -> void:
	var share: int = maxi(1, Tune.data.bad_idea_pinata_chips / CHIP_COLORS.size())
	for color: Color in CHIP_COLORS:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.5, 0.2, 0.35)
		_spawn_particles(origin, share, color, mesh, Vector2(4.0, 10.0), 16.0, Vector2(0.15, 0.35))
