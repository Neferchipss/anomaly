# References first: how to find, study and match the best

NEFER (2026-12-07): **"The VFX needs to look good."** Agents don't invent their own version of a blood splatter, an explosion, a muzzle flash or a hit sound. They find games that do it **really well**, study what makes those good, and build ours to the same quality: similar, adapted to our style, never a copy.

**Binding for every task whose result the player sees or hears**: lanes `feel` (VFX, shaders, audio), `art`, `ui`, `enemies` (animation, death, gore), `levels` (lighting, set dressing). The PR guard checks the `References` section; missing it → sent back with the tag `reference`.

## 1. Check the library first
`kb/references/INDEX.md` lists topics already researched (e.g. `blood-splatter`, `muzzle-flash`). If yours is there, read its breakdown and build from it: no new search unless the task needs something it doesn't cover. Add what you learn to it.

## 2. Find the best (if the topic is new)
- Search for **who does it best**, not just any example: "best blood effects in games", "<effect> breakdown", "<game> VFX breakdown", GDC talks, 80.lv / ArtStation / Real Time VFX forum breakdowns, developer interviews, slow-motion gameplay clips.
- Pick **2–3 references**, at least one from a game with a stylised or comic look close to ours (FMF2 itself, Hi-Fi Rush, Borderlands, Ultrakill, Mad World, Dusk…) and at most one from a realistic game (DOOM Eternal, Mortal Kombat 1, Dead Space, Sekiro…), chosen for timing and feel.
- Prefer sources with a **timestamp** you can point to (video URL + `t=`), or a written breakdown.
- **Search, don't recall.** Claude workers have `WebSearch` and `WebFetch`; use them. A References section written "from memory" (no link, no timestamp, no named article) is sent back with `reference` (tonight: #626, #635, #618). Each reference needs a URL; say in one line what you took from it and how ours compares.

## 3. Break it down: what makes it good
Write `kb/references/<topic>.md` (template below). Measure, don't describe vaguely:
- **Timing** in frames at 60 fps: anticipation, impact, peak, fade. Lifetime of particles and decals.
- **Shape**: silhouette of the burst, number and size of blobs/streaks, directionality (sprays along the hit direction?), how it reads at 5 m and 20 m.
- **Layers**: what it's made of (burst sprite, droplets, mist, decal on the floor/wall, gib meshes, screen effect, sound).
- **Colour and value**: sampled colours, how bright the core is vs. the edges, how it reads against the background.
- **Motion**: gravity, drag, stretch, squash, how it settles.
- **Sound**: layers, attack, pitch variation.
- **Why it works for gameplay**: e.g. "tells you the hit landed and where", "doesn't hide the enemy's tell".

## 4. Translate it into our style
References are realistic or in another style; **our** render is FMF2-like comic (`kb/art-bible.md`). Keep the reference's timing, shape, layers, motion and punch; redraw it in our rules: ink outlines, flat colour bands, halftone, our palette and reserved colours. Write this mapping in the breakdown ("their soft mist → our 2-band flat puff with ink edge").

## 5. Build, then compare side by side
- Capture ours at gameplay speed (GIF/clip for anything that moves, `kb/guides/proof-capture.md`) from a matching angle and distance.
- Compare against the reference frames **locally**: put reference frames you grabbed in `refs-local/` (git-ignored, never committed) and our frames next to them; for a still target use the `reference-inspector` skill.
- Iterate until the checklist in your breakdown passes: timing within ±2 frames, same layer count, reads at 5 m and 20 m, punch at least as strong. State the result in the PR.

## Rules
- **Never commit third-party images, video or audio** (public repo). The repo holds links, timestamps, measurements and our own captures only. Third-party frames stay in `refs-local/`.
- **Similar, never the same**: no ripped textures, sprites, sounds or traced shapes. Learn the recipe, make our own assets.
- **Our concept art beats any reference** for what things are; references set the quality bar for how they look and feel.
- If you can't find a good reference for something, say so in the PR and use the closest one; never skip the step silently.

## Breakdown template (`kb/references/<topic>.md`)
```markdown
# <Topic> (e.g. blood splatter on weakpoint hit)
Used by: #<task>, #<task>

## References
| Game | Where | Why it's good |
|---|---|---|
| <game> | <video URL with t=, or breakdown URL> | <one line> |

## What makes it good (measured)
Timing (frames @60): … · Shape: … · Layers: … · Colour/value: … · Motion: … · Sound: … · Gameplay: …

## In our style
<reference element> → <our version>

## Checklist (a PR passes when all are true)
- [ ] …
```
