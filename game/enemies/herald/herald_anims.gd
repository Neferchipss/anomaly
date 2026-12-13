extends RefCounted
## Code-keyed Herald clips the rigged GLB (#958) doesn't ship: `cast`, `blast`, `buckle`; and the
## AnimationTree that layers them over the GLB's `idle` and `walk`.
##
## Poses are degrees about model axes (the Herald faces -Z, Y up, its left hand is at -X), applied on
## top of the rest pose: X pitch (+ leans back / swings a hanging arm forward), Z roll (left arm out
## is -, right arm out is +). `drop` moves the hips down (m).

const LIBRARY := &"herald"
const UPPER_BONES: Array[String] = ["spine_01", "spine_02", "spine_03", "neck", "head", "crown",
		"upperarm_L", "upperarm_R", "forearm_L", "forearm_R"]
const BUCKLE_BONES: Array[String] = ["hips", "spine_01", "thigh_L", "thigh_R", "shin_L", "shin_R"]
const CAST_S := 0.8
## Seconds the blast clip runs past the tell: the strike, the hold and the recovery.
const BLAST_AFTER_S := 0.9


static func build_library(skeleton: Skeleton3D, track_prefix: String, tell_s: float) -> AnimationLibrary:
	var lib := AnimationLibrary.new()

	# Cable cast: both horns and fists thrown at the allies, then held and drawn back.
	var throw: Dictionary = {
		"spine_01": Vector3(-4, 0, 0), "spine_02": Vector3(-7, 0, 0), "spine_03": Vector3(-6, 0, 0),
		"neck": Vector3(6, 0, 0), "head": Vector3(8, 0, 0), "crown": Vector3(-20, 0, 0),
		"upperarm_L": Vector3(92, 0, -12), "upperarm_R": Vector3(92, 0, 12),
		"forearm_L": Vector3(-40, 0, 0), "forearm_R": Vector3(-40, 0, 0),
	}
	lib.add_animation(&"cast", _clip(skeleton, track_prefix, UPPER_BONES,
			[[0.0, {}], [0.16, throw], [0.45, throw], [CAST_S, {}]]))

	# Horn blast: rear up with the arms flung wide (the tell), then slam the horns at the player.
	var rear: Dictionary = {
		"spine_01": Vector3(9, 0, 0), "spine_02": Vector3(14, 0, 0), "spine_03": Vector3(13, 0, 0),
		"neck": Vector3(9, 0, 0), "head": Vector3(12, 0, 0), "crown": Vector3(14, 0, 0),
		"upperarm_L": Vector3(20, 0, -85), "upperarm_R": Vector3(20, 0, 85),
		"forearm_L": Vector3(-30, 0, 0), "forearm_R": Vector3(-30, 0, 0),
	}
	var slam: Dictionary = {
		"spine_01": Vector3(-14, 0, 0), "spine_02": Vector3(-18, 0, 0), "spine_03": Vector3(-12, 0, 0),
		"neck": Vector3(-4, 0, 0), "head": Vector3(-8, 0, 0), "crown": Vector3(-14, 0, 0),
		"upperarm_L": Vector3(75, 0, -14), "upperarm_R": Vector3(75, 0, 14),
		"forearm_L": Vector3(-30, 0, 0), "forearm_R": Vector3(-30, 0, 0),
	}
	var overshoot: Dictionary = _scaled(slam, 1.15)
	lib.add_animation(&"blast", _clip(skeleton, track_prefix, UPPER_BONES, [
			[0.0, {}], [tell_s * 0.55, _scaled(rear, 0.9)], [tell_s, rear],
			[tell_s + 0.07, overshoot], [tell_s + 0.14, slam], [tell_s + 0.45, slam],
			[tell_s + BLAST_AFTER_S, {}]]))

	# Death: the stilts fold and the torso drops (the visual topples the whole rig after it).
	var folded: Dictionary = {
		"spine_01": Vector3(-10, 0, 0),
		"thigh_L": Vector3(-29, 0, 0), "thigh_R": Vector3(20, 0, 0),
		"shin_L": Vector3(34, 0, 0), "shin_R": Vector3(-18, 0, 0),
		"drop": 0.45,
	}
	lib.add_animation(&"buckle", _clip(skeleton, track_prefix, BUCKLE_BONES, [[0.0, folded], [0.1, folded]]))
	return lib


