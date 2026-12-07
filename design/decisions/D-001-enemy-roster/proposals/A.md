# Proposal A: Five enemies, five different questions: sweep, parry, disarm, look up, cut the link

<!-- Council proposal. Rules: swarm/COUNCIL.md. -->

## The answer in one paragraph
Each enemy asks one question no other asks. **Jackal Claw:** can you thin a crowd? **Jackal Pouncer:** can you time a parry or hit a target in the air? **Brute:** what do you take from it first? **Scrap Kite:** can you look up while the floor is busy? **Herald:** can you stop spraying, aim, and cross the arena? The two new enemies fill the real gaps (height, and an enemy that changes other enemies) without adding more ground damage, and both are built from rigid parts, which makes them the cheapest kind of AI-generated mesh to clean up and animate.

## The details

### Shared rules
- **Amber `#ffb21f` = weakpoint. Cyan `#36f0ff` flash on the attacking limb or projectile = parryable.** No cyan = move. Every attack also has its own sound.
- **Attack tokens:** at most 2 melee attacks and 1 ranged attack running at once; nothing starts an attack from off-screen. Each type has its own looping sound so it can be located unseen.
- Health: fodder / mid / heavy. Numbers are starting points.

### 1. Jackal Claw (fodder A), level 1
- **Role:** the crowd. Pushes the player off their spot; the easy source of Rage.
- **Behaviour:** packs of 4–8, run straight in (a bit slower than the player), spread into a half-ring.
- **Weakpoint:** mask. ×2.5; a mask kill pops the mask and gibs the head.
- **Health:** fodder, ~60.
- **Counter:** assault rifle swept at mask height. Rage Burst or one satchel clears a pack; parry when cornered; grapple out when ringed.

| Attack | Tell | Parry |
|---|---|---|
| Two-swipe claw combo | both piston arms haul back, hiss of pressure, claws flash cyan (~0.5 s) | Yes, each swipe |

### 2. Jackal Pouncer (fodder B), level 2
- **Same base mesh and rig:** the two big shoulder claw-arms come off the backpack harness; two tall pressure bottles stand up from it, above the head; short claws (cut from the existing blades) on the forearms; mane removed. Indigo-violet armour. Silhouette: **slim, with two upright stacks**, against the Claw's wide hunched one.
- **Role:** the interrupter. Punishes tunnel vision on the pack.
- **Behaviour:** 2–3 at a time, circle at 8–12 m, then crouch and leap.
- **Weakpoint:** the back bottles. Hit them while it crouches or flies: the bottle bursts, the Pouncer corkscrews away and explodes (3 m, hurts enemies, never the player).
- **Health:** fodder, ~40.
- **Counter:** at introduction, **parry** the leap (level 2 teaches parry) or **pistol** the bottles mid-air. From level 3 the **volley gun** swats it out of the leap. This fixes the research's mismatch with no change to unlock order: the volley gun is a bonus answer, not the first one. A grapple or a satchel blast breaks its aim (it commits to where you were); Rage Burst knocks it out of the air.

| Attack | Tell | Parry |
|---|---|---|
| Pounce | deep crouch, bottles whistle at rising pitch, claws flash cyan (~0.7 s), then a visible arc | Yes (staggers 1.5 s) |

### 3. Brute (centaur gunner), level 3, second arena
- **Role:** the anchor. Owns a sight line; makes the player choose between disarming and flanking.
- **Behaviour:** walks, turns slowly, holds mid-range; 1 per arena, 2 only in level 5.
- **Weakpoints (both on the existing sculpt):**
  - **Feed drum** (round housing at the shoulder), visible from the front. Breaks after ~400 weakpoint damage: the gatling dies for good and the Brute switches to **charging**. The stump stays amber (×2.5).
  - **Rear tank** (canister on the horse back), seen only from behind or above. Breaks after ~300: blast for ~25% of its health and a 3 s stagger. Stays amber.
- **Health:** heavy, **~1200**. The draft's 600 dies to pistol weakpoint hits in under 3 s; `BALANCE.md` asks for about 6 s.
- **Counter:** **pistol** on the drum from range; **grapple** or blast jump over it and unload the **volley gun** into the tank; a **satchel** under it staggers it; the **Rage shot** breaks either weakpoint outright.

