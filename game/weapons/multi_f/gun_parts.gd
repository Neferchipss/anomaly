extends RefCounted
## Which pieces of the gun model each mode shows, and where its barrel ends (#2028). The pistol is
## the bare gun; the rifle and the volley gun are attachments clamped onto it.
## Shared by the viewmodel (`multi_f.gd`) and `gun_display.tscn`.

## The gun itself, in every mode.
const BARE: Array[StringName] = [&"body", &"grip", &"trigger", &"pistol_magazine", &"charging_handle"]
## What is clamped on top of the bare gun. `barrel` is the single barrel (the volley has its own four).
const ATTACHMENTS: Dictionary = {
	&"pistol": [&"barrel"],
	&"rifle": [&"barrel", &"upper_receiver", &"forend", &"foregrip", &"stock", &"top_rail", &"rifle_magazine"],
	&"volley": [&"upper_receiver", &"magwell", &"volley_magazine", &"volley_block"],
}
## Where a piece flies in from as it clamps on, in model space (-Z is forward). Unlisted: no travel.
const ENTRY: Dictionary = {
	&"upper_receiver": Vector3(0.0, 0.14, 0.0),
	&"forend": Vector3(0.0, 0.0, -0.18),
	&"foregrip": Vector3(0.0, -0.14, 0.0),
	&"stock": Vector3(0.0, 0.12, 0.0),
	&"top_rail": Vector3(0.0, 0.12, 0.0),
	&"rifle_magazine": Vector3(0.0, 0.16, 0.0),
	&"magwell": Vector3(0.0, -0.12, 0.0),
	&"volley_magazine": Vector3(0.0, -0.18, 0.0),
	&"volley_block": Vector3(0.0, 0.0, -0.22),
}
## The old pieces are gone and the new ones start to land at this share of the switch time.
const SWAP_AT := 0.4
## The muzzle of each mode, in model space.
const PISTOL_TIP := Vector3(0.0, 0.062, -0.335)
const VOLLEY_TIP := Vector3(0.0, 0.081, -0.6)
## The rifle's barrel is the model's, stretched forwards from its rear end.
const RIFLE_BARREL_SCALE := 1.45
## The pistol's stub barrel: its length, part of it inside the body.
const PISTOL_BARREL_M := 0.07

var _pieces: Dictionary = {}
var _rest: Dictionary = {}
var _barrel: MeshInstance3D
var _barrel_rest: Vector3 = Vector3.ZERO
var _barrel_length_m: float = 0.0


func _init(model: Node) -> void:
	var names: Array[StringName] = BARE.duplicate()
	for list: Array in ATTACHMENTS.values():
		for piece: StringName in list:
			if not names.has(piece):
				names.append(piece)
	names.append(&"magazine") # the model's first magazine, not fitted in any mode
	for piece: StringName in names:
		var mesh := model.find_child(String(piece), true, false) as MeshInstance3D
		if mesh != null:
			_pieces[piece] = mesh
			_rest[piece] = mesh.position
	_barrel = _pieces.get(&"barrel") as MeshInstance3D
	if _barrel != null:
		_barrel_rest = _barrel.position
		_barrel_length_m = _barrel.get_aabb().size.z


## The pieces shown in `mode`.
static func pieces_of(mode: StringName) -> Array[StringName]:
	var shown: Array[StringName] = BARE.duplicate()
	for piece: StringName in ATTACHMENTS.get(mode, []):
		shown.append(piece)
	return shown


## The space the muzzle tips are given in (the model's root), or null without a barrel.
func space() -> Node3D:
	return _barrel.get_parent() as Node3D if _barrel != null else null


## Where `mode` fires from, in `space()`.
func muzzle_tip(mode: StringName) -> Vector3:
	if _barrel == null:
		return Vector3.ZERO
	match mode:
		&"rifle":
			# from the rear end of the model's barrel
			return _barrel_rest + Vector3(0.0, 0.0, _barrel_length_m * (0.5 - RIFLE_BARREL_SCALE))
		&"volley":
			return VOLLEY_TIP
	return PISTOL_TIP


func _barrel_scale(mode: StringName) -> Vector3:
	match mode:
		&"rifle":
			return Vector3(1.0, 1.0, RIFLE_BARREL_SCALE)
		&"pistol":
			return Vector3(1.0, 1.0, PISTOL_BARREL_M / maxf(_barrel_length_m, 0.001))
	return Vector3.ONE


func _barrel_position(mode: StringName) -> Vector3:
	return muzzle_tip(mode) + Vector3(0.0, 0.0, 0.5 * _barrel_length_m * _barrel_scale(mode).z)


## Puts `mode`'s pieces on at once.
func show_mode(mode: StringName) -> void:
	var shown: Array[StringName] = pieces_of(mode)
	for piece: StringName in _pieces:
		var mesh: MeshInstance3D = _pieces[piece]
		mesh.visible = shown.has(piece)
		mesh.position = _rest[piece]
	if _barrel != null:
		_barrel.scale = _barrel_scale(mode)
		_barrel.position = _barrel_position(mode)


## Adds the clamp movement to `tween` (parallel): what `mode` doesn't use flies off and hides, what
## it adds flies in and snaps home. Ends within `seconds`.
func clamp_to(mode: StringName, tween: Tween, seconds: float) -> void:
	var shown: Array[StringName] = pieces_of(mode)
	var off_s: float = seconds * SWAP_AT
	var on_s: float = seconds - off_s
	for piece: StringName in _pieces:
		var mesh: MeshInstance3D = _pieces[piece]
		var from: Vector3 = ENTRY.get(piece, Vector3.ZERO)
		var keeps: bool = shown.has(piece)
		if mesh.visible and not keeps:
			tween.tween_property(mesh, "position", _rest[piece] + from, off_s) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_callback(mesh.hide).set_delay(off_s)
		elif not mesh.visible and keeps:
			if piece != &"barrel":
				mesh.position = _rest[piece] + from
				tween.tween_property(mesh, "position", _rest[piece], on_s).set_delay(off_s) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_callback(mesh.show).set_delay(off_s)
		elif keeps and piece != &"barrel":
			mesh.position = _rest[piece]
	if _barrel != null:
		tween.tween_property(_barrel, "scale", _barrel_scale(mode), seconds)
		tween.tween_property(_barrel, "position", _barrel_position(mode), seconds)
