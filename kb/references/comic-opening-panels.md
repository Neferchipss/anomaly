# Opening comic panels (3D scenes framed as comic panels)

Used by #2035. Shading breakdown: [comic-shading](comic-shading.md). Script: `design/decisions/D-013-story/FINAL-OPENING.md`.
The rules below are what worked in our own captures; no other game was measured for them.

- One subject per panel: a bright shape on black (lamp, tray, lit bottles) or a black shape on light (the man).
- Light with local lights only: the comic shader adds its shadow fill for directional lights, so a spot leaves true black.
- A silhouette is a flat extruded outline, rounded (`opening_panel.gd` `smooth`), with a thin cold rim line where the light catches it.
- A hand made of capsules and joint balls reads as a robot: skin each finger as one tube over its joints.
- A backlight straight behind a dark object lights nothing visible (N·L stays under the 0.30 band): put light behind it, on the floor or wall, instead.
- Glass: two thin diagonal streaks at alpha 0.03 or less; stronger ones take over the frame.
