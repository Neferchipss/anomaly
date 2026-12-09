# Quiet traversal ambience (wind bed + random one-shots)
Used by: #328

Studied from written sources only (2026-12-09). Nobody has compared recordings by ear yet.
developer.valvesoftware.com, twhl.info and geckwiki.com refuse automated reading (HTTP 403), so the
Source numbers below come from search-result excerpts of those pages.

## References
| Game | Where | Why it's good |
|---|---|---|
| Dune: Awakening (desert, giant wrecks) | [sound team interview](https://www.asoundeffect.com/dune-awakening-game-audio/) (page read) | Same setting; wind is the main bed, big objects get their own distance layers |
| Half-Life 2's engine (Source soundscapes) | [TWHL tutorial](https://twhl.info/index.php/wiki/view/102), [Valve wiki](https://developer.valvesoftware.com/wiki/Soundscape) (excerpts) | The standard recipe: one `playlooping` bed plus `playrandom` one-shots with random wait, volume, pitch and position |

## What makes it good
- **Layers:** a continuous wind bed carries the place; separate randomised emitters add detail. Large far things (wrecks) sit in their own distance layer.
- **Density:** sparse. The TWHL example plays its random sound every 15-45 s over a looping light wind. Dune's team warns that a signature sound heard even once per five minutes can start to annoy.
- **Variation:** wait, volume, pitch and position are all rolled per play; several takes per sound.
- **Distance:** far sounds are filtered and reverberant, so they read as scenery and not as a threat to walk to.

## In our game
| Reference element | Ours |
|---|---|
| Wind as the main bed | 16 s synthesised loop: rumble + gusting howl + sand hiss |
| Random one-shots | Metal knock every 5-13 s, debris skitter every 7-18 s (3 takes each, 6-22 m around the camera, pitch ±15%, up to -8 dB) |
| Distant signature object | Wreck groan every 25-40 s (2 takes), low-passed with an echo, always from the wreck's direction |
| Step aside for combat | Out in 1.5 s on `arena_started`, back in 3 s on `arena_cleared`; timers hold during the fight |

Knocks and skitters are more frequent than the 15-45 s example because arena gaps are short; raise
`Tune.data.ambience_*_interval_s` if a playtest finds it busy.

## Checklist
- [x] Looping bed with no seam click
- [x] 3+ one-shot kinds, random wait, take, pitch, position
- [x] Groan never closer than 25 s apart
- [x] Silent during arenas
- [ ] Judged by ear in a level next to the music's ambience layer (playtest)
