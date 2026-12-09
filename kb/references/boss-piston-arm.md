# Boss Piston Arm model (14 m hydraulic fist that punches out of the hall wall)
Used by: #560. Behaviour and numbers live in `design/decisions/D-004-final-boss/proposals/` (Phase 1: four Piston Arms, joint weakpoint); this page is only about what the model looks like.

Sources were picked from page titles and summaries; no third-party image is stored here.

## References
| Reference | Where | What we take |
|---|---|---|
| Excavator (boom, stick, bucket) | https://en.wikipedia.org/wiki/Excavator | The three-segment chain `boom > stick > bucket` is the readable silhouette of a big working arm. Ours: upper arm, forearm, fist, with the hydraulic cylinder riding on top of the upper arm like a boom cylinder |
| Hydraulic cylinder | https://en.wikipedia.org/wiki/Hydraulic_cylinder | Fat barrel + thin polished rod + clevis eyes at both ends. The rod is the one light, shiny shape on the arm so the motion reads (barrel dark teal, rod light teal-grey) |
| Hydraulic press | https://en.wikipedia.org/wiki/Hydraulic_press | Massive, boxy, slab-sided parts with stiffening ribs and a flat striking face: the fist is a slab with a flat face, four blunt fingers and rib fins along the beams |
| Industrial robot / manipulator | https://en.wikipedia.org/wiki/Industrial_robot | Rotary joints are drum-shaped housings with a visible axis; each joint reads as a separate clamped ring. The knuckle is such a drum, the only glowing one |
| Our boss design | `design/decisions/D-004-final-boss/proposals/*.md` | ~5 bones, 6 animations (idle, slam, sweep, jab, retract, die), joint weakpoint, the wreck's ribs as the material |

## What makes it good (targets)
- **Silhouette at 25 m (floor ring):** a long thick beam with a bend in the middle, a cylinder riding on top and a wide fist at the end. Readable as "arm" in black.
- **One bright spot:** the amber drum between forearm and fist is the only amber and the brightest thing on the model.
- **Wreck material:** ribbed crimson plates over teal-grey iron, maroon shadow parts, a tan wear stripe; torn cables and bent ribs stick out of the shoulder, so a torn-out arm looks ripped from the wreck.
- **Scale cues:** bolt heads 0.25 m wide, rib spacing 0.5 m, rod length 2.6 m: a viewer counts them and feels the size.

## In our style
Excavator yellow → crimson `#793d3d`; steel → teal-grey `#2f393b` and maroon `#281819`; tan `#cda67d` as paint wear. Hydraulic oil sheen → flat bands from the comic shader. No cyan, rage red or acid green anywhere.

## Checklist
- [x] 5 bones: shoulder, elbow, piston, wrist, knuckle; 6 actions: idle, slam, sweep, jab, retract, die
- [x] About 14 m long, 8k–14k tris, 1 × 2K set
- [x] Amber only on `piston_knuckle`
