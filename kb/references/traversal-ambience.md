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

---

# Level 2 and Level 3 beds (#487)
Used by: #487. Studied from written sources only (2026-12-10); nobody has compared recordings by ear yet.
Beds: `game/audio/ambience/ambience_bed_synth.gd`, picked per level with `TraversalAmbience.bed`.

## Level 2: the junkyard
| Reference | Where | What we take |
|---|---|---|
| Half-Life 2 Ravenholm / canal soundscapes (Source `playrandom` of metal creaks and distant machinery) | [TWHL soundscape tutorial](https://twhl.info/index.php/wiki/view/102) (same page as above) | Industrial places are one quiet bed plus rare, far, randomly placed machine sounds; the crusher is a slow thump every 7-18 s, never rhythmic |
| Dune: Awakening wreck fields | [sound team interview](https://www.asoundeffect.com/dune-awakening-game-audio/) | Metal under wind: thin whistling instead of sand hiss; big objects get their own distance layer |
| Dark Souls / Bloodborne high-wire areas (general community write-ups of creaking rope and chain sound) | not read directly | Cable creak is a stick-slip squeal with a gliding pitch, not a loop |

Ours: bed = high resonant whistle through scrap with a ringing sheet-metal band (little rumble). One-shots: cable creak (3 takes, 1.2-2.4 s), distant crusher (2 takes, 3.2 s, low-passed thumps and an echo), Scrap Kite cry far off (2 takes, 18-40 s apart, thin falling whistle), wreck groan (Level 1's, from the Derrick direction).

## Level 3: the dead street
| Reference | Where | What we take |
|---|---|---|
| The Last of Us / Metro style ruined-city ambience (general write-ups: wind in cloth, far gunfire reverb) | not read directly | Gunfire is far, flat and echoed; it must read as someone else's war, not a threat to walk to |
| Dune: Awakening | [sound team interview](https://www.asoundeffect.com/dune-awakening-game-audio/) | The wreck grows louder as you get nearer: same hull, brighter and 4 dB louder here |
| Half-Life 2 (Source soundscapes) | [TWHL tutorial](https://twhl.info/index.php/wiki/view/102) | One looping bed plus randomly timed, pitched, placed one-shots; the broken PA is the "random wait" one |

Ours: bed = duller wind, cloth rustle, faint 100 Hz hum of dead wiring (-1.5 dB). One-shots: tarp flap (3 takes, ragged cloth snaps), broken PA (2 takes, buzz, stuck tone, dropouts, crackle), gunfire echo (3 takes, 18-40 s apart, cracks with two echoes), nearer wreck groan (2 takes, +4 dB).

## Checklist
- [x] Own bed and 4 one-shot layers per level, different from Level 1 and from each other
- [x] Fade out on `arena_started`, in on `arena_cleared` (headless test, both beds)
- [ ] Judged by ear in each level (playtest)
