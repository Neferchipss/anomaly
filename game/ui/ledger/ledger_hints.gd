extends RefCounted
## Words on the Ledger page that are not Remnant names (those live in `remnant_catalog.gd`).
## Placeholders: NEFER writes the real hints HERE and nowhere else.

## Shown for a Salvage prop the player has not found yet.
const SALVAGE_HINT := "A marked prop is still out there."
## Salvage props carry no kind in the Ledger, so a found one is just this.
const SALVAGE_FOUND_NAME := "Marked prop"
const MISSING_NAME := "???"

## Per level: the hint for the open Secret and for the Tool Secret.
const SECRET_HINTS: Dictionary = {
	&"level_1": {"open": "Secret hint L1-A", "tool": "Secret hint L1-B"},
	&"level_2": {"open": "Secret hint L2-A", "tool": "Secret hint L2-B"},
	&"level_3": {"open": "Secret hint L3-A", "tool": "Secret hint L3-B"},
	&"level_4": {"open": "Secret hint L4-A", "tool": "Secret hint L4-B"},
	&"level_5": {"open": "Secret hint L5-A", "tool": "Secret hint L5-B"},
}
const SECRET_OPEN_NAME := "Secret"
const SECRET_TOOL_NAME := "Tool Secret"
const SECRET_DEFAULT_HINT := "A secret hides here."

const CONTRABAND_HINTS: Dictionary = {
	&"level_1": "Contraband hint L1", &"level_2": "Contraband hint L2", &"level_3": "Contraband hint L3",
	&"level_4": "Contraband hint L4", &"level_5": "Contraband hint L5",
}
const CONTRABAND_NAME := "Contraband"
const CONTRABAND_DEFAULT_HINT := "Something forbidden is hidden here."


static func secret_hint(level_id: StringName, is_tool: bool) -> String:
	var entry: Dictionary = SECRET_HINTS.get(level_id, {})
	return String(entry.get("tool" if is_tool else "open", SECRET_DEFAULT_HINT))


static func contraband_hint(level_id: StringName) -> String:
	return String(CONTRABAND_HINTS.get(level_id, CONTRABAND_DEFAULT_HINT))
