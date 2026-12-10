# Boss Core model (reactor heart, four armour petals, three vent valves, iris)
Used by: #561. Behaviour of the fight lives in `design/decisions/D-004-final-boss/`; this page is only about what the model looks like.

There is no team sculpt for the final boss's Core, so the model is built from the task text (reactor heart on a plinth, four armour petals, three vent valves on top, an eye-like iris that opens for the finish) plus the references below. Sources were chosen from their page titles and summaries; no third-party image is stored here and no footage was watched.

## References
| Reference | Where | What we take |
|---|---|---|
| Reactor pressure vessel | https://en.wikipedia.org/wiki/Reactor_pressure_vessel | A vessel is a thick pressure shell sitting in a cradle with a domed head, bolted flanges and nozzles on top: the heart is a sphere with a flanged crown manifold, a cradle neck and bolted belt rings (tan equator band) so it reads as a pressure shell, not an egg |
| Blast furnace (hearth and stoves) | https://en.wikipedia.org/wiki/Blast_furnace | The hearth is a heavy stepped masonry foundation carrying a hot vessel, ringed by buttress-like supports and coolant risers: our plinth is three steps, eight buttress ribs and four risers, wide and low so the heart feels carried |
| Relief valve and gate valve | https://en.wikipedia.org/wiki/Relief_valve · https://en.wikipedia.org/wiki/Gate_valve | A vent valve is a flange, a barrel with a bonnet collar, a handwheel on a stem and a flared discharge: each of our three valves has exactly those, with the discharge funnel as the amber target |
| Diaphragm (optics), iris diaphragm | https://en.wikipedia.org/wiki/Diaphragm_(optics) | A mechanical iris is a ring of leaves around an aperture that open radially: our lens carries eight leaf spokes inside a bezel ring, and two lid shells slide away from it to open (an eye reading, simpler to rig than eight blades) |
| DOOM Eternal, Icon of Sin | https://www.shacknews.com/article/117086/icon-of-sin-boss-fight-doom-eternal | Armour is stripped first, then the exposed core is the target: petals are separate rigid parts that can leave, and the heart underneath is already dressed so the "petals off" state is a finished silhouette |
| Our boss brief | `design/decisions/D-004-final-boss/` · `kb/art-bible.md` (zone 5 palette, reserved colours) | 8 m tall, zone 5 palette (tan `#cda67d`, crimson `#793d3d`, teal-grey `#2f393b`, maroon `#281819`), amber `#ffb21f` only on weakpoints |

## What makes it good (targets)
- **Silhouette at 25 m:** a wide stepped base, a round body wrapped by four leaf shapes with slits between them, three chimney-like valves on top. Read as "furnace" first, "eye" second.
- **One bright spot:** amber is the valve discharge funnels (lip and inside) and the iris lens only. Everything else is crimson, teal-grey, maroon with tan and rust trim.
- **Two readable states:** petals on (armoured shell, iris hidden behind slits and lids) and petals off (naked heart with belt rings, valves, iris). The valves and iris stay in both.

## In our style
Big chunky shapes, bevelled rims, a few bolts and straps; the comic shader supplies banding and ink. The paint bake keeps value shifts and crevice shade on the heart and plinth.

## Checklist
- [x] Part list: `body`, `petal_0..3`, `valve_0..2`, `valve_0..2_broken` (hidden by default), `iris`, `iris_lid_up`, `iris_lid_down` (opening = lids rotate about X by +100° / -100° at their hinge pivots)
- [x] 14,120 tris shown (budget 12k–20k), 1 × 2K set, 8.12 m tall, plinth base at z = 0, faces Blender +Y (Godot -Z)
- [x] No cyan, rage red or acid green; amber only on valve funnels and the iris lens (the builder asserts it)
