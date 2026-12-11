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

---

# Level 4 and Level 5 beds (#606)
Used by: #606. From written sources and general knowledge only (2026-12-11); nobody has compared recordings by ear yet.
The recorded beds arrive with #891; `TraversalAmbience` loads them as files (`bed = &"outpost"` / `&"wreck_interior"`), with no synth fallback.

## Level 4: the military outpost
| Reference | Where | What we take |
|---|---|---|
| Half-Life 2 Ravenholm / Nova Prospekt soundscapes (Source `playrandom` one-shots over a loop) | [TWHL soundscape tutorial](https://twhl.info/index.php/wiki/view/102) | One quiet loop (wind through concrete, floodlight hum) plus rare random one-shots; war is far away and rolls, it does not repeat on a beat |
| The Last of Us / Metro-style military quarantine zones (general write-ups) | not read directly | Distant artillery with a long rolling echo reads as "someone else's war"; radio static is a short burst with a dying carrier, never speech |
| Dune: Awakening | [sound team interview](https://www.asoundeffect.com/dune-awakening-game-audio/) | Keep the wreck as the big far object: artillery is aimed at it |

## Level 5: inside the wreck
| Reference | Where | What we take |
|---|---|---|
| Half-Life 2 Citadel / Dead Space ship interiors (general write-ups) | not read directly | Interiors are a low machine rumble with a slow rhythm (our 3.4 s piston) and rare heavy metal groans from deep inside |
| Dune: Awakening wreck fields | [sound team interview](https://www.asoundeffect.com/dune-awakening-game-audio/) | Big metal creaks under tension (the siphon cable) are slow stick-slip sounds, not loops |
| Wake moment: general game-audio practice of ducking the bed under a big stinger | not read directly | Duck the other layers over 1.5 s, let the sub-bass groan own the mix for the length of the shudder, then restore at the normal fade-in |

Ours: `play_wake_drop()` ducks to 0.1 gain over 1.5 s, holds for the length of `sfx_amb_l5_wake_drop` (6 s until the file exists), restores at the Level 1 fade-in speed; a second call does nothing.

## Checklist
- [x] Own file bed per level; missing files skipped with one warning each
- [x] Fade out on `arena_started`, in on `arena_cleared` (headless test, both levels)
- [x] Wake drop ducks and restores; second call does nothing
- [ ] Judged by ear with the recorded beds (after #891)
