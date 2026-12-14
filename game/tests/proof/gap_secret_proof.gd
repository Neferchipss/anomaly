extends "res://levels/level1/proof/assembly_proof.gd"
## #2310 proof: the assembled Level 1 with the Rigger's Gap secret room opened.


func _ready() -> void:
	super()
	(get_child(0).get_node("L2Ledger/Secrets/OpenSecret") as SecretPocket).open()
