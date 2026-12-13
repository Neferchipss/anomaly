extends Node3D
## The dressed laboratory corner of the opening cinematic (#2026). The panel player sets the state it needs
## and takes one of the camera marks (`CamWide`, `CamRecorder`, `CamHand`, `CamGlass`, `CamTank`, `CamTable`).

enum HandPose { LIMP, GRIP }

@export var covered: bool = false:
	set(value):
		covered = value
		_apply()
@export var hand_pose: HandPose = HandPose.LIMP:
	set(value):
		hand_pose = value
		_apply()


func _ready() -> void:
	_apply()


## Lights the veins of both arm poses, 0 (skin) to 1 (red).
func set_vein_glow(amount: float) -> void:
	$Arm.vein_glow = amount
	$ArmGrip.vein_glow = amount


## Raises the amber liquid in the tank, 0 (nearly empty) to 1 (full).
func set_liquid_level(level: float) -> void:
	$Tank.liquid_level = level


## Makes the named camera mark current.
func use_camera(mark: StringName) -> void:
	(get_node(NodePath(mark)) as Camera3D).make_current()


func _apply() -> void:
	if not is_node_ready():
		return
	$Bed.visible = not covered
	$CoveredBed.visible = covered
	$Arm.visible = not covered and hand_pose == HandPose.LIMP
	$ArmGrip.visible = not covered and hand_pose == HandPose.GRIP