| Attack | Tell | Parry |
|---|---|---|
| Gatling sweep | barrels spin up with a loud whine and glow white-hot (~1 s); the stream sweeps, so cover or strafing beats it | No |
| Barrel backhand (close) | gun arm swings out wide, cyan flash | Yes (stagger opens the drum) |
| Stomp (close, rear half too) | rears up on hind legs, snort (~0.8 s); ground ring: jump or get out | No |
| Charge (after drum breaks) | paws the ground, lowers shoulders (~1 s), straight line; hitting a wall stuns it 2 s, rear tank facing the player | No |

### 4. Scrap Kite (AI-made 1), level 4, first (short) arena
- **Role:** air threat. Makes looking up and taking height matter.
- **Behaviour:** 1–3, drifts at 6–12 m high on a slow orbit, stops to throw. No navmesh needed.
- **Weakpoint:** lift core slung underneath. Destroy it: the Kite drops and crashes, damaging what is under it.
- **Health:** mid, ~150 (two pistol core hits).
- **Counter:** **pistol** at range, or **parry** the harpoon back: it hits the core and brings the Kite down. **Grapple** to a high point to get level with it, or blast jump there with a **satchel**; the **Rage shot** kills in one (Rage Burst only reaches a low Kite).

| Attack | Tell | Parry |
|---|---|---|
| Harpoon throw | stops dead, wings snap wide, winch ratchets, harpoon glows cyan (~0.9 s); slow, visible flight | Yes (reflect) |

**Design brief:** a carrion bird welded out of junk, about 2.5 m wingspan. A flat, wide silhouette: two ragged triangular sail wings on bent rod frames, a small hooked skull-like head, a barbed harpoon on a winch under the chin, and a fat round engine core hanging below the body like a lantern (the amber spot). Rigid parts only: wings hinge at the root, no cloth sim, no skinning. Near-black sails with bone-white ribs and rust joints, so it reads against the orange sky.

### 5. Herald (AI-made 2), level 4, big arena
- **Role:** force multiplier. **Cables itself to up to 3 ground enemies within 15 m; cabled enemies take only 25% body damage (blasts count as body). Weakpoints take full damage.** Spraying stops working; aiming still does.
- **Behaviour:** never more than 1 alive. Walks to stay behind the others, backs away from the player. Cannot cable the Kite.
- **Weakpoint:** the horn crown. Breaks after ~150 weakpoint damage (two pistol hits): every cable snaps, the cabled enemies are staggered 1 s by the feedback shriek, and the Herald can never cable again.
- **Health:** mid, ~220.
- **Counter:** either shoot cabled enemies' weakpoints, or go and kill the source: **grapple** or blast jump over the front line, **volley** or **pistol** the horns. **Rage Burst** snaps all cables for 4 s. Its blast cannot be parried; a melee strike up close does little.

| Attack | Tell | Parry |
|---|---|---|
| Cable cast (no damage) | horns blare one long note; pale violet-white cable whips to each target and stays visible | No |
| Horn blast (player within 4 m) | leans back, sharp inhale through the horns, dust ring (~0.7 s); knockback and light damage | No |

**Design brief:** a gaunt preacher on stilts, about 3.5 m, the **tallest thin vertical** shape in the roster. Two long piston stilts with backward knees, a narrow hunched torso wrapped in stiff bone-white tarpaulin, long arms holding cable spools, and in place of a head a crown of 4–5 mismatched loudspeaker horns (the amber spot is inside the horn mouths). Rigid segments, no soft parts. Bone-white and black with rust, to stand out against olive Outpost 2.

### How they cover each other
| Enemy | Range / height | Speed | Crowd or single | Primary answer |
|---|---|---|---|---|
| Claw | melee, ground | medium | crowd | sweep (AR) |
| Pouncer | mid to melee, leaps | fast | pairs | time it (parry), shoot it airborne |
| Brute | mid, ground, large | slow | single | pick a weakpoint, get behind |
| Kite | far, air | slow drift | few | aim up, reflect |
| Herald | behind the line | slow | the others | change priority, close in |

