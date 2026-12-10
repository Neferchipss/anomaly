extends Node3D
## Debug scene for the boss controller (#553): the stub heart, driven to a chosen phase, with a phase
## label. Used for proof captures; not part of the game.

@export var start_at: int = 2

@onready var heart: BossController = $Heart
@onready var label: Label = $Hud/PhaseLabel


func _ready() -> void:
	heart.begin()
	if start_at > 1:
		heart.start_phase(start_at)


func _process(_delta: float) -> void:
	var names: Array[String] = ["Intro", "Phase 1: Strip", "Phase 2: Climb", "Phase 3: Cut", "Defeated"]
	var txt: String = names[heart.current_phase()]
	if heart.current_phase() in [1, 2, 3]:
		txt += "  (weakpoints left: %d)" % heart.remaining_in_phase(heart.current_phase())
	label.text = txt
