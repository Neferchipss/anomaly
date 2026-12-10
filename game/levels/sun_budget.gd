class_name SunBudget
extends RefCounted
## One place for the directional-light shadow budget (#778). Two splits, 60 m, fade from 80%: a laptop
## carries that; shadows near the player look the same. Level scripts call `apply_under` on the sun(s)
## that survive their strip; pieces keep the same numbers in their .tscn so they stand alone too.

const SPLIT_MODE: int = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
const MAX_DISTANCE_M: float = 60.0
const FADE_START: float = 0.8


static func apply(sun: DirectionalLight3D) -> void:
	if sun == null:
		return
	sun.directional_shadow_mode = SPLIT_MODE
	sun.directional_shadow_max_distance = minf(sun.directional_shadow_max_distance, MAX_DISTANCE_M) \
		if sun.directional_shadow_max_distance > 0.0 else MAX_DISTANCE_M
	sun.directional_shadow_fade_start = FADE_START


## Applies the budget to every DirectionalLight3D at or below `root`.
static func apply_under(root: Node) -> void:
	if root == null:
		return
	if root is DirectionalLight3D:
		apply(root as DirectionalLight3D)
	for sun: Node in root.find_children("*", "DirectionalLight3D", true, false):
		apply(sun as DirectionalLight3D)
