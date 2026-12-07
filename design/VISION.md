# Vision: NEFER's inputs

Raw inputs from NEFER, kept close to his words. `design/DESIGN.md` and `kb/art-bible.md` are drafted from this file. When this file and the references disagree, **this file wins**.

## Decided (2026-12-06)
- **Genre:** first-person shooter. **Engine:** Godot 4.6.
- **Goal (2026-12-07):** a final, polished, finished game, not a prototype.
- **Levels:** arena fights, like FMF2 and the DOOM games.
- **Balancing:** NEFER delegates numbers and rules for parry, Rage etc. to the orchestrator; proposals live in `DESIGN.md` for his approval.
- **Grapple:** like Sekiro's grappling hook.
- **Satchel charge:** uses ammo.
- **Enemies for now:** melee fodder in 2 variations, 1 brute. Plus 2 more enemies the team will make with AI tools (designs to come).
- **Story:** NEFER will provide it.
- **Final boss: yes**: **the wreck waking up** ("will be super cool for final boss", 2026-12-07). The colossal machine everyone lives around is the last fight.
- **Music:** metal, made with AI tools.
- **Gore:** yes.
- **Controls:** keyboard and mouse first, plus controller support with controller-friendly features like aim assist.
- **Speed:** a combination of FMF2 and DOOM.
- **Difficulty:** a sweet spot between medium and hard.
- **Length: about 20 minutes of gameplay minimum for the whole game, condensed with proper gameplay** (NEFER, 2026-12-07). No filler: every minute is fighting, moving or discovering. Replay value (secrets, modifiers, harder runs) matters more than length.
- **Skill tree:** yes ("we can have skill tree system as well", 2026-12-07). Its contents: council D-005.
- **Fun elements like the LEGO Batman games, but suited to our grim tone instead of the goofy LEGO style** (2026-12-07): the systems (smash-everything, collectibles, secrets, unlockable modifiers), not their look or jokes. Council D-006.
- **"The level design should be meaningful"**, and **"meaningful and well-designed is a standard to follow"** (2026-12-07). See Standards below.
- **Environment concept, 3D** (`art-src/concept/environment/NewConcept.fbx`, notes in `design/refs/env-concept-3d/`): the team's unfinished 3D sketch of the main environment concept. **A concept, not even a blockout; only a starting point** (NEFER). Use it for the idea, mood and the landmark; not as a layout, measurements or assets.
- **Target platform:** desktop (Forward+ renderer). The web build is a quick preview only and may look simpler (2026-12-07).
- **Inspiration:** heavily inspired by *Forgive Me Father 2*: its pace and feel, and its **shading and rendering**. The art style changes to FMF2-like comic-book rendering (this overrides the painterly look in the concept art). Characters, world, weapons and levels stay our own designs from the concept art.
- **Rage system:** there is **no "Seam"**. Ignore that word on the GDD slide. Rage is just Rage:
  - built by accurate weakpoint hits; rewards aggressive, consistent combat;
  - when activated: next shot deals massive damage, a temporary dash unlocks, parry becomes more forgiving, a special ability becomes available;
  - creates short windows where the player overwhelms enemies.
- **Precision combat:** enemies have exposed weakpoints; hitting them gives efficient kills, Rage, and control of high-pressure fights.
- **Movement:** grapple (vertical navigation, quick repositioning, control engagement distance) and satchel charge (blast jump, push enemies away, make space in crowds). Movement is essential to survive dense encounters.
- **Weapon:** one transforming weapon, the **Multi-F Gun**, with three modes: pistol, assault rifle, volley gun. Switching modes is key to handling different enemy types.

## References and what they're for
From the presentation PDF, **only slides 5, 6, 8, 9, 10, 11** are references; the rest of the deck is to be ignored.

| File(s) in `design/refs/` | What it is | Use |
|---|---|---|
| `concept/slide-05-*`, `slide-06-*` | GDD overview: Rage, precision combat, movement, weapon; HUD mock-ups (segmented Rage bar, weapon/ammo panel, health segments, controller button prompt) | mechanics (with the corrections above); HUD layout |
| `concept/slide-09-*` | Environment concept: wasteland scrap settlement around a giant wrecked machine/creature; greybox | world, silhouettes, layout. Shapes and composition, not the painterly rendering |
| `concept/slide-10-*` | Weapon concept: Multi-F Gun, mode sketches, painted render | the weapon's design and modes |
| `concept/slide-11-*` | Character concept: brute silhouettes and line art (centaur-style gunner), its sculpt, the jackal-masked claw enemy | enemy designs |
| `concept/fodder-jackal-*` | Jackal claw enemy: colour concept, parts breakdown, Blender sculpt | enemy design; existing sculpt |
| `moodboard/slide-08-*` (local only, not in git) | Moodboard of zones: Abandoned Outskirts, Outpost 1 (scrappy junkyard, few enemies), Street section, Outpost 2 (militarised, huge fighting area), Inside the Factory (industrial machinery); per-zone colour swatches | zone list and palettes. Contains third-party images: not committed while the repo is public |

- **Damage numbers like Fortnite**: see the damage dealt on hits (2026-12-07).
- **The agents test and balance**, and change things later if anything needs it (2026-12-07): `design/BALANCE.md`.
- **Agents take their own decisions when it makes the work more efficient** (2026-12-07), within the vision, standards and approved rules: `swarm/PROTOCOL.md` → Deciding on your own.
- **Approved** (2026-12-07): `design/DESIGN.md` (pillars, controls, mechanics, pitch) and `kb/art-bible.md`.

## Standards (binding: work that misses one is sent back)
**Level standard: meaningful and well-designed** (NEFER, 2026-12-07). A standard, not a preference: every level and arena must pass it.
- **Meaningful**: every space has a job (teach, test, combine, breathe, reveal); every level tells the world's story through its spaces; the journey leads toward the wreck; every arena has its own identity; secrets mean something.
- **Well-designed**: layouts serve the mechanics (grapple routes, satchel shortcuts, weakpoint sight lines); at least two routes through every arena and no dead-end corners where the player gets pinned; cover that rewards moving, never turtling; spawns out of the player's sight and never behind them without a tell; pickups placed to pull the player through the space; navigation reads through light, colour and the landmark, never arrows; a pacing curve with breathers; greybox playtested before art.

**Quality standard: references first, and it must look good** (NEFER, 2026-12-07). "The VFX needs to look good." Agents don't invent their own version of an effect, sound or look: they find games that do it really well, study what makes them good, and build ours to that quality, similar and adapted to our comic style, never copied. Method: `kb/guides/references.md`; library: `kb/references/`.

## Still to come from NEFER
- More standards (naming, art, code).
- His vision notes beyond the slides.
- Open questions are listed in the chat and will move to `design/DESIGN.md` → Open questions.
