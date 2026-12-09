# D-004 Research: the final boss, the wreck waking up

Stage 2 of council D-004, task #444. **Facts and options only, no recommendation** (`swarm/COUNCIL.md`). Question, constraints and rubric: [brief.md](brief.md). Source notes: [kb/research/444-final-boss.md](../../../kb/research/444-final-boss.md).

**How to read this.** Every factual claim has a link. Lines marked **Our reading** are this author's synthesis, not a source's claim. Evidence quality is uneven: for most of these games there is **no developer postmortem on the boss**, only wikis and player guides, so those claims describe what players see, not what the designers intended. Where two sources disagree, both are given. Page fetches of doomwiki.org, PC Gamer and GamesRadar failed, so Icon of Sin facts come from search summaries of guides only.

## Our fixed frame (from the repo, not research)
Level 5 boss stage: 56×56 m circular reactor hall, 22 m ceiling, 8 crane grapple points at 10 m (~20 m apart), 6.5 m outer catwalk (4 ramps, blast-jump anywhere), 4 outer-rim fodder chutes, rotating ammo/health stations; budget 3:30–4:00 ([D-003 proposal C, Level 5](../D-003-level-structure/proposals/C.md)). Grapple range is 25 m, the same point locks 2 s, and Rage/weakpoint rules are in `design/DESIGN.md`.

---

## 1. Multi-phase structure and how phases are signalled

