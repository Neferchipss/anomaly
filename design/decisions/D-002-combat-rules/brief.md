# D-002 Brief: combat rules (Rage, parry/melee, grapple, satchel, Multi-F modes)

Council decision. Process: `swarm/COUNCIL.md`. Status: **waiting** (run once milestone 1 is playable, so proposals can be judged against a game that moves and shoots; before milestone 2 tasks are planned). Starting point: the orchestrator's draft rules in `design/DESIGN.md` → Signature mechanic, Mechanics, Weapons; a proposal may keep, change or replace them.

## The question
What exact rules for Rage, parry/melee, the grapple, the satchel charge and the three Multi-F modes make fights fast, readable and rewarding, at the default difficulty?

## Hard constraints (NEFER, `design/VISION.md`; not up for debate)
- **Rage**: built by accurate weakpoint hits; when activated the next shot deals massive damage, a temporary dash unlocks, parry becomes more forgiving, and a special ability becomes available. Short windows where the player overwhelms enemies. No "Seam".
- **Grapple** like Sekiro's: to placed grapple points, quick repositioning and verticality.
- **Satchel charge** uses ammo; blast jump, push enemies, make space in crowds.
- **Multi-F Gun**: one weapon, three modes (pistol, assault rifle, volley gun) with a transform.
- Speed between FMF2 and DOOM; difficulty the sweet spot between medium and hard; every hit avoidable with a readable tell.
- Damage numbers like Fortnite; the skill tree (D-005) will upgrade these rules later, so leave headroom.
- Numbers are starting values that the balance loop tunes (`design/BALANCE.md`); proposals argue rules and rough values, not decimals.

## Out of scope
Enemy designs (D-001), skill tree nodes (D-005), level layouts (D-003), art.

## A complete proposal covers
1. **Rage**: how it fills (which hits, how much, decay), activation, duration, the four effects, the special ability (what it is and why), feedback.
2. **Parry / melee**: inputs, windows, what can be parried and how the player tells, rewards, the cost of a miss.
3. **Grapple**: range, targeting, travel, momentum, cooldown, mid-air use, what it can't do.
4. **Satchel**: carry limit, sources, throw/stick/detonate, blast jump strength, damage/knockback, self-damage.
5. **Multi-F modes**: each mode's job, ammo model (per mode or shared), switching cost, how resources push mode switching.
6. **How they combine**: two or three combat loops the rules create (e.g. weakpoint volley → Rage → dash → satchel jump), and the dominant strategy each rule prevents.
7. **Buildability**: what's new code vs. tuning, rough task count per lane.

## Rubric
```json
{ "weights": { "pillars": 3, "fit": 2, "fun": 3, "buildable": 2, "clarity": 1 } }
```

## Starting sources (verify in the research stage)
- DOOM Eternal: resource loop (chainsaw/glory kill/flame belch), the Blood Punch, the Meathook.
- Sekiro: deflect windows, posture, the grappling hook.
- Ultrakill: parry projectiles, style rewards for movement.
- Forgive Me Father 2: its madness meter and weapons.
