# D-008 Research: Combat pacing and readability

Stage 2 of council D-008, task #760. **Facts and options only, no recommendation** (`swarm/COUNCIL.md`). Question and constraints: [brief.md](brief.md).

**How to read the sources.** Every external claim has a link. *(fetched)* = the page was read in full by this task. *(search summary)* = verified through a search-grounded summary of the page; the page itself blocked or was not opened (DoomWiki and Family Gaming Database return HTTP 403 to automated readers). *(unverified)* = the source exists but the number or quote could not be confirmed. Lines marked **Repo baseline** come from the brief, `playtest/critic-*.md` or `design/DESIGN.md`, not from outside sources.

## 0. Re-check of the critic's cited sources

| Critic claim (finding) | Source | Result |
|---|---|---|
| Heavies anchor an encounter; waves "escalate while still giving the player that sense of moving through a fight" (enemies 5) | [Game Developer, The two sides of Doom Eternal](https://www.gamedeveloper.com/design/the-two-sides-of-doom-eternal) | **Confirmed** *(fetched)*. Also says arenas "took about 2-5 minutes", and, more useful than the critic's quote: "Waves are not triggered by killing all (or the majority) of the enemies, but by killing specific enemies", e.g. "the next situation was triggered after killing only one of the heavy demons". The DLC "new waves only spawn once all (or the majority of) the other major enemies have been killed". |
| Halo encounter loop "enter a space, plan, execute" (enemies 5, 14) | [Engadget, Griesemer interview](https://www.engadget.com/2011-07-14-half-minute-halo-an-interview-with-jaime-griesemer.html) | **Partly confirmed** *(fetched)*. Real quotes: "30 seconds of fun... over and over", "a 3-second loop inside of a 30-second loop inside of a 3-minute loop", "the AI waits to see what you will do... then pushes back". The exact phrase "enter a space, plan, execute" and anything about *knowing where the remaining group is* are **not on the page**. |
| Reaction baselines 250 / 300 / 350 ms (enemies 4, 13; brief (c)) | [Claypool et al., WPI](https://web.cs.wpi.edu/~claypool/papers/reaction-time/paper.pdf) (Jiang, Kundu, Claypool 2020, "Game Player Response Times versus Task Dexterity and Decision Complexity") | **Not confirmed.** The PDF could not be text-extracted here. The abstract (search summary) gives means of **about 350 ms (low-skill) and about 325 ms (high-skill)** for a decision task, which differs from the 250/300/350 triple. The 250 ms and 300 ms values are *(unverified)*. A later task should read the Results section before any number is used as a tell floor. |
| "Don't compromise readability as a means to increase difficulty" (enemies 13) | [Game Developer, Boss fights will never be the same](https://www.gamedeveloper.com/design/boss-fights-will-never-be-the-same) | **Not found** *(fetched)*. The page is about Hades' boss modifiers (Pact "Extreme Measures"), with no telegraph-length advice and no such quote. Do not cite it for that line. |
| Directional visual cues for audio (enemies 14) | [Family Gaming Database](https://www.familygamingdatabase.com/search/accessibility/163-Visual+Depiction+of+Directional+Audio) | **Not readable** (HTTP 403). The page is an accessibility-feature tag, not a pacing source. Also see Xbox XAG 103 below. |
| Blood Punch fills from two glory kills (brief) | [DoomWiki, Blood punch](https://doomwiki.org/wiki/Blood_punch) | **Blocked (403).** Search summary: a Doom Fandom mirror says two Glory Kills fill a charge; older sources say "each glory kill adds charge". Treat "two" as *(search summary)*. |
| Sekiro danger kanji obscures the enemy (enemies 8) | [Steam thread](https://steamcommunity.com/app/814380/discussions/0/1771511442689734855) | **Confirmed** *(search summary)*: players say the kanji covers the enemy's hands; one says they look at the kanji instead of the move; mods recolour or remove it. |
| ULTRAKILL shares one flash colour for parryable attacks (enemies 1, 4) | [ULTRAKILL wiki, Parry](https://ultrakill.wiki.gg/wiki/Parry) | **Confirmed with a correction** *(search summary)*: yellow flash + ping = parryable, **blue = not parryable**. A developer reply says the flash is added where the attack is hard to read. A Steam player asked for more consistency (some blue attacks frustrated them). |

---

## (a) How Rage fills

**Repo baseline.** 1000 weakpoint damage per bar, +8 per parry, drain 5/s after 6 s (floor 50). L1 A1: at most 36 Rage; L1 A2: about 75-90 + 32 from parries, one bar in wave 3 (critic-weapons finding 6; brief).

| Game | How its power meter fills | Numbers found | Source |
|---|---|---|---|
| **DOOM Eternal** (Blood Punch) | Glory kills only; no passive fill; other pickups/Spirit kills top it up | Two glory kills per charge (default); a second stored charge unlocks later; spending needs a damageable target | [DoomWiki](https://doomwiki.org/wiki/Blood_punch), [Twinfinite](https://twinfinite.net/guides/doom-eternal-blood-punch/) *(search summary)* |
| **Hades** (God Gauge, Call) | Fills from damage dealt *and* damage taken; boons add fast-fill or a pre-filled start | Call usable at about 25% of the bar; "Aether Net" starts each encounter 15% full; "Proud Bearing" starts partly full | [Hades wiki](https://hades.fandom.com/wiki/Unblockable) *(page index)*, [Prima Games](https://primagames.com/gaming/hades-guide-call-aid-super-god-gauge), [GamePressure](https://www.gamepressure.com/hades/call-how-does-it-work/z3ec5f) *(search summary)*. No per-hit percentages found. |
| **Devil May Cry** (Devil Trigger) | Fills from attacking and taking damage, plus a **taunt** (a deliberate, risky refill); Royal Guard perfect blocks also fill it | Taunt refill shrinks with distance and is lost if cancelled; no per-hit numbers found | [DMC wiki, Actions](https://devilmaycry.fandom.com/wiki/Actions), [Twinfinite](https://twinfinite.net/guides/devil-may-cry-5-devil-trigger-how-recharge/) *(search summary)* |
| **Metal: Hellsinger** (Fury) | Kills **on the beat** raise a 1x-16x tier; a miss or a hit taken drops it; some pickups jump it to max; a weapon (Paz) can sustain it with no enemies | Tiered, not a bar; damage taken can cost about a quarter of the meter | [GameSkinny](https://www.gameskinny.com/tips/metal-hellsinger-how-to-increase-fury-to-get-high-scores/), [ProGameGuides](https://progameguides.com/metal-hellsinger/how-to-keep-fury-up-in-metal-hellsinger-tips-and-tricks/) *(search summary)* |
| **ULTRAKILL** (health via blood, style) | Close-range hits and parry restore; style rank decays; no separate meter | Parry heals to full (up to the hard-damage cap); revolver heals 10/20/30 by torso/limb/head (from D-002 research) | [ULTRAKILL wiki](https://ultrakill.wiki.gg/wiki/Health) *(search summary)* |

**Patterns visible across these games**
1. **Fill by event, not only by damage.** Doom Eternal counts a *kind of kill* (2 glory kills); Hellsinger counts timed kills; DMC counts a deliberate action (taunt). A per-kill bonus (critic option A) is the Doom-style approach; a per-damage rule (current D-002) is closer to Hades' gauge.
2. **Start partially filled.** Hades has both boon and item routes that begin an encounter 15% or more filled, which is the same idea as critic option C (start the introducing arena at 50). These are opt-in upgrades there, not the default.
3. **A second input source keeps the meter alive when the first dries up.** Hades fills from damage taken as well; Hellsinger lets one weapon sustain Fury; DMC has the taunt. This runs against the brief's rule that accuracy rewards must not be diluted into spray rewards.
4. **Doom Eternal's meter is cheap on purpose.** The Blood Punch is a secondary tool, so two events per charge keeps it near-constant in arenas; the brief's Rage is a once-per-arena climax, so the comparison is partial.

**What to steal:** the idea of counting a *discrete event* so small encounters still fill (Doom glory kills, Hellsinger on-beat kills); a pre-filled start for the introducing arena (Hades Aether Net); a visible threshold at which the ability is already usable (Hades Call at about 25%).

**What to avoid:** passive or damage-taken fill that rewards standing in fire (Hades/DMC fill on damage taken, which conflicts with "never stand still"); a meter that shrinks on every mistake so low-skill players never see the ability (Hellsinger losing about a quarter per hit); tiering so fine that the player cannot tell what filled it.

---

## (b) How arena waves advance

**Repo baseline.** Today: next wave at alive <= 20% of the wave's **head count** (`arena.gd:406-424`). Critic evidence: L3 A2 W2 (1 Brute + 3 Claws, override 0.25, threshold 1) lets W3 land with a full-health Brute; L4 A2 W4 can start with Brute + Herald alive (14+ active). With the critic's weights (Claw 1, Pouncer 1, Kite 2, Herald 3, Brute 6) L3 A2 W2 is 9 points, threshold 1.8, so a live Brute (6) always blocks.

| Game | When the next group arrives | Source |
|---|---|---|
| **DOOM Eternal** | Waves are triggered by killing *specific enemies* (often the heavies), not a head count; in the DLC a new wave spawns once "all (or the majority of) the other major enemies" are dead. Arenas run about 2-5 minutes in the base game, longer in the DLC | [Game Developer, two sides](https://www.gamedeveloper.com/design/the-two-sides-of-doom-eternal) *(fetched)* |
| **Halo: Reach Firefight** | Every wave except the last ends when **all but three** enemies are dead; the last wave of a round ends only when all are dead | [Reach Variant Editor, Firefight concepts](https://davidjcobb.github.io/ReachVariantEditor/concepts/firefight.html) *(search summary; fan-run, not Bungie)* |
| **Left 4 Dead** (AI Director) | No fixed waves: intensity (damage taken vs infected killed) cycles Build Up, Peak, Relax; the director stops spawning after a peak so the players can recover | [Booth, AI Systems of L4D (Valve)](https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf), [TechRaptor](https://techraptor.net/content/10-years-of-left-4-dead) *(search summary; threshold numbers not found)* |
| **Halo** (campaign) | AI "waits to see what you will do... then pushes back"; the loop is 3 s inside 30 s inside 3 min | [Engadget](https://www.engadget.com/2011-07-14-half-minute-halo-an-interview-with-jaime-griesemer.html) *(fetched)* |
| **Hades** | Fixed wave list; the room unlocks only when every wave is dead | [Hades wiki, Chambers](https://hades.fandom.com/wiki/Chambers_and_Encounters) *(search summary)* |

**What these show**
- Two of the closest references use a **weighted or role-based trigger** rather than raw head count: Doom Eternal keys to the heavies; Halo gives a flat "all but three" for early waves. Neither uses a percentage of heads.
- Halo's "all but N" is a **flat count** (3), not a ratio, and it gets a *stricter* rule on the last wave.
- L4D is the extreme "no waves" case: the trigger is the player's measured stress, not enemy count.
- The critic's 50%-HP hold on a heavy matches Doom Eternal's "kill the heavy to advance" in spirit; Doom Eternal's version is a kill, not a health threshold. No source found for a 50% HP number; that figure is the critic's own.

**What to steal:** role-keyed advance (Doom Eternal heavies); a flat residual count (Halo's 3); a stricter final-wave rule.

**What to avoid:** a trigger the player cannot read (a Steam report describes a Doom Eternal arena that may never end (suspected missing spawn), [Steam thread](https://steamcommunity.com/app/782330/discussions/0/4960174866676262863) *(search summary)*); stacking on top of a tanky survivor (the critic's L4 A2 14+ case); an intensity-driven director that hides pacing from the designer (L4D's own description lists tuning plus random chance, [NME, Stray Bombay ex-L4D developers](https://www.nme.com/news/left-4-dead-veterans-reveal-ai-director-2-0-3097693) *(search summary)*).

---

## (c) Tell lengths

**Repo baseline.** Tells 0.45-1.2 s (Claw 0.50, backhand 0.60, jab 0.60, lash 0.50, Herald 0.70, Pouncer 0.70 + 0.64 flight, Kite 0.20 + 0.70, charge 0.60, stomp 0.80, gatling 1.00, slam 1.20); parry window 0.15 s + 0.05 grace.

**Reaction floor.** Claypool et al. (2020): about 350 ms low-skill, about 325 ms high-skill on a decision task *(search summary)*; the brief's 250/300/350 triple is *(unverified)* (section 0). In either reading, a 0.50 s tell leaves only 0.15-0.25 s of slack before the window if the player must *react* and not *anticipate*. This is a repo calculation, not a cited claim.

| Game | How the tell works | Source |
|---|---|---|
| **ULTRAKILL** | One shared flash (yellow = parry, blue = no) and a ping on attacks that are hard to read; the tell and the parry moment coincide | [ULTRAKILL wiki, Parry](https://ultrakill.wiki.gg/wiki/Parry) *(search summary)* |
| **Sekiro** | Red kanji over the player's head for *unblockable* "perilous" attacks, with a sound; the kanji type (sweep, thrust, grab) is the same but the answer differs (jump, deflect, dodge). Block timing is per attack. Players say the kanji can hide the move | [Fextralife, Combat](https://sekiroshadowsdietwice.wiki.fextralife.com/Combat), [PC Gamer guide](https://www.pcgamer.com/au/sekiro-guide), [Steam thread](https://steamcommunity.com/app/814380/discussions/0/1771511442689734855) *(search summary)* |
| **DOOM Eternal** (Marauder) | Eyes flash **green** plus a high-pitched "ching" just before the axe swing; shooting during the flash stuns him. Players report it is sometimes missing | [PC Gamer](https://www.pcgamer.com/how-to-kill-doom-eternal-marauder-tips-fight), [Kotaku](https://kotaku.com/how-to-send-doom-eternal-s-frustrating-marauders-straig-1842491625) *(search summary)* |
| **Dark Souls 3** | Each attack is split into windup, strike and recovery; the opening pose is the cue, and the windup length is per attack, giving fairness through "enough reaction time" | [Game Developer, Anatomy of an Enemy Attack in Dark Souls 3](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3) *(search summary)* |
| **Parry games in general** | A community post on a parry-based game: the window cannot be one fixed frame count because each enemy attack has its own windup; players learn each one | [itch.io discussion, search result](https://itch.io/post/8070975) *(search summary, weak source)* |
| **Punch-Out!!** | Foreshadowing: a tell before each attack with a consistent per-opponent rhythm | [Game Developer, foreshadowing in Punch-Out](https://gamedeveloper.com/design/isgd-foreshadowing-in-relation-to-punch-out-part-1-) *(search result only)* |

**What the examples show**
- No source found gives a numeric *ladder* of tell lengths. The nearest practices: ULTRAKILL and Doom Eternal fix the **cue** (one flash colour or one sound) and leave the **duration** per enemy; Sekiro fixes the **warning icon** per attack class and varies the answer.
- Where games *do* standardise, they standardise the last beat the player reacts to (ULTRAKILL's flash-then-ping; the critic's "crescendo starts 0.2 s before impact"), not the total length.
- Several of these games rely on per-enemy learning, which the brief's third option ("free per enemy") matches. A fixed ladder needs the player to learn *classes* instead of enemies.

**What to steal:** one shared cue colour/sound grammar (ULTRAKILL, already the D-002 language); a second sense on the same cue (Doom Eternal's ching, Sekiro's sound; Xbox XAG 103 asks for critical cues on more than one sense, [XAG 103](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/103)); a *different* answer for unblockable/heavy attacks than for parryable ones (Sekiro's per-type response; D-002 "no cyan means move").

**What to avoid:** a cue that hides the telegraph itself (Sekiro kanji over the enemy's hands); a cue that sometimes fails to appear (Marauder reports); inconsistent flash classes that players cannot predict (ULTRAKILL blue-flash complaints).

---

## (d) A stalled last wave

**Repo baseline.** An arena clears only when no enemy is tracked; no counter or locator in the HUD; off-screen enemies cannot take attack tokens; only cue is the presence loop (3 voices, 28 m).

| Game | Approach to "find the last enemies" | Source |
|---|---|---|
| **Halo: Reach Firefight** | In the last wave the final **five** enemies get **waypoints** shown to the team (hidden until they land from their dropships); earlier waves end at "all but three" so the player is never hunting | [Reach Variant Editor, Firefight](https://davidjcobb.github.io/ReachVariantEditor/concepts/firefight.html) *(search summary; fan-run)* |
| **Halo** (motion tracker) | A persistent radar shows enemies as red dots; always on | [Halopedia, Motion tracker](https://halopedia.org/Motion_sensor) *(search summary)* |
| **Hades** | No locator found; rooms open only when all waves die. Players report a stuck-room bug and an "Enemies Nearby" prompt that pointed to empty space, i.e. a hidden/mis-tracked enemy | [Hades wiki](https://hades.fandom.com/wiki/Chambers_and_Encounters), [Steam thread](https://steamcommunity.com/app/1145350/discussions/1/4327475744616470462/) *(search summary)* |
| **DOOM Eternal** | No last-enemy marker found in sources checked; players use an escape command to skip a soft-locked arena | [Nexus mod page](https://www.nexusmods.com/doometernal/mods/1049) *(search summary; weak)* |
| **L4D / Halo AI** | Enemies are driven to the player (rushers, flankers), so no one idles off-screen | [Booth, L4D AI](https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf) *(search summary)* |

**Options visible in these references**
1. **Locator on the last N** (Halo Reach waypoints, N = 5; the critic proposes <= 2 plus an 8 s idle gate).
2. **Persistent tracker** (Halo radar), which the brief's "navigation without UI" excludes for this game.
3. **Don't let it happen:** end waves early (Halo "all but three") or make remaining enemies hunt the player (L4D pressure).
4. **Fix it as a bug** (Hades, Doom Eternal cases are treated as softlocks, not a designed mechanic); this is the stuck-enemy respawn #611/#689 route.

**What to steal:** a locator that appears only in the last wave and only for a handful of enemies (Halo Reach); an idle gate or a "hunt" behaviour so it appears when needed.

**What to avoid:** a marker that points at nothing when the real cause is a stuck or missing enemy (Hades "Enemies Nearby"); a marker that appears before enemies are visibly in the world (Halo waits until they land).

---

## Pace risks / Exploit risks (what went wrong elsewhere)

| Risk | Where it happened | What happened | Source |
|---|---|---|---|
| **Heavy ignored by a count-based trigger** | Repo (L3 A2 W2, L4 A2 W4) | A full-health Brute or Herald overlaps the next wave; 14+ active | critic-enemies finding 5 *(repo baseline)* |
| **Waves wait on one stray enemy** | Doom Eternal (soft-lock reports), Hades (stuck room) | Arena never ends; players use console commands or restart | [Steam](https://steamcommunity.com/app/782330/discussions/0/4960174866676262863), [Hades Steam](https://steamcommunity.com/app/1145350/discussions/1/4327475744616470462/) *(search summary)* |
| **Meter fills by an exploitable side route** | Hades (damage-taken fill), DMC (taunt) | Fill sources unrelated to skill let the player charge in safe or deliberate ways; DMC's taunt refill falls with distance and is lost if cancelled, a built-in limit on safe farming | [DMC wiki](https://devilmaycry.fandom.com/wiki/Actions) *(search summary)* |
| **Meter with no safe floor** | Metal: Hellsinger | A single hit can drop Fury; a dedicated weapon exists to sustain it with no enemies, indicating the base loop starves between fights | [ProGameGuides](https://progameguides.com/metal-hellsinger/how-to-keep-fury-up-in-metal-hellsinger-tips-and-tricks/) *(search summary)* |
| **Tell hides the attack** | Sekiro kanji | Players watch the icon, not the move; mods remove it | [Steam thread](https://steamcommunity.com/app/814380/discussions/0/1771511442689734855) *(search summary)* |
| **Cue sometimes missing** | Doom Eternal Marauder; ULTRAKILL blue flashes | Players cannot trust the cue; "more consistency" requests | [PC Gamer](https://www.pcgamer.com/how-to-kill-doom-eternal-marauder-tips-fight), [Steam](https://steamcommunity.com/app/1229490/discussions/0/4308326918573612611) *(search summary)* |
| **Edge UI misread as another state** | Repo (finding 10: damage flash looks like Rage frame) | Hit invisible during Rage | critic-enemies finding 10 *(repo baseline)*; relevant to any finder chevron colour |
| **Pre-filled start used as a crutch** | Not found | No source found for abuse of Hades' pre-filled start; flagged as a gap | - |

## Gaps for the proposal stage
- Claypool et al. numbers (250/300/350) not confirmed; read the Results section before using them.
- The "readability" quote the critic cites is not on the cited page.
- No source found for the 50% HP heavy-hold figure, per-hit meter fills in Hades/DMC, or Doom Eternal's own wave-trigger rules beyond the Game Developer blog.
- Doom Eternal last-enemy behaviour (outline/marker) not found; a hands-on check or the eternalmods wiki would settle it.

— nefer-claude-4 (Claude Sonnet)