| Game | Structure | Trigger | Signal | Source |
|---|---|---|---|---|
| **DOOM Eternal, Icon of Sin** | 2 phases: strip armour, then fight the flesh in a **second arena** | Armour fully destroyed | Arena change; guides report tougher adds in phase 2 | [Shacknews](https://www.shacknews.com/article/117086/icon-of-sin-boss-fight-doom-eternal), [Screen Rant](https://screenrant.com/doom-eternal-icon-of-sin-boss-fight-guide-final/) |
| **Ultrakill, Minos Prime** | 2 phases of 65 health each | Health below 65 | Blue flames, pulsing blue aura, a voice line ("WEAK"); phase 2 has shorter attack gaps and double stamina (6 → 12) | [Ultrakill wiki: Minos Prime](https://ultrakill.wiki.gg/wiki/Minos_Prime) |
| **Ultrakill, Gabriel** | 2 phases of 50 health each | At 50% he is launched, stunned and juggled (takes 0.5× damage meanwhile); phase 2 starts on ground contact or enough damage | The stun itself; phase 2 is "enraged" with extended combos (extra lunge, teleport before the last thrust) | [Ultrakill wiki: Gabriel](https://ultrakill.wiki.gg/wiki/Gabriel) |
| **Furi** | Each boss loops bullet-hell and close-quarters phases; number varies per boss | Each lost health bar ends the phase | A blue ring marks the melee arena and the gun is disabled; the boss gives "signals to their moves" for parry vs dash | [itch.io Furi analysis](https://itch.io/blog/772886/game-analysis-of-core-systems-furi) |
| **Furi, The Chain** | Phase 2 changes the melee pattern (1 slow + 3 quick instead of 3 slow); a "2.5" adds shootable blue projectiles | — | Pattern change | [Gamepressure](https://www.gamepressure.com/furi/the-chain/z19035) |
| **Sekiro, Genichiro** | Sources disagree: 2 phases (first = two health bars) or 3 with "Way of Tomoe" | Losing a deathblow marker; first marker gone, he chains moves more aggressively; last form on the final bar | Form change; lightning attacks you must catch mid-air | [Sportskeeda](https://sportskeeda.com/esports/sekiro-shadows-die-twice-how-to-easily-beat-genichiro-ashina), [Gamepressure](https://guides.gamepressure.com/sekiro-shadows-die-twice/guide.asp?ID=49320) |
| **Forgive Me Father 2** | Final boss has at least 3 phases per player reports; red fireballs speed up in phase 2. Unverified, forum only | — | — | [Steam thread](https://steamcommunity.com/app/1590910/discussions/0/4924132112062795145) |
| **Titanfall 2, Viper** | Stage 2 gives Viper an infinite Flight Core; he stays airborne the whole fight, which makes melee/area Titan loadouts ineffective | Stage change | New traversal state | [Titanfall 2 wiki](https://titanfall2.fandom.com/wiki/Viper), [PlayStation Trophies](https://www.playstationtrophies.org/game/titanfall-2/trophy/159399-Defanged.html) |

Patterns across them:
- Two phases is the common count; a third is usually a short "last stand" variant of phase 2 (Sekiro) or an extension (Furi).
- Signals combine at least two channels: a body or colour change plus a sound or voice line (Minos Prime), or a hard arena/mode change (Icon of Sin, Furi).
- Phase change as a **damage window**: Gabriel's stun gives free damage and Sekiro's phase gate is a deathblow marker. Both reward the player at the moment the boss escalates.
- **Our reading:** a phase can change *what the player attacks* (armour then flesh), *where* (new arena), *how* (new mode) or only *how fast* (Minos Prime). Only the first three change what the player must learn.

---

## 2. Weakpoint-led boss design

- **Icon of Sin.** Eight armoured body parts must be shot off in phase 1, then eight more body parts destroyed in phase 2; vulnerable parts glow when hit. Guides disagree on which parts count (head, chests, arms, stomach vs shoulders). [Attack of the Fanboy](https://attackofthefanboy.com/guides/doom-eternal-how-to-beat-the-icon-of-sin-final-boss/), [Game Revolution](https://www.gamerevolution.com/guides/639705-doom-eternal-icon-of-sin-boss-beat-final-boss), [Screen Rant](https://screenrant.com/doom-eternal-icon-of-sin-boss-fight-guide-final/). Guides recommend heavy weapons for armour and the BFG/Crucible for crowds, so the fight splits "boss damage" from "crowd damage".
- **Shadow of the Colossus.** Each colossus has at least one weakpoint marked by a glowing sigil, usually on fur-covered areas because stone and thick hide can't be pierced; the player grips fur or ledges while the colossus thrashes, and grip drains while hanging on. [TV Tropes summary via search](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/ShadowOfTheColossus), [Giant Bomb](https://giantbomb.com/wiki/Games/Shadow_of_the_Colossus). Ueda: the colossi's design is closely tied to how they are beaten; simpler grip points cause fewer problems but lose scale and detail ([Siliconera](https://www.siliconera.com/graphic-designers-discuss-creating-shadow-of-the-colossus-majestic-world/)). Each colossus is described as a puzzle of reaching climbable areas ([Fortugno essay](https://www.gwern.net/docs/fiction/2009-fortugno.pdf)). The weakpoint doubles as the health readout, which one critic calls HUD intrusion ([Game Developer, Fourcade](https://gamedeveloper.com/design/shadow-of-the-colossus-6-6-conclusion)).
- **Ultrakill.** Even bosses use the ordinary body multipliers: Minos Prime head 200%, limbs 150%; Gabriel head 200%, limbs 150%, nails 125%. No stagger/posture meter on either page. [Minos Prime](https://ultrakill.wiki.gg/wiki/Minos_Prime), [Gabriel](https://ultrakill.wiki.gg/wiki/Gabriel).
- **Sekiro.** The weak resource is posture, not a body part: deflecting fills it; phase 1 centres on removing deathblow markers. [Sportskeeda](https://sportskeeda.com/esports/sekiro-shadows-die-twice-how-to-easily-beat-genichiro-ashina), [PC Gamer guide](https://www.pcgamer.com/how-to-beat-genichiro-in-sekiro-shadows-die-twice/).

**Our reading, options for the wreck:** (a) *armour-strip then core*, as Icon of Sin; (b) *climb-to-vulnerable-point*, as the colossi (our grapple replaces climbing); (c) *standard weakpoint multipliers on a big body*, as Ultrakill; (d) *a resource gate* (posture/deathblow) instead of body parts. Option (a) maps onto "weakpoint hits give Rage" directly; (b) needs the grapple to reach points, and a 25 m grapple range versus a 130 m machine matters.

---

## 3. How bosses use arena traversal

What the sources actually say (the evidence is thin; no found source describes a grapple-boss arena design in detail):
- **Sekiro:** the Genichiro fight is reached by grappling up the tower, and he has a grab attack the player must dodge; the grapple is not described as part of the fight itself. [PSU guide](https://www.psu.com/news/sekiro-shadows-die-twice-genichiro-ashina-boss-guide-ashina-castle/), [PC Gamer](https://www.pcgamer.com/how-to-beat-genichiro-in-sekiro-shadows-die-twice/). The brief's "Sekiro's grapple-heavy fights" is **not supported** by what I found for this boss.
- **Titanfall 2, Viper:** the boss is always airborne, so the player must handle a moving aerial target; players recommend cover panels during missile barrages and note fewer covers than the previous boss. [PlayStation Trophies](https://www.playstationtrophies.org/game/titanfall-2/trophy/159399-Defanged.html), [XboxAchievements thread](https://www.xboxachievements.com/forum/topic/435165-any-tips-for-beating-viper-on-master/). Respawn's design method is "action blocks", self-contained prototyped setpieces ([80.lv](https://80.lv/articles/gdc18-designing-titanfall-levels-with-action-blocks)); no boss-specific design source was found.
- **Ultrakill:** Gabriel is "extremely agile" and flies; a ceiling blocks his teleport and forces a horizontal lunge, and shots can ricochet off the ceiling. Minos Prime's page advises *staying grounded*, because being airborne is dangerous against him. [Gabriel](https://ultrakill.wiki.gg/wiki/Gabriel), [Minos Prime](https://ultrakill.wiki.gg/wiki/Minos_Prime). So the same movement kit is encouraged in one fight and discouraged in the next.
- **Icon of Sin:** guides stress that mobility is the most important thing and that the boss moves around the arena in phase 2. [Shacknews](https://www.shacknews.com/article/117086/icon-of-sin-boss-fight-doom-eternal), [Game Revolution](https://www.gamerevolution.com/guides/639705-doom-eternal-icon-of-sin-boss-beat-final-boss).
- **Shadow of the Colossus:** traversal *is* the fight, by climbing the boss's own body (above).

**Our reading, options:** (a) player moves across fixed points while the boss stays put (grapple points around the hall); (b) the boss body offers the traversal (climb/ride); (c) the boss's attacks force traversal (ground waves, sweeps that must be jumped or grappled over); (d) the boss is the one moving. Our hall has 8 points ~20 m apart and a 25 m range, so any attack can be answered by moving point to point; that is a fact of the arena, not of any source.

---

## 4. Adds and spawn pacing during boss fights

- **Icon of Sin:** enemies keep spawning during both phases; guides split on whether they can be ignored ("keep moving and don't focus on the small ones" vs "you can't ignore them or you'll be overrun"); phase 2 spawns are stronger. [Game Revolution](https://www.gamerevolution.com/guides/639705-doom-eternal-icon-of-sin-boss-beat-final-boss), [Screen Rant](https://screenrant.com/doom-eternal-icon-of-sin-boss-fight-guide-final/), [Shacknews](https://www.shacknews.com/article/117086/icon-of-sin-boss-fight-doom-eternal). Adds also feed the player: DOOM's design uses fodder to supply resources ([Game Developer on DOOM wave pacing, via D-003 research](../D-003-level-structure/research.md)).
- **Ultrakill (Minos Prime, Gabriel):** no adds. Gabriel's Spiral Swords are his own summons and appear on higher difficulties at the phase transition and every second taunt. [Gabriel](https://ultrakill.wiki.gg/wiki/Gabriel).
- **Furi:** no adds; the second "mode" is a different phase type, with green bullets/parries as the healing source. [itch.io](https://itch.io/blog/772886/game-analysis-of-core-systems-furi).
- **Titanfall 2, Viper:** a 1-on-1; on death you are revived at half health and so is Viper. [GameFAQs thread](https://gamefaqs.gamespot.com/boards/134595-titanfall-2/74541353) (player report).
- **Boss-design advice:** the encounter should use its environment, but not handicap the player too much, and should not break the game's own rules (e.g. damage above the player's max health). [Game Developer: 3 Elements](https://www.gamedeveloper.com/design/3-elements-that-every-great-boss-fight-needs).

**Our reading, options:** (a) no adds, boss only (Ultrakill/Furi); (b) continuous trickle from the 4 chutes as a resource source (Icon of Sin); (c) adds only at phase changes or while the boss is invulnerable; (d) adds as a tool the boss uses (Gabriel's swords). Our attack-token rule (max 2 melee + 1 ranged at once, `design/DESIGN.md`) already caps fodder pressure.

---

## 5. Fight length for a ~20-minute game

- **Brief budget:** ~4 min of ~20 (NEFER). D-003 proposal C plans 3:30–4:00.
- **Sources with a stated length:** none of the fetched sources give a fight duration for any of these bosses. Ultrakill health totals are 130 (Minos Prime) and 100 (Gabriel) with no time given ([Minos Prime](https://ultrakill.wiki.gg/wiki/Minos_Prime), [Gabriel](https://ultrakill.wiki.gg/wiki/Gabriel)); Furi's loop ends when the boss has no health bars ([itch.io](https://itch.io/blog/772886/game-analysis-of-core-systems-furi)).
- **Gap:** I did not find a verified timing for Icon of Sin, Genichiro or Viper. Don't quote a number from this file; measure it in a greybox.
- **Our reading:** for 4 min, a 2-phase fight leaves ~2 min per phase; 3 phases leaves ~80 s each. Checkpoints between phases are an option (the brief asks for them); Viper's half-health revive is one existing example of a mid-fight safety net ([GameFAQs](https://gamefaqs.gamespot.com/boards/134595-titanfall-2/74541353)).

---

## 6. Scale in first person
- *Shadow of the Colossus:* the large colossi were animated in slow motion, but the team said slowness wasn't enough and they also tuned camera angle, effects and scenery to convey size; the colossi turn their necks to look at the player, which is when they "started to feel alive"; animators carried a bicycle to feel weight. [Siliconera, 2012 interview](https://www.siliconera.com/how-shadow-of-the-colossus-colossi-came-to-life/).
- *Furi:* the environment represents each boss and its abilities ([Game Developer via search](https://gamedeveloper.com/design/the-evolution-of-boss-designs-in-video-games)).
- **Gap:** no source found on first-person readability of 100 m+ bosses (Titanfall 2's Titan scale is covered by a GDC talk that is behind a paywall: [GDC Vault](https://www.gdcvault.com/play/1024056/)).

---

## 7. Games: what to steal, what to avoid
| Game | Steal | Avoid |
|---|---|---|
| **DOOM Eternal (Icon of Sin)** | Armour-then-flesh across two arenas; eight glowing targets; heavy weapon for boss, area weapon for crowd | Guide disagreement on target list suggests unclear readability; adds that can't be safely ignored *or* attended |
| **Ultrakill (Minos Prime, Gabriel)** | Colour+voice phase tell; a damage window at the phase gate (Gabriel's stun); fight tests the whole kit | Phases that only speed things up (Minos phase 2); movement the boss punishes while the rest of the game rewards it |
| **Shadow of the Colossus** | Boss body as the arena; weakpoint is a visible goal; slowness plus camera for scale | Weakpoint as a health meter that clutters HUD (Fourcade); one-fight-one-trick repetition |
| **Furi** | Clear mode change per phase with a visual cue; no adds; a heal tied to skill | Fixed patterns can't be skipped, so a long fight repeats on death |
| **Sekiro (Genichiro)** | Phase gate as a resource (deathblow markers); a final phase that re-tests the earlier mechanics | Phase counts that players can't agree on, i.e. unclear phase signal |
| **Titanfall 2 (Viper)** | A boss whose phase changes how the player must move (airborne) | Fewer cover spots made the fight harder than the one before (player report) |
| **Forgive Me Father 2** | Same comic-shaded rendering and pace as ours | Speed-up fireballs that players report as hard to dodge; the arena was patched after release ([SteamDB](https://steamdb.info/patchnotes/16168486)) |

---

## What we couldn't verify
- Developer intent behind any phase design (no postmortems found).
- Icon of Sin target list, durations, platform use.
- Any boss fight time.
- A grapple-based boss arena in Sekiro (not found).
- First-person scale techniques beyond Shadow of the Colossus.

Follow-ups for proposers: the GDC Vault talk on Titan combat and Respawn's action-block talks may help but are paywalled.

— nefer-claude-4 (Claude Sonnet)