## idle/walk blend (walk time-scaled to the real speed) → cast → horn blast (seek-driven) → buckle.
static func build_tree(player: AnimationPlayer, track_prefix: String) -> AnimationTree:
	var graph := AnimationNodeBlendTree.new()
	for pair: Array in [["idle", &"idle"], ["walk", &"walk"], ["cast_clip", &"herald/cast"],
			["blast_clip", &"herald/blast"], ["buckle_clip", &"herald/buckle"]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = pair[1]
		graph.add_node(StringName(pair[0]), clip)
	graph.add_node(&"walk_scale", AnimationNodeTimeScale.new())
	graph.add_node(&"move", AnimationNodeBlend2.new())
	var cast := AnimationNodeOneShot.new()
	cast.fadein_time = 0.06
	cast.fadeout_time = 0.2
	_filter(cast, track_prefix, UPPER_BONES)
	graph.add_node(&"cast", cast)
	graph.add_node(&"blast_seek", AnimationNodeTimeSeek.new())
	var blast := AnimationNodeBlend2.new()
	_filter(blast, track_prefix, UPPER_BONES)
	graph.add_node(&"blast", blast)
	var buckle := AnimationNodeBlend2.new()
	_filter(buckle, track_prefix, BUCKLE_BONES)
	graph.add_node(&"buckle", buckle)

	graph.connect_node(&"walk_scale", 0, &"walk")
	graph.connect_node(&"move", 0, &"idle")
	graph.connect_node(&"move", 1, &"walk_scale")
	graph.connect_node(&"cast", 0, &"move")
	graph.connect_node(&"cast", 1, &"cast_clip")
	graph.connect_node(&"blast_seek", 0, &"blast_clip")
	graph.connect_node(&"blast", 0, &"cast")
	graph.connect_node(&"blast", 1, &"blast_seek")
	graph.connect_node(&"buckle", 0, &"blast")
	graph.connect_node(&"buckle", 1, &"buckle_clip")
	graph.connect_node(&"output", 0, &"buckle")

	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	tree.tree_root = graph
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_parent().add_child(tree)
	tree.root_node = tree.get_path_to(player.get_node(player.root_node))
	tree.anim_player = tree.get_path_to(player)
	tree.active = true
	return tree


static func _filter(node: AnimationNode, track_prefix: String, bones: Array[String]) -> void:
	node.filter_enabled = true
	for bone: String in bones:
		node.set_filter_path(NodePath("%s:%s" % [track_prefix, bone]), true)


static func _scaled(pose: Dictionary, k: float) -> Dictionary:
	var out: Dictionary = {}
	for key: String in pose:
		out[key] = pose[key] * k
	return out


## A clip from `keys` ([time_s, pose]) with eased 30 fps samples; the strike segments stay short.
static func _clip(skeleton: Skeleton3D, track_prefix: String, bones: Array[String], keys: Array) -> Animation:
	var anim := Animation.new()
	anim.length = float(keys[keys.size() - 1][0])
	var tracks: Dictionary = {}
	var drop_track: int = -1
	for bone: String in bones:
		if skeleton.find_bone(bone) < 0:
			push_error("HeraldAnims: the rig has no bone %s" % bone)
			continue
		var t: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, NodePath("%s:%s" % [track_prefix, bone]))
		tracks[bone] = t
	if bones.has("hips"):
		drop_track = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(drop_track, NodePath("%s:hips" % track_prefix))
	for k: int in keys.size() - 1:
		var t0: float = keys[k][0]
		var t1: float = keys[k + 1][0]
		var steps: int = maxi(1, int(ceil((t1 - t0) * 30.0)))
		for i: int in steps + 1:
			var u: float = float(i) / float(steps)
			u = u * u * (3.0 - 2.0 * u)
			var time: float = lerpf(t0, t1, float(i) / float(steps))
			var a: Dictionary = keys[k][1]
			var b: Dictionary = keys[k + 1][1]
			for bone: String in tracks:
				var deg: Vector3 = (a.get(bone, Vector3.ZERO) as Vector3).lerp(b.get(bone, Vector3.ZERO), u)
				anim.rotation_track_insert_key(tracks[bone], time, _local_rotation(skeleton, bone, deg))
			if drop_track >= 0:
				var drop: float = lerpf(float(a.get("drop", 0.0)), float(b.get("drop", 0.0)), u)
				anim.position_track_insert_key(drop_track, time, _local_position(skeleton, "hips", Vector3(0, -drop, 0)))
	return anim


## `deg` about model axes, expressed as the bone's local pose rotation.
static func _local_rotation(skeleton: Skeleton3D, bone: String, deg: Vector3) -> Quaternion:
	var i: int = skeleton.find_bone(bone)
	var parent: int = skeleton.get_bone_parent(i)
	var parent_basis: Basis = skeleton.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var turn: Basis = Basis(Vector3.BACK, deg_to_rad(deg.z)) * Basis(Vector3.RIGHT, deg_to_rad(deg.x)) \
			* Basis(Vector3.UP, deg_to_rad(deg.y))
	var local: Basis = parent_basis.inverse() * turn * parent_basis * skeleton.get_bone_rest(i).basis.orthonormalized()
	return local.get_rotation_quaternion()


static func _local_position(skeleton: Skeleton3D, bone: String, model_offset: Vector3) -> Vector3:
	var i: int = skeleton.find_bone(bone)
	var parent: int = skeleton.get_bone_parent(i)
	var parent_basis: Basis = skeleton.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	return skeleton.get_bone_rest(i).origin + parent_basis.inverse() * model_offset
