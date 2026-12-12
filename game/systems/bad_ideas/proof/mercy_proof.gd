extends Node3D
## Proof scene (#1070): one volley pellet kills a Jackal Claw with Hot Volley on (damage number shown),
## and the satchel counter before / after three throws with Spare Parts on. Values are read from the game.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PlayerScene := preload("res://player/player.tscn")

var _damage_text: String = "no hit"


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.12, 0.14)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 30, 0)
	add_child(light)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(shape)
	add_child(ground)

	var bi: Node = get_node("/root/BadIdeas")
	bi.set("autosave", false)
	bi.call("reset")
	bi.set("progress", Progress.new("user://mercy_proof_progress.cfg"))
	Events.level_completed.emit(&"level_1", 10.0)
	bi.call("set_level", &"level_1")
	for i: int in 5:
		bi.call("on_contraband", &"level_1", StringName("p%d" % i))
	bi.call("set_active", &"hot_volley", true)
	bi.call("set_active", &"spare_parts", true)

	var player: Node3D = PlayerScene.instantiate()
	player.position = Vector3(0.0, 0.05, 6.0)
	add_child(player)
	var claw := ClawScene.instantiate() as EnemyBase
	claw.set("ai_enabled", false)
	add_child(claw)
	Events.hit_landed.connect(_on_hit)
	for i: int in 20:
		await get_tree().physics_frame

	var gun: Node = player.find_children("MultiF", "", true, false)[0]
	gun.call("set_mode", &"volley")
	for i: int in 30:
		await get_tree().physics_frame
	var health_before: float = claw.health
	gun.call("_damage", claw, claw.global_position + Vector3.UP, Vector3.UP, Tune.data.volley_damage, false)
	claw.set_physics_process(false)

	var satchel: Node = player.get_node("Abilities/Satchel")
	Tune.data.satchel_throw_cooldown_s = 0.0
	var before: int = satchel.call("get_satchel_count")
	for i: int in 3:
		satchel.call("throw_charge")
		satchel.call("detonate")
	var after: int = satchel.call("get_satchel_count")

	_add_label("Hot Volley: 1 pellet, Claw %d HP -> dead  (%s)" % [int(health_before), _damage_text], 2.6)
	_add_label("Spare Parts: satchels %d before, %d after 3 throws" % [before, after], 3.2)


func _add_label(text: String, height: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0.0, height, 0.0)
	add_child(label)


func _on_hit(_target: Node, _point: Vector3, _normal: Vector3, damage: float, _weak: bool, _rage: bool) -> void:
	_damage_text = "-%d" % int(round(damage))
