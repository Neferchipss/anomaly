# D-009 Research: Grapple landing and the boss climb

Stage 2 of council D-009, task #765. **Facts and options only, no recommendation** (`swarm/COUNCIL.md`). Question and constraints: [brief.md](brief.md).

**How to read the sources.** Every external claim has a link. *(fetched)* = the page was read by this task through a page fetch (a summarising reader, so quotes are short). *(search result)* = only the search listing was seen. *(not found)* = the page was read but says nothing on the point. Lines marked **Repo baseline** come from the brief or `design/DESIGN.md`, not from outside sources. The critic's own file (`critic-grapple-movement.md`) is not in the repo, so its findings are checked only through the brief's quotes.

## 0. Re-check of the critic's cited sources

| Critic claim (brief, starting sources) | Source checked | Result |
|---|---|---|
| Titanfall 2 grapple speed carries into jumps and wallruns (Prima guide) | [Prima eGuide, Pilot fundamentals](https://primagames.com/eguides/titanfall-2-eguide/multiplayer/pilot-fundamentals) | **Partly confirmed** *(fetched)*. The guide says sliding "is an excellent way to maintain momentum upon landing from a jump or wallrun" and that skipping (jumping again as the feet near the ground) "will preserve whatever speed you've built up". Its grapple text covers attaching to Titans and Pilots, **not** grapple speed carrying on. The grapple-specific claim comes from the [Titanfall wiki, Grapple](https://titanfall.fandom.com/wiki/Grapple) *(fetched)*: jumping as the grapple hits leaves you airborne "and already moving"; slinging over the point gives "greater speed". No numbers anywhere. |
| ULTRAKILL slide-jump momentum (Ultrakill Wiki, speedrun.com notes) | [Ludo.guide, slide jumping](https://www.ludo.guide/guide/ultrakill/slide-jumping-momentum) *(fetched)*; [ULTRAKILL wiki, Hookpoint](https://ultrakill.wiki.gg/wiki/Hookpoint) *(fetched)* | **Confirmed, qualitatively.** Slide then jump "in quick succession" chains high speed; no window, cap or number given. The more relevant find is the hookpoint rules (section (a) table). speedrun.com movement posts were listed but not opened *(search result)*. |
| DOOM Eternal air-time anchors: monkey bars and double-jump refills (TrueAchievements, gamepressure) | [GamePressure, remote ledges](https://www.gamepressure.com/doom-eternal/remote-ledges-how-to-get-to-them/zfd155) *(fetched)* | **Confirmed.** Grabbing a bar "resets your other moves", so you can double jump again after it; yellow orbs refill the double jump mid-flight. The page does not say whether bars keep momentum. TrueAchievements walkthrough was listed, not opened *(search result)*. |
| Sekiro hang/swing traversal | [Fextralife, Grappling Hook](https://sekiroshadowsdietwice.wiki.fextralife.com/Grappling+Hook) *(fetched)* | **Not confirmed for hanging.** Most markers pull Sekiro onto the point (he lands on it); some launch him forward in the facing direction; he can be hit during the pull; some bosses become grapple targets. The page has no hang state and no momentum rule. |
| Attack on Titan-style swing | none read | **Not checked**: no source opened this round (gap). |
| Just Cause 3 grapple momentum | [GamePressure, JC3 grappling hook, parachute and wingsuit](https://www.gamepressure.com/justcause3/grappling-hook-parachute-and-wingsuit/z58256) *(fetched)* | **Confirmed.** Opening the parachute or wingsuit partway through a retract adds height or a "strong speed boost"; hooking objects ahead while low restores wingsuit speed, so chained grapples keep you airborne. |
| Dishonored grapple-style momentum (Blink) | [GameSkinny, Blink](https://www.gameskinny.com/opinion/blink-fast-how-dishonoreds-movement-creates-fluidity/) *(fetched)* | **Not found.** The article covers Blink between high points (bookshelf to chandelier) but says nothing on momentum or hovering. Blink is a teleport, not a rope. |

Games added beyond the critic's list: **DOOM Eternal's Meat Hook**, **ULTRAKILL hookpoints**, **Halo Infinite's Grappleshot**, **Apex Legends** (slides and Pathfinder), **Ghostrunner**, **Sekiro's Divine Dragon fight**, **DOOM Eternal's Icon of Sin arena**.

---

## (a) Landing momentum

**Repo baseline.** Exit speed `0.6 x d / T x 0.8` with `T = clamp(0.5 x d/15, 0.25, 0.65)`: 5 m pull 9.6 m/s, 10-19.5 m 14.4 m/s, 25 m 18.5 m/s; run speed 10.5 m/s. On landing, ground decay removes everything above run speed in 0.35 s. Arrival hop 4 m/s at g = 28, about 0.29 s of air. Early release (`jump` after 0.15 s) keeps velocity plus 5 m/s up. No slide or bunny-hop rule.

| Game | What happens to speed after a grapple or a landing | Numbers found | Source |
|---|---|---|---|
| **Titanfall 2** | Speed is kept by not touching the ground for long: slide on landing (crouch while falling), or "skip" (jump again as the feet near the ground). A grapple you jump out of leaves you airborne and already moving; slinging over the point adds speed | none; slide boost has about a 3 s cooldown (speedrun glossary) | [Prima](https://primagames.com/eguides/titanfall-2-eguide/multiplayer/pilot-fundamentals), [Titanfall wiki](https://titanfall.fandom.com/wiki/Grapple), [TF2SR glossary](https://tf2sr.github.io/TF2SR-Wiki/docs/knowledge-base/glossary/TITANFALL%202%20Speedrun%20Glossary) *(fetched)* |
| **ULTRAKILL** (hookpoints) | Two kinds of point by colour: **green** pulls you in and you "lose all previous momentum", then a light upward push; **blue** keeps your momentum and flings you through like a slingshot | a hookpoint within 4.5 units can't be hooked | [ULTRAKILL wiki, Hookpoint](https://ultrakill.wiki.gg/wiki/Hookpoint) *(fetched)* |
| **ULTRAKILL** (slide jump) | Slide then jump quickly chains speed; ramps add more | none | [Ludo.guide](https://www.ludo.guide/guide/ultrakill/slide-jumping-momentum) *(fetched)* |
| **Apex Legends** | Ground friction is "the main source of deceleration"; jumping out of a slide keeps momentum longer than out of a sprint; bunny hops keep horizontal speed by limiting ground contact; Pathfinder's hook launches you when it disconnects if you aim away from it | walk 3.8, sprint 5.7 m/s; slide about 1 s on flat ground before slowing | [Apex wiki, Movement](https://apexlegends.fandom.com/wiki/Movement) *(fetched)* |
| **DOOM Eternal** (Meat Hook) | Pulls you to a demon and lets you swing in an arc; a double jump or dash while hooked cuts the rope. Shipped with a frame-rate-based acceleration bug ("yeethooking") that gave large speed boosts | no pull speed given; Quick Hook cuts the cooldown 25% | [DoomWiki, Super shotgun / Meat hook](https://doomwiki.org/wiki/Meat_hook), [PC Gamer](https://www.pcgamer.com/au/doom-eternal-gameplay-video) *(fetched)* |
| **Ghostrunner** | The pull is the same whatever speed you enter it with; speed comes from slides on slopes and jumping out of a slide | none | [Prima, Ghostrunner movement](https://primagames.com/gaming/ghostrunner-movement-guide) *(fetched)* |
| **Just Cause 3** | Momentum from the retract feeds the parachute or wingsuit if opened partway through | about 50 m gained per wingsuit-parachute cycle (guide's figure) | [GamePressure, JC3](https://www.gamepressure.com/justcause3/grappling-hook-parachute-and-wingsuit/z58256) *(fetched)* |

**Patterns visible across these games**
1. **Speed is kept by avoiding friction, not by slowing the decay.** Titanfall 2, Apex and ULTRAKILL all keep speed through an input at or before landing (slide, skip, hop). None of the sources describes a longer ground decay as the tool. This maps to the brief's "momentum hop" option; a longer decay is the brief's other option and has no direct reference here.
2. **The designer chooses per point whether momentum survives.** ULTRAKILL ships both: green points kill momentum, blue points keep it. That is a level-design lever rather than a global rule.
3. **The timing is felt, not shown.** Titanfall's skip and ULTRAKILL's slide jump give a sound or visual cue on success (Ludo.guide mentions a "whoosh"); no source gives a window length. The critic's 0.15 s window has no outside source.

**What to steal:** a landing input that keeps speed (Titanfall skip, Apex slide-jump); a clear success cue; per-point choice of keep or kill (ULTRAKILL blue and green).

**What to avoid:** acceleration tied to frame rate (DOOM Eternal's yeethook bug); a carry rule that compounds every landing into ever more speed (Titanfall needs a slide-boost cooldown of about 3 s to limit this).

---

## (b) The boss Climb phase

**Repo baseline.** 8 hooks on one ring at r 25.5 m, y 10, hanging from a girder with no collision, 3.5 m above the gallery (r 22-29, y 6.5). Core Valves at the centre, 9-11 m up, so a rim hook is 20 m or more from them; volley full damage to 8 m. Phase 2 slag floods the floor ("stay on hooks and catwalk"). No hang state; the 2 s lock stops ping-ponging two hooks. Phase 3 cable anchors at y about 16.5-20 need hook then blast jump, with about 0.3 s of hop after arrival. DESIGN's valve answer today: "grapple to a 10 m hook, satchel blast-jump over the petal ring, pistol or volley down".

| Game | How the fight brings the player to the weak point | Source |
|---|---|---|
| **Sekiro, Divine Dragon** | The arena's trees: after each gale knockback you run back, and **some trees crackle with electricity**; grappling to those charges you with lightning, which you then send into the dragon. The grapple targets that matter are marked by the fight itself, and they change during it | [GamesRadar](https://www.gamesradar.com/au/sekiro-divine-dragon-boss-guide/) *(fetched)*; number of trees not stated |
| **Sekiro** (general) | Some bosses become grapple targets themselves to close gaps or dodge | [Fextralife](https://sekiroshadowsdietwice.wiki.fextralife.com/Grappling+Hook) *(fetched)* |
| **DOOM Eternal, Icon of Sin** | Jump pads launch you to the arena edges and into the air for a better angle on the body parts; a bar-jump route reaches a soulsphere; a catwalk is cover from the late meteor rain. Damage is dealt from the floor and the edges, not by climbing onto the boss | [DoomWiki, Icon of Sin](https://doomwiki.org/wiki/Icon_of_Sin_(Doom_Eternal)) *(fetched)* |
| **DOOM Eternal** (levels) | Monkey bars reset the double jump and dash after a grab, extending flight; yellow orbs refill mid-air | [GamePressure](https://www.gamepressure.com/doom-eternal/remote-ledges-how-to-get-to-them/zfd155) *(fetched)* |
| **ULTRAKILL** | Hookpoints sit in boss levels (the wiki names 4-4, 7-S, P-2) but their role in each fight isn't described; yellow hookpoints trigger platforms or gates | [ULTRAKILL wiki](https://ultrakill.wiki.gg/wiki/Hookpoint) *(fetched)* |
| **Halo Infinite** | 343 removed many ramps and lifts so the Chief grapples instead of "standing on a slowly-moving metal platform"; early levels had floor panels removed to teach it | [Game Developer, Grappleshot](https://www.gamedeveloper.com/design/here-s-how-the-grappleshot-gave-new-power-to-halo-infinite-s-master-chief-) *(fetched)* |

**What these show, against the critic's three options**
- **Inner hooks that appear in the phase** (critic option a) match Sekiro's Divine Dragon most closely: the fight itself marks new grapple targets. ULTRAKILL's yellow hookpoints show the reverse use (a hook that spawns a platform).
- **A hang state** (option b): no source found a hang or dangle on a pull-style hook. Sekiro lands you on the point; Titanfall and Apex swing you only while the rope is attached. DOOM Eternal's monkey bars are the nearest thing: a short contact that buys more air rather than a hold.
- **Perches or bars** (option c): DOOM Eternal's bars (reset moves on contact) and the Icon's jump pads (launch to an angle) are the two references; neither keeps you still in the air.
- DOOM Eternal's biggest boss is fought from the ground and edges with launches for angle; no source found a shooter where the player climbs to a boss's central weak points by hooks alone.

**What to steal:** phase-marked grapple targets (Divine Dragon); a contact that refreshes air moves (DOOM monkey bars); a launch for angle rather than a perch (Icon jump pads); a safe overhead structure as cover (Icon catwalk).

**What to avoid:** a weak point reachable only from a spot with no way back to the floor plan; a hook layout that only moves the player along the rim (the repo case); for Halo-style grapple-everywhere freedom, the map-escape risk below.

---

## (c) Skyline air time

**Repo baseline.** About 0.55-0.95 s of air per grapple (pull 0.25-0.65 s plus hop about 0.29 s). Comet fires on grapple landings, which happen on 6-10 m perches; Hawk and Hang Time have under a second per grapple unless early release is used (`grapple_early_release_lift_mps = 5`). Crusher Pit (L2 A1) has hooks at y 2.6.

| Game | How air time is extended or made useful | Source |
|---|---|---|
| **DOOM Eternal** | Bars and yellow orbs refill the double jump and dash in flight, so one launch can chain into several air moves | [GamePressure](https://www.gamepressure.com/doom-eternal/remote-ledges-how-to-get-to-them/zfd155) *(fetched)* |
| **Just Cause 3** | Chaining grapples and opening the chute or wingsuit mid-retract keeps you up indefinitely | [GamePressure, JC3](https://www.gamepressure.com/justcause3/grappling-hook-parachute-and-wingsuit/z58256) *(fetched)* |
| **Titanfall 2** | Jumping at the moment the grapple lands leaves you airborne; you can double jump during the grapple | [Titanfall wiki](https://titanfall.fandom.com/wiki/Grapple) *(fetched)* |
| **Ghostrunner** | One air dash per jump, reset by touching a wall or the ground; it slows time while held | [Prima, Ghostrunner](https://primagames.com/gaming/ghostrunner-movement-guide) *(fetched)* |
| **ULTRAKILL** | Green hookpoints end with a light upward push (a small fixed lift, like our arrival hop); blue points fling you on, keeping air time | [ULTRAKILL wiki](https://ultrakill.wiki.gg/wiki/Hookpoint) *(fetched)* |

**What these show**
- Air time is usually extended by a **refill on contact** (DOOM bars, Ghostrunner walls) or a **second input during the pull** (Titanfall jump, JC3 chute), not by longer pulls.
- Where the landing should happen inside a fight, the references put the anchor near the enemies: DOOM's Meat Hook and Halo's Grappleshot both pull you to an enemy or to terrain near it. That matches the brief's "low hooks so grapple landings end inside the fight" option; Crusher Pit's y 2.6 hooks are the repo's own example.
- Teaching an optional technique with a prompt is allowed under DESIGN's first-use hints (one line, once per save); no outside source found on whether a prompt for a release lift helps.

**What to steal:** a contact that refills air moves; an input during the pull that adds lift (Titanfall jump, our early release); anchors placed where enemies stand.

**What to avoid:** air time with nothing to shoot (the repo's 6-10 m perches away from fodder); a technique that matters only if the player discovers it unprompted.

---

## Pace risks / Exploit risks (what went wrong elsewhere)

| Risk | Where it happened | What happened | Source |
|---|---|---|---|
| **Out of the level with grapple momentum** | Halo Infinite (Warship) | A grapple onto a fusion coil gave enough momentum to clip through the hull, skip a cutscene trigger, and get outside the ship entirely | [Kotaku](https://kotaku.com/clipping-out-of-halo-infinite-s-first-level-requires-lu-1848339737) *(fetched)* |
| **Designers' line on grapple access** | Halo Infinite | 343 removed a grapple point only if it crashed the game, pushed the player out of the play volume, or skipped a progress gate; otherwise odd spots were allowed | [Game Developer](https://www.gamedeveloper.com/design/here-s-how-the-grappleshot-gave-new-power-to-halo-infinite-s-master-chief-) *(fetched)* |
| **Frame-rate-dependent speed** | DOOM Eternal Meat Hook | Hook acceleration was frame-based, so high frame rates gave much more speed; weapon-wheel trick gave large boosts | [DoomWiki](https://doomwiki.org/wiki/Meat_hook) *(fetched)* |
| **Chained speed boosts** | Titanfall 2 | Slide boosts need about 3 s between them (wall contact resets it), the limit on stacking speed | [TF2SR glossary](https://tf2sr.github.io/TF2SR-Wiki/docs/knowledge-base/glossary/TITANFALL%202%20Speedrun%20Glossary) *(fetched)* |
| **Unlimited air** | Just Cause 3 | Chute-wingsuit cycling keeps the player up indefinitely; fine in an open world, a risk in walled arenas | [GamePressure, JC3](https://www.gamepressure.com/justcause3/grappling-hook-parachute-and-wingsuit/z58256) *(fetched)* |
| **Hit during the pull** | Sekiro | The player takes damage during the grapple animation, so a hook into danger is a real cost | [Fextralife](https://sekiroshadowsdietwice.wiki.fextralife.com/Grappling+Hook) *(fetched)* |
| **Arena walls vs carried speed** | Repo | Arena walls are at least 10 m above the highest walkable tier (D-003); levels were built for current speeds (brief) | `design/DESIGN.md` Arena rules *(repo baseline)* |

## Gaps for the proposal stage
- No source gives a timing window for a landing hop or a ground-decay length; the critic's 0.15 s window and 0.6 s decay are its own.
- No source found a hang or dangle state on a pull-style grapple in a shooter.
- Attack on Titan-style swing games, the TrueAchievements DOOM walkthrough and speedrun.com ULTRAKILL notes were not opened.
- Sekiro Divine Dragon: the number of charged trees and how often they change were not found.
- The critic's own file is not in the repo; its numbers are taken from the brief.

— nefer-duet-4 (Claude Opus)
