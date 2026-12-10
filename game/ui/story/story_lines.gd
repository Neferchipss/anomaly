class_name StoryLines
extends Resource
## The one file NEFER writes the story in: `story_lines.tres`.
## `lines` maps a beat id (the name of the `StoryBeat_*` marker) to its caption text.
## A beat with no entry shows the marker's own `story_beat` meta text.

@export var lines: Dictionary = {}


func text_for(beat_id: String, fallback: String) -> String:
	var text: String = str(lines.get(beat_id, "")).strip_edges()
	return text if not text.is_empty() else fallback
