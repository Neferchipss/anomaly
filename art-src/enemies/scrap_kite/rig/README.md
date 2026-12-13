# Scrap Kite hinge rig (#959)

Rigid-hinge rig, no skin (design/DESIGN.md: "rigid-hinged junk carrion bird, no skinning/cloth sim"). The ten parts of
`../scrap_kite.blend` are each parented to one bone; `scrap_kite_rigged.blend` is the source of the export.

Rebuild (Blender 5.1, from the repo root; `RIG_BLENDER` set per `tools/rig/machine.example.json`):
```
python tools/rig/characters/scrap_kite_build.py all     # hinge, actions, render, sheets, export (rig.py's skin chain does not apply)
```
Bones: `root` (body, bob/pitch/roll) > `neck` > `head`; `wing_{L,R}_shoulder` > `wing_{L,R}_elbow`; `tail_01`;
`harpoon_winch`; `harpoon` (draws back along its own Y); `lift_core` (hangs from its top, pendulum, weakpoint, always visible).
Rest pose = the model's raised V (shoulder arm about 50 deg above horizontal).

Actions (30 fps): `fly` 1.2 s loop (flap, tip lag, tail/core lag), `glide` 2.0 s loop, `harpoon_throw` 2.2 s
(frames 0-27 = the 0.9 s tell: stop 0.2 s + wind-up 0.7 s, wings flat and wide, six winch ratchet clicks drawing the harpoon back 0.3 m,
then the throw at frames 27-29, recoil, recovery to the glide pose), `hit_react` 0.3 s (rest -> flinch -> rest, additive friendly), `death` 2.0 s.
`travel_mps` 4.0 (Tuning.kite_drift_speed) for fly and glide.

Keying the rig in Godot (the hero shot, `game/enemies/scrap_kite/hero_shot.gd`): in the glb the bones that share a
mesh's name are suffixed (`lift_core_2`, `harpoon_2`, `harpoon_winch_2`), so look a bone up with and without `_2`.
`neck` pitched negative (about X) thrusts the skull down toward a camera below; positive stands the neck up and
hides the face. Set the `AnimationTree` of `ScrapKiteVisual` inactive before posing bones by hand.

Not in the file: the cyan tell ring (preview stand-in for the game's ParryTell), the broken core (`scrap_kite_core_broken.glb`).
Not touched: AI, hitboxes, weakpoints, attack timing. Wiring the GLB into `ScrapKiteVisual` is a follow-up `lane:enemies` task:
the game's `set_draw_back` / tell / pose hooks map to `harpoon_throw` frames 0-27 (seek by progress), the draw-back to the `harpoon` bone.
