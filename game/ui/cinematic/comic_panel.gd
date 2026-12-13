class_name ComicPanel
extends Resource
## One framed 3D scene on a comic page (see `ComicPlayer`).

## How the panel leads on to the next one.
## BLINK shuts the eyes (black from top and bottom) around the cut; WHITE_OUT goes through full white.
enum Transition { PANEL_BREAK, PAGE_TURN, PUSH_IN, SMASH_CUT, MATCH_CUT, BLINK, WHITE_OUT }

## Corners on the 1920x1080 page, in order, four or more.
@export var outline: PackedVector2Array = PackedVector2Array(
		[Vector2(60, 60), Vector2(1860, 60), Vector2(1860, 1020), Vector2(60, 1020)])
## The 3D scene to show. A path, not a PackedScene, so it loads in the background.
@export_file("*.tscn") var scene_path: String = ""
## Animation to play, from any `AnimationPlayer` in the scene.
@export var animation: StringName = &""
## Seconds on screen. 0 or less: the voice's length plus half a second.
@export var length: float = 3.0
@export_multiline var caption: String = ""
## Top left of the caption box on the page. Negative: bottom left of the panel.
@export var caption_position: Vector2 = Vector2(-1, -1)
@export var voice: AudioStream
## When the voice (and the caption with it) starts, seconds after the panel does.
@export var voice_start: float = 0.0
@export var sounds: Array[ComicSound] = []
@export var transition: Transition = Transition.PANEL_BREAK
## BLINK only: seconds to close and open again, half before the cut and half after.
@export var blink_s: float = 0.2
## BLINK only: seconds of black at the end of this panel's time (a long blink).
@export var black_hold: float = 0.0
## Page pixels the breaking part may reach past the outline. Only used when the scene has
## nodes in group `comic_break`.
@export var break_bleed: float = 110.0
## The border pulses when `ComicPlayer.on_beat()` is called.
@export var pulse_on_beat: bool = false


func duration() -> float:
	if length > 0.0:
		return length
	return (voice.get_length() + 0.5) if voice != null else 3.0


func bounds() -> Rect2:
	if outline.is_empty():
		return Rect2(0, 0, 1920, 1080)
	var rect := Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		rect = rect.expand(point)
	return rect
