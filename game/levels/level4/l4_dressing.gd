extends Node3D
## Level 4's small prop camps. They are tiny, so they skip the shadow pass to stay inside the level's caster budget (#777).


func _ready() -> void:
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