Pairings that bite: Herald + Claws (spray fails), Brute + Pouncer (can't stare at either), Kite + Brute (grappling high for the tank exposes you to harpoons).

### Three arena setups
| Arena | Waves | Why it's interesting |
|---|---|---|
| **Junkyard pit** (level 2) | 1: 5 Claws. 2: 6 Claws + 1 Pouncer. 3: 4 Claws + 3 Pouncers | Teaches the Pouncer alone-ish, then makes the pack its cover. Parry or AR is a live choice |
| **The Street choke** (level 3) | 1: 6 Claws. 2: 1 Brute + 4 Claws. 3: 3 Pouncers + 4 Claws around the same Brute | First Brute with new volley gun and satchel; Pouncers punish standing at its flank. Claws feed the Rage needed to crack it |
| **Outpost 2 yard** (level 4) | 1: 8 Claws + 2 Kites. 2: 1 Herald + 8 Claws. 3: 1 Brute + 3 Pouncers (+ a Herald if the first is dead). 4: 2 Kites + 6 Claws | Wave 2 shows the cable on harmless fodder first; wave 3 asks whether to dive the Herald past the Brute |

### Every tool matters
| Tool | Where it is the best answer |
|---|---|
| Pistol | Kite core, Brute drum, Pouncer bottles, aiming through a Herald cable |
| Assault rifle | Claw packs |
| Volley gun | Brute rear tank, Pouncer mid-leap, Herald up close |
| Parry | Claw combo, Pouncer leap, Kite harpoon (reflect), Brute backhand |
| Grapple | Above the Brute, level with Kites, over the line to the Herald |
| Satchel | Pack clear, Brute stagger, blast jump when no hook is near |
| Rage | Built on masks; spent as Burst (swarm, cables) or Rage shot (Brute weakpoint): a real choice |

## How it serves the pillars
1. **Precision pays:** every weakpoint but the Claw's changes the fight (detonate, disarm, stagger, drop, cut cables), and the Herald makes precision the way through rather than an extra.
2. **Never stand still:** stomp, charge and horn blast move the player off spots; Brute tank, Kite and Herald are all reached by moving.
3. **Short power spikes:** Rage has two distinct targets worth saving it for.

## Fit with what exists
- Uses the Jackal Claw concept and sculpt, and the Brute sculpt's gatling, shoulder housing and rear canister. The Pouncer is a parts swap on the same rig.
- Keeps DESIGN's introduction levels (1, 2, 3, 4, 4) and tool unlocks; level 5 remixes.
- **Departures from the draft, deliberately:** Pouncer weakpoint moves from head to bottles (otherwise both fodder are answered the same way); Brute health 600 → ~1200; the Brute's marked projectile in the burst is replaced by a parryable backhand (ranged parry becomes the Kite's identity); Brute weakpoints are drum + rear tank instead of tank + head.
- **Art bible:** reserved colours are used only for their meaning. The Jackal concept's gold studs should be dulled so they don't read as weakpoints.
- Level lane needs: grapple points that give height over the Brute in arenas that have one, and in Kite arenas.

## Cost to build
About 28 tasks.
| Lane | Tasks | Contents |
|---|---|---|
| enemies | ~11 | shared base + weakpoint events (2), Claw (1), Pouncer (1), Brute (2), Kite (1), Herald (2), wave spawner + tokens (2) |
| art | ~12 | Claw retopo/rig/animation (3), Pouncer parts (1), Brute (4), Kite (2), Herald (2) |
| feel | ~5 | tells, cyan/amber effects, cable, enemy sounds |

**Reuse:** one skeleton for two fodder; Kite harpoon uses the shared parry-projectile; Brute and Herald share the "weakpoint destroyed → behaviour changes" hook. **Risks:** the Brute's four-legged rig (the biggest, and fixed by NEFER whatever the proposal); stilt walking; the cabled state must read clearly (cable plus an ink-white rim and a dull "thunk" on resisted body hits).

## Risks and what you'd cut first
- **Herald feels like a chore** (one correct kill order): raise cabled body damage from 25% to 50%, then drop to 2 cables.
- **Brute too big:** cut the charge (breaking the drum just leaves stomp and backhand).
- **Kite hard to hit on controller:** widen the core, lower the orbit.
- **Schedule:** cut order is Pouncer's explosion (keep a simple knock-out-of-air), Herald's horn blast, then the Brute's charge. The five types and the cable stay.

## Sources
- [research.md](../research.md): roles and gaps (§1, §5), silhouettes, tells, off-screen fairness and unique enemy sounds (§2), ramping (§3), weakpoint options (§4), the volley-gun mismatch (§3), overload and "variety by stats only" warnings (§6).
- Disarm weakpoints (Mancubus arm cannons) and detonate-from-behind (Streetcleaner): research.md §4 and its links.
- Leader/buffer role: [Level Design Book](https://book.leveldesignbook.com/process/combat/enemy). Cyan-for-parry follows our art bible; colour-coding parry is also Ultrakill's approach ([wiki](https://ultrakill.wiki.gg/wiki/Parrying)).
