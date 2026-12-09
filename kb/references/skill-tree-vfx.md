# Skill-tree effects (Deadeye, Domino, Comet, Second Round)
Used by: #526 (readable effects for the four D-005 "new behaviour" nodes)

## References
| Game | Where | Why it's good |
|---|---|---|
| Hi-Fi RUSH | [GDC 2024: *3D Toon Rendering in 'Hi-Fi RUSH'*](https://www.gdcvault.com/play/1034720/3D-Toon-Rendering-in-Hi) · [YouTube](https://www.youtube.com/watch?v=gdBACyIOCtc) (`25:00–38:00`) | Ability hits are frame-0 graphic shapes (spiky comic starbursts, flat rings) with a hard dark edge that cuts to nothing by halftone dots instead of fading. Reads in under 0.3 s at any distance. |
| DOOM Eternal | [Steam page & trailers](https://store.steampowered.com/app/782330/DOOM_Eternal/) · [id Software GDC 2020 talk on combat readability](https://www.youtube.com/watch?v=2DWjzXwoYRw) | Every power-up effect has one job and one colour: a glint on the weapon when something loads, a ring on the floor when something lands. Short, never blocks the enemy tells. |
| Borderlands 3 | [Gnomon × Gearbox: *The Art of Borderlands 3* VFX](https://www.youtube.com/watch?v=_xKg-U58tFE) | Ink-edged ground shockwave rings with dust ticks sell a slam's reach exactly; piercing shots are one long bright streak that stays straight through targets. |

> No third-party frames or audio are committed (`kb/guides/references.md`). Timings below are our own, tuned against live Godot 4.6 captures.

## What we take
| Effect | Take from | Ours |
|---|---|---|
| Deadeye streak | DOOM Eternal's weapon-side glint | A small starburst at the pistol plus one ink pip per hit (1..3); the 3rd is bigger, with a chime and a brief white light. No HUD. 0.18 s (0.26 s armed) |
| Deadeye pierce | Borderlands 3's straight piercing streak | One ink-edged lance muzzle to end, thinning to a needle, with a starburst where it passes each of 3 enemies, 0.03 s apart. 0.3 s |
| Domino ripple | Hi-Fi RUSH's flat ring + halftone cut-out | Two ink rings staggered 0.16 s over the floor to the 3 m radius, small pop at the dead fodder. 0.45 s |
| Comet shockwave | Borderlands 3's ground ring with dust ticks | Heavy ring to the 4 m radius with 18 dust spokes, a crack starburst and a 0.18 s white flash where you land. 0.6 s |
| Second Round glint | DOOM Eternal's reload glint | Rage-red starburst with white core on the gun, two smaller clack sparks, short red light. 0.3 s. Rage red is allowed: it is a Rage effect |

## Our rules
- Colours: warm whites (`#fff4dc`, `#f2e6c9`), zone cream/sand (`#d2bb8d`, `#e6d2a8`), ink `#141012`. No amber, cyan or acid green. Red `#ff2d3a` only in Second Round.
- One shader for all four (`spatial_vfx_skill_fx.gdshader`): ink border, 2 colour bands, 45° halftone dissolve in the last 40% of life.
- Frame 0 is at full strength; everything frees itself; sounds are procedural and cached (`game/audio/skills/skill_sfx_synth.gd`).
- Gotcha learned: a spatial shader that writes `POSITION` in one `vertex()` branch must write it in every branch, or the other branches draw nothing.
