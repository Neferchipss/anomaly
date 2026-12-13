extends RefCounted
## #1731: at least 80% of the volley gun's pellets land on a Claw's body capsule at 8 m.
## Pellet directions come from the gun's own `_scatter`, rays run against a copy of the Claw's
## `BodyCollision` capsule, aimed at its middle.

const CLAW := "res://enemies/jackal_claw/jackal_claw.tscn"
const GUN := "res://weapons/multi_f/multi_f.gd"
const PELLETS := 1000
const SEED := 1731
const DISTANCES: Array[float] = [5.0, 8.0, 10.0, 15.0]
const CHECK_AT_M := 8.0
const MIN_SHARE := 0.8

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_volley_pellets_on_a_claw() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var claw: Node = (load(CLAW) as PackedScene).instantiate()
	var collision := claw.get_node(^"BodyCollision") as CollisionShape3D
	var shape := collision.shape as CapsuleShape3D
	var centre: Vector3 = collision.position
	claw.free()

	var body := StaticBody3D.new()
	var body_shape := CollisionShape3D.new()
	body_shape.shape = shape
	body.add_child(body_shape)
	tree.root.add_child(body)
	var gun: Node = (load(GUN) as GDScript).new()

	for distance: float in DISTANCES:
		body.global_position = centre + Vector3(0.0, 0.0, -distance)
		await tree.physics_frame
		await tree.physics_frame
		var share: float = _share_on_body(gun, body, centre)
		print("volley %.1f deg: %.1f%% of %d pellets on a Claw at %d m" % [
			Tune.data.volley_spread_deg, share * 100.0, PELLETS, int(distance)])
		if distance == CHECK_AT_M and share < MIN_SHARE:
			fail("%.1f%% of pellets hit a Claw at %d m, expected at least %d%%" % [
				share * 100.0, int(distance), int(MIN_SHARE * 100.0)])

	gun.free()
	tree.root.remove_child(body)
	body.free()


func _share_on_body(gun: Node, body: StaticBody3D, origin: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	var aim: Basis = Basis.looking_at(body.global_position - origin)
	var on_body: int = 0
	seed(SEED)
	for i: int in PELLETS:
		var direction: Vector3 = gun.call("_scatter", aim, Tune.data.volley_spread_deg)
		var query := PhysicsRayQueryParameters3D.create(
			origin, origin + direction * Tune.data.weapon_range_m)
		if space.intersect_ray(query).get("collider") == body:
			on_body += 1
	randomize()
	return float(on_body) / PELLETS
