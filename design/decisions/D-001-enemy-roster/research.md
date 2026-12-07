# D-001 Research: the enemy roster

Stage 2 of council D-001 (#31), task #32. Facts and options only, no recommendation (`swarm/COUNCIL.md`). Question and constraints: [brief.md](brief.md).

**How to read the sources.** A plain link means the page was opened and read. *(excerpt)* means only a search-result excerpt was seen: weaker, check it before leaning on it. Lines marked **Our reading** are this author's inference, not a source's claim.

## 1. Enemy roles in arena fights

### Role vocabularies
| Source | Roles it uses |
|---|---|
| [Mike Stout, Trinity 5](https://www.gamedeveloper.com/design/trinity-part-5-setups) | Swarmer (low health, low damage, close), Near (high health, low damage, close), Far (low health, high damage, far), Heavy (high health, high damage, far). A "setup" mixes them on terrain, and each setup should ask the player a question |
| [Level Design Book](https://book.leveldesignbook.com/process/combat/enemy) | Grunt, Squad, Leader (buffs allies), Tank, Swarm, Sniper; compare them on speed / health / range / DPS to find gaps |
| [Bart Vossen, melee combat](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems) | By teaching job: Smasher (easy, fun to kill), Emphasizer (pushes a mechanic), Enforcer (only beatable with one mechanic), Challenger (tests skill) |

### How games fill them
Mapping each game's enemies to the six roles is **our reading**; the behaviour is sourced in the notes below the table and in §4. "None found" means the research turned up no source, not that the game has none.

| Role | DOOM 2016 / Eternal | Forgive Me Father 2 | Ultrakill | Devil Daggers (extra) |
|---|---|---|---|---|
| Fodder | Zombies, Imps | Wretch, Civilians | Filth | no per-role data |
| Flanker / mobile | Prowler, Whiplash | none found | Drone (dives on death) | |
| Anchor | Mancubus, Carcass (blocks) | Brute Patient / Brute Cultist | Swordsmachine, Streetcleaner | |
| Ranged pressure | Revenant, Arachnotron, Cacodemon | Grenadier, Cultist, Liquidator | Stray, Sentry, Virtue (flying) | |
| Support | Archvile (summons, shields others) | none found | none found | |
| Elite | Marauder, Doom Hunter | The Arbiter (boss) | V2 (boss) | |

- **DOOM 2016** had [16 AI archetypes](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-). Ranged demons keep their distance, Pinkies charge, attacks are limited by a token system, and staggered demons can be glory-killed for health, so enemies double as the resource supply.
- **DOOM Eternal** treats enemies as ["chess pieces"](https://en.wikipedia.org/wiki/Doom_Eternal) chosen by weakpoint and attack behaviour. The design intent: ["every gun, upgrade, and demon is meant to have a purpose"](https://www.gamedeveloper.com/design/the-aggressive-resource-management-of-i-doom-eternal-i-); fodder refills ammo, health and armour; the Carcass puts up shields that block paths. A [critic's summary](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s): some chase, some tank, some give ranged support, some fly, some act as a wall.
- The **Archvile** shows itself through [red shields on other demons and is best hit while summoning](https://www.gamepressure.com/doom-eternal/archvile-how-to-easily-defeat-him/zfd164) *(excerpt)*.
- The **Marauder**'s stated job is to [teach weapon swapping and target priority](https://pcgamer.com/doom-eternals-director-says-the-marauder-is-good-actually) *(excerpt)*.
- **Forgive Me Father 2** ([creature list](https://gamepretty.com/forgive-me-father-2-all-creatures-encyclopedia-diabolica/), dated Oct 2023, so likely the early-access roster): Wretches slash in groups; Brutes rush and maul; Civilians and Liquidators shoot at range; the Grenadier leaves lingering explosions; the Mimic poses as an explosive prop and suicide-attacks; the Cultist fires a shotgun-like laser. The [store page](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) says enemies evolve into more twisted forms of themselves.
- **Ultrakill** ([enemy list](https://ultrakill.wiki.gg/wiki/Enemies)): Filth are fragile swarmers, Strays lob projectiles, all Swordsmachine attacks are parryable, Drones dive on death, the Sentry plants its legs and charges a perfectly accurate shot.
- **Devil Daggers** ([article](https://en.wikipedia.org/wiki/Devil_Daggers)): more threatening creatures with different behaviour appear as a run goes on.

### Combining
- Mixed groups should force new plans: a tactic that beats each type alone should work less well against the mix ([Level Design Book](https://book.leveldesignbook.com/process/combat/enemy)).
- Example setup: two Near enemies on the floor backed by two Far enemies on ledges ([Stout](https://www.gamedeveloper.com/design/trinity-part-5-setups)).
- In melee games, a near ring attacks while a far ring only harasses, so not everything hits at once; attacks come roughly every 2 to 3 s ([Vossen](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)).

## 2. Readability at speed

### Silhouette
- Each type should be identifiable by silhouette at [mid-range, about 10 m or more](https://book.leveldesignbook.com/process/combat/enemy), with details and animation that show state, intent and weakness.
- Team Fortress 2 built its nine classes around distinct silhouettes, with value contrast inside each figure ([Mitchell et al.](https://www.cs.princeton.edu/courses/archive/fall07/cos597B/papers/mitchell-team-fortress.pdf)) *(excerpt)*.
- DOOM Eternal is criticised for [samey fodder silhouettes](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s), and for a heavy (Prowler) that looks like a mix of two lighter enemies.

### Tells
- The player has to know the attack is coming. Melee: a long wind-up pose. Projectiles: stacked cues (animation, particles at the muzzle, charge sound, flash) ([Stout, telegraphing](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing)). Stronger attacks usually get clearer tells ([Vossen](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)).
- **Colour code for parry:** Ultrakill flashes [yellow for parryable, blue for not](https://ultrakill.wiki.gg/wiki/Parrying), with different spark shapes for melee and ranged, plus sound.
- **Pose tells:** the [Filth](https://ultrakill.wiki.gg/wiki/Filth) readies a lunge while staring at you; the [Stray](https://ultrakill.wiki.gg/wiki/Stray) raises its right hand and charges the orb (shooting the charging orb kills it).
- **Glow + sound:** the [Virtue](https://ultrakill.wiki.gg/wiki/Virtue) gives a wind-up sound and pink glow, then a marker tracks the player about 3 s before the beam.
- The Marauder's opening is signalled by [green-glowing eyes](https://gameranx.com/features/id/194847/article/doom-eternal-the-best-way-to-beat-every-monster-bestiary-weaknesses-guide/).
- Sekiro flags unblockable attacks with a large "danger" kanji; some players say [the symbol covers the animation](https://steamcommunity.com/app/814380/discussions/0/1771511442689734855) they need to read.
- Eternal sped attacks up but kept [a strong tell](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) on purpose.

### Sound and off-screen
- Devil Daggers gives [every enemy a unique continuous noise](https://en.wikipedia.org/wiki/Devil_Daggers), so players know what is coming and where, even unseen.
- Hits from off-screen feel especially unfair in first person; melee designers aim for enemies to [almost never attack from off-screen](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems).
- If a new behaviour or immunity exists, give it its own feedback (e.g. a different hit sound) ([Harvey Smith](https://www.gamedeveloper.com/design/designing-enemies-with-distinct-functions)).

## 3. How many types, and how they're introduced

| Game | Length | Roster | Source |
|---|---|---|---|
| Post Void | 11 levels; runs often under 5 min | later levels add new enemy types; no total given | [review](https://geektogeekmedia.com/geekery/reviews/post-void-switch-review/) |
| Ultrakill, early levels | 3 to 15 min per level ([wiki](https://ultrakill.wiki.gg/wiki/Levels)) | debuts: 0-1 Filth + Stray, 0-2 Swordsmachine, 0-3 Schism, 1-1 Drone, 1-2 Streetcleaner ([wiki](https://ultrakill.wiki.gg/wiki/Enemies)) | |
| Forgive Me Father 2 | [about 6 h](https://comicbook.com/gaming/review/forgive-me-father-2-review) | 10 entries in the early list above | |
| DOOM 2016 | [about 12 h](https://comicbook.com/gaming/news/doom-eternal-how-long-to-beat-campaign-story-length) | [16 AI archetypes](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-) | |
| DOOM Eternal | [up to about 22 h](https://www.windowscentral.com/doom-eternal-takes-roughly-18-22-hours-complete) (headline) | [more than 24](https://gameranx.com/features/id/194847/article/doom-eternal-the-best-way-to-beat-every-monster-bestiary-weaknesses-guide/) | |
| Ultrakill, whole game | 33 main levels so far | [44 enemies including bosses](https://ultrakill.wiki.gg/wiki/Enemies) | |

No source found gives a "right" number of types for a 20-minute game.

**Introduction patterns**
- Ramp: teach each alone, then combine, with rests before adding a new one: [A, B, AB, rest, C, AC, BC, rest, ABC](https://www.gamedeveloper.com/design/trinity-part-7-ramps-part-2).
- Let the player [watch a behaviour safely](https://www.gamedeveloper.com/design/designing-enemies-with-distinct-functions) before it threatens them.
- Easy "smashers" come first; enemies built around a mechanic come [after that mechanic is taught](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems).
- Variants stretch a roster: God of War 3 had [plain, shielded and armoured skeletons](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems).
- Counter-example: Eternal's [tutorial popups and slow opening](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s) were criticised (we have no tutorial screens by design).

**What our documents currently say** ([DESIGN.md](../../DESIGN.md), draft until the vote)
- Five types in about 20 min, with something new every ~2 min.
- Fodder A in level 1, B in level 2, Brute in level 3, both AI enemies in level 4 (about 10.5 min in); level 5 adds no enemy.
- **Mismatch:** the draft's best answer to the Jackal variant is the volley gun, but the variant arrives in level 2 and the volley gun unlocks in level 3.

## 4. Weakpoints

| Example | Where / how shown | What it changes | Source |
|---|---|---|---|
| Mancubus | arm cannons | breaking them disables the flamethrower and weakens the blasters | [guide](https://gameranx.com/features/id/194847/article/doom-eternal-the-best-way-to-beat-every-monster-bestiary-weaknesses-guide/) |
| Revenant | two shoulder launchers | removes lock-on rockets | same guide |
| Arachnotron | back turret | removes the turret | same guide |
| Doom Hunter | its sled | removes rockets and shield | same guide |
| Maykr Drone | head only | headshot drops resources | same guide |
| Streetcleaner | fuel tank on its back | one hitscan hit detonates it, instant kill; you must get behind it | [wiki](https://ultrakill.wiki.gg/wiki/Streetcleaner) |
| Filth | head | double damage, no new behaviour | [wiki](https://ultrakill.wiki.gg/wiki/Filth) |
| Devil Daggers | red crystals on the body | marks where to shoot | [article](https://en.wikipedia.org/wiki/Devil_Daggers) |
| FMF2 Wretch | head | a headshot sometimes revives it with a new head | [list](https://gamepretty.com/forgive-me-father-2-all-creatures-encyclopedia-diabolica/) |
| FMF2 Liquidator | suit | breaking it turns a shooter into a tough melee monster | same list |

**Options, as seen above**
1. **Damage bonus** (head): rewards aim, changes nothing else.
2. **Disarm** (cannon, launcher): removes an attack; the player chooses between disarm now or kill now. Eternal's weakpoints mainly [reduce threat rather than speed up the kill](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s).
3. **Detonate** (tank): instant kill, usually behind a positioning cost.
4. **Transform** (suit): breaking it swaps behaviour; can make things worse, so the order of kills matters.
5. **Protected** (shields; [Eternal's shield soldiers and Marauder](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s)): the player must get around or break the guard.
6. **Timed** (open only during an attack or after a parry).

Criticism to know: Eternal's weakness system was later called [restrictive, forcing one way to beat enemies](https://en.wikipedia.org/wiki/Doom_Eternal) (from the page's reception section, read only as a summary).

**Our reading:** our rules already give every weakpoint ×2.5 damage and Rage, so option 1 comes free; options 2 to 6 are what can make five enemies feel different. The draft's Brute tank is the Streetcleaner idea at heavy tier.

## 5. Options for the two AI-made enemies

**Already covered by the fixed three** (**our reading**, assuming the draft behaviour): swarm melee (Jackal Claw), fast flanking leap (variant), slow high-health anchor with mid-range bursts and a close stomp (Brute). **Not covered:** a fragile high-damage ranged threat (Stout's "Far"), anything airborne or perched, area denial, anything that changes other enemies.

| Role option | What it forces | Likely tools / mode (**our reading**) | Precedent | Cost or risk (**our reading**) |
|---|---|---|---|---|
| Flyer | look up, track, leave the floor | grapple, pistol / AR | Virtue | needs flight movement; own rig; hard to read against sky |
| Sniper on a perch | break line of sight, close distance | grapple to it, pistol | Sentry | simple AI; instant unseen hits drew [a FMF2 critic's complaint](https://comicbook.com/gaming/review/forgive-me-father-2-review) |
| Lobber / area denial | keep moving off safe spots | satchel, parry the lob | FMF2 Grenadier | arcs and ground effects must read clearly |
| Marked-projectile caster | parry at range | parry reflect | Stray | overlaps the Brute's parryable shot |
| Shield bearer | get above or behind | satchel, blast jump, volley | Eternal shield soldier | overlaps the Brute if both are slow and frontal |
| Buffer / healer | priority target in a crowd | grapple dive, pistol | [Level Design Book's "Leader"](https://book.leveldesignbook.com/process/combat/enemy) | needs a visible link to its targets; interacts with every type |
| Summoner / spawner | kill the source | AR vs. spawns, Rage shot | [Eternal's Archvile](https://www.gamepressure.com/doom-eternal/archvile-how-to-easily-defeat-him/zfd164) *(excerpt)* | can stretch fights past the 1.5 to 3 min arena budget |
| Exploder / mimic | spacing, shoot early | AR / pistol, chain into crowd | FMF2 Mimic | third melee-ish body next to two fodder |
| Melee duelist elite | parry timing, mode switching | parry, volley | Marauder | Eternal's Marauder is criticised as [a minigame apart from the fight](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s) |

Pairing axes a proposal can vary: air vs. ground, far vs. mid range, direct threat vs. force multiplier, answered by movement vs. by aim.

## 6. What to avoid
- Variety by stats only: [faster and tougher alone adds no new thinking](https://www.gamedeveloper.com/design/designing-enemies-with-distinct-functions).
- [Redundant enemies without a clear purpose](https://book.leveldesignbook.com/process/combat/enemy).
- Silhouettes that [blur between tiers](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s).
- Overload: a FMF2 critic says it often [stacks the deck against the player](https://comicbook.com/gaming/review/forgive-me-father-2-review), with snipers that track through walls and kill instantly, and calls combat overly punishing and a little repetitive.
- Many attackers [striking at once](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems) or from off-screen.
- Dropping a [duel-style boss into ordinary fights](https://en.wikipedia.org/wiki/Doom_Eternal) (GamesRadar's complaint, read only as a summary).

## Gaps
- DoomWiki refused automated reading; DOOM details rest on the guide, interviews and criticism above.
- No reliable Forgive Me Father 2 roster for the released game, or its introduction order.
- No developer source on enemy count for a very short campaign.
