extends RefCounted
## Headless tests for #723: landing dust puffs (none under 0.15 s of air, puffs at the event position, pool cap 16).

const DUST_SCENE := preload("res://vfx/landing/landing_dust.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _mount() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var dust: Node3D = DUST_SCENE.instantiate() as Node3D
	tree.root.add_child(dust)
	return dust


func _unmount(dust: Node3D) -> void:
	dust.get_parent().remove_child(dust)
	dust.free()


func _top(dust: Node3D) -> float:
	var top: float = 0.0
	for p: Vector3 in dust.call(&"live_puff_positions"):
		top = maxf(top, p.y)
	return top


func test_short_hop_spawns_nothing() -> void:
	var dust := _mount()
	Events.player_landed.emit(&"jump", Vector3(3, 0, 4), 0.1)
	if int(dust.call(&"live_puff_count")) != 0:
		fail("a 0.1 s landing must spawn nothing, got %d" % int(dust.call(&"live_puff_count")))
	_unmount(dust)


func test_landing_spawns_puffs_at_the_event_position() -> void:
	var dust := _mount()
	var at := Vector3(3, 1, 4)
	Events.player_landed.emit(&"jump", at, 0.8)
	var n: int = int(dust.call(&"live_puff_count"))
	if n < 6 or n > 10:
		fail("a 0.8 s landing should spawn 6 to 10 puffs, got %d" % n)
	var positions: PackedVector3Array = dust.call(&"live_puff_positions")
	for p: Vector3 in positions:
		if Vector2(p.x - at.x, p.z - at.z).length() > 2.5 or p.y < at.y - 0.01:
			fail("puff at %s is not around the landing point %s" % [p, at])
			break
	_unmount(dust)


func test_blast_puff_is_taller_than_a_jump_puff() -> void:
	var dust := _mount()
	Events.player_landed.emit(&"jump", Vector3.ZERO, 0.8)
	var jump_top: float = _top(dust)
	_unmount(dust)
	dust = _mount()
	Events.player_landed.emit(&"blast", Vector3.ZERO, 0.8)
	var blast_top: float = _top(dust)
	if blast_top <= jump_top:
		fail("blast puff (%.2f) must be taller than jump puff (%.2f)" % [blast_top, jump_top])
	_unmount(dust)


func test_twenty_rapid_landings_never_exceed_sixteen_puffs() -> void:
	var dust := _mount()
	for i in 20:
		Events.player_landed.emit(&"blast", Vector3(i, 0, 0), 1.2)
		var n: int = int(dust.call(&"live_puff_count"))
		if n > 16:
			fail("landing %d left %d live puffs (max 16)" % [i, n])
			break
	var visible_n: int = (dust.call(&"live_puff_positions") as PackedVector3Array).size()
	if visible_n > 16:
		fail("%d visible puffs (max 16)" % visible_n)
	_unmount(dust)


func test_puffs_clear_after_half_a_second() -> void:
	var dust := _mount()
	Events.player_landed.emit(&"grapple", Vector3.ZERO, 1.0)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.create_timer(0.6).timeout
	if int(dust.call(&"live_puff_count")) != 0:
		fail("puffs must be gone within 0.4 s, %d left" % int(dust.call(&"live_puff_count")))
	_unmount(dust)
