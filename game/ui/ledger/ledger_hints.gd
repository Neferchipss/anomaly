extends RefCounted
## Words on the Ledger page that are not Remnant names (those live in `remnant_catalog.gd`).
## Hints live HERE and nowhere else, and name the true spot: move a Secret, change its hint.

## Shown for a Salvage prop the player has not found yet.
const SALVAGE_HINT := "A marked prop is still out there."
## Salvage props carry no kind in the Ledger, so a found one is just this.
const SALVAGE_FOUND_NAME := "Marked prop"
const MISSING_NAME := "???"

## Per level: the hint for the open Secret and for the Tool Secret.
const SECRET_HINTS: Dictionary = {
	&"level_1": {"open": "Near the start, or by the gap. Shoot the lock.", "tool": "Near the start, west side. Hook it."},
	&"level_2": {"open": "Overpass, east end. Shoot the lock.", "tool": "Overpass, west end. Bring a hook."},
	&"level_3": {"open": "Yard, east wall. Shoot the lock.", "tool": "Rampart, south-east. Hook or blast it."},
	&"level_4": {"open": "A lock with a bright keyhole.", "tool": "A plate welded from the inside."},
	&"level_5": {"open": "A lock with a bright keyhole.", "tool": "A plate welded from the inside."},
}
const SECRET_OPEN_NAME := "Secret"
const SECRET_TOOL_NAME := "Tool Secret"
const SECRET_DEFAULT_HINT := "A secret hides here."

const CONTRABAND_HINTS: Dictionary = {
	&"level_1": "In the hook locker, behind the battery.", &"level_2": "Wherever the dog tag is.", &"level_3": "Rampart, behind the sealed plate.",
	&"level_4": "Where an officer would hide it.", &"level_5": "Where I would hide it.",
}
const CONTRABAND_NAME := "Contraband"
const CONTRABAND_DEFAULT_HINT := "Something forbidden is hidden here."


static func secret_hint(level_id: StringName, is_tool: bool) -> String:
	var entry: Dictionary = SECRET_HINTS.get(level_id, {})
	return String(entry.get("tool" if is_tool else "open", SECRET_DEFAULT_HINT))


static func contraband_hint(level_id: StringName) -> String:
	return String(CONTRABAND_HINTS.get(level_id, CONTRABAND_DEFAULT_HINT))
