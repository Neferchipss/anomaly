class_name BossTellLight
extends RefCounted
## The boss's parry-tell bounce light, present only while a tell runs (#1236). The boss has 8 `ParryTell`
## nodes (4 arms, 4 cables); a standing `ParryLight` on each put 8 idle lights in the hall. Their scenes set
## `enable_light = false`, and this adds the same light for the length of each tell.

const NODE_NAME := "ParryLight"


static func attach(tell: ParryTell) -> void:
	tell.tell_started.connect(func(_duration_s: float) -> void: _add(tell))
	tell.tell_ended.connect(func(_completed: bool) -> void: _remove(tell))


static func _add(tell: ParryTell) -> void:
	if tell.has_node(NODE_NAME):
		return
	var light := OmniLight3D.new()
	light.name = NODE_NAME
	light.light_color = ParryTell.PARRY_CYAN
	light.omni_range = tell.light_range_m
	light.light_energy = tell.light_energy
	tell.add_child(light)


static func _remove(tell: ParryTell) -> void:
	var light: Node = tell.get_node_or_null(NODE_NAME)
	if light != null:
		tell.remove_child(light)
		light.queue_free()
