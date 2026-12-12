extends Node3D
## Proof scene for #1188 (not shipped): Level 3's Blast Breach at the origin and Level 2's Cable Catwalk
## 400 m east, a stand-in player that wakes both previews, and the Kite set off at frame 45 so a later shot sees it airborne.

const C3B := preload("res://levels/level3/l3_c3b_blast_breach.tscn")
const C2B := preload("res://levels/level2/l2_c2b_cable_catwalk.tscn")
const KITE_TRIGGER_FRAME := 45

var _frame: int = 0
var _kite: ConnectorLivePreview


func _ready() -> void:
	var breach: Node3D = C3B.instantiate() as Node3D
	add_child(breach)
	# Level 3 strips this exit frame when it joins the pieces; it would hide the plaza from the overlook.
	for gone: String in ["Geometry/Story/ExitFrame", "Geometry/Walls/WallBack", "Geometry/Backdrop/WreckSilhouette"]:
		var node: Node = breach.get_node_or_null(NodePath(gone))
		if node != null:
			node.free()
	var catwalk: Node3D = C2B.instantiate() as Node3D
	catwalk.position = Vector3(400.0, 0.0, 0.0)
	add_child(catwalk)
	var stand_in := Node3D.new()
	stand_in.add_to_group(&"player")
	add_child(stand_in)
	for p: Node in get_tree().get_nodes_in_group(&"connector_preview"):
		(p as ConnectorLivePreview).wake_range_m = 2000.0
	_kite = catwalk.get_node("PerchedKite") as ConnectorLivePreview


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == KITE_TRIGGER_FRAME and is_instance_valid(_kite):
		_kite.trigger()
