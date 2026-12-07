# Proposal B: five enemies, five different first answers (rifle, parry, pistol, volley, flank), with two AI enemies built to need no skeleton

## The answer in one paragraph
Each enemy asks one question with a different first answer: **Jackal Claw** (sweep the crowd: assault rifle), **Jackal Pouncer** (time it: parry), **Brute** (get behind it or disarm it), **Lantern**, a floating spitter (look up: pistol), and **Dynamo**, a rolling shield-generator that switches off other enemies' weakpoints (go in: grapple close, volley). The two AI-made enemies cover what the fixed three lack (height, range, a force multiplier) and are designed as **rigid parts with no walking legs**, so a generated mesh needs retopo and simple part animation, not a creature rig. One colour rule covers every attack: **cyan flash = parry it; no cyan = move.**

## The details

### Roster at a glance (HP and damage are rough starting values)
| Enemy | Tier / HP | Debut | Space it owns | First answer |
|---|---|---|---|---|
| Jackal Claw | fodder, 60 | L1, start | ground, melee, crowd | assault rifle |
| Jackal Pouncer | fodder, 40 | L2, arena 1 | ground-to-air, flank | parry |
| Lantern | mid, 90 | L2, arena 2 | air, long range | pistol |
| Brute | heavy, 600 | L3, arena 2 | ground, mid range, anchor | flank / disarm |
| Dynamo | mid, 250 | L4, arena 1 | back line, support | close-range volley |

### 1. Jackal Claw (fodder A)
- **Role:** crowd pressure. Makes the player keep moving and thin the pack.
- **Behaviour:** groups of 4–8. Runs straight in at 7 m/s, fanning out so it doesn't queue. At most **3 attack at once**; the rest circle and snarl.
- **Attacks:** *Double swipe* (10 + 10). Tell: both claw arms haul back, snarl, claws flash cyan for 0.4 s. **Parryable.**
- **Weakpoint:** the jackal mask. A weakpoint kill bursts the head.
- **Counter:** assault rifle across head height. Satchel for clumps. Rage Burst when surrounded. Melee strike staggers one. A parried claw is a free head shot.

### 2. Jackal Pouncer (fodder B: same rig and base mesh)
- **Changes:** shoulder claw-arm harness removed (bare arms with short forearm hooks), mane shaved to a tall dorsal blade fin, a spring cell strapped across the hips, bone-white mask, dark plum armour. Same skeleton, new crouched animation set. Silhouette: **low, narrow, one fin**, against the Claw's wide upright arms.
- **Role:** flanker that breaks the player's aim on the crowd.
- **Behaviour:** pairs or threes. Circles at 8–12 m at 9 m/s, then leaps. Only one leap in the air at a time, and a leap only starts while the Pouncer is **on screen**.
- **Attacks:** *Pounce* (25). Tell: drops flat for 0.7 s, spring ratchet sound, hips rise; hooks flash cyan at take-off. **Parryable** (a parry kills it outright).
- **Weakpoints:** head; **spring cell**, which sticks up above the head only during the crouch. Hitting the cell cancels the leap and flips it, helpless, for 1.5 s.
- **Counter:** parry, or pistol the cell before take-off or the head mid-air. The volley gun (L3) later becomes a third answer, but **nothing at its debut depends on it**. This resolves the mismatch research.md flagged, with no change to unlocks.

### 3. Lantern (AI-made 1)
- **Role:** ranged pressure from above. Forces the player to look up and punishes standing still.
- **Behaviour:** 1–3. Hovers 5–8 m up, drifts between preset air positions, keeps 12–25 m away, backs off slowly when approached. No navmesh needed.
- **Attacks:** *Ember spit* (15), a slow (18 m/s), large projectile with a cyan outline, every 3–4 s. Tell: the belly shutters open, the glow swells and a rising wheeze plays for 0.8 s. Off screen, the wheeze is positional and the delay is 1.1 s. **Parryable:** the reflected ember kills it.
- **Weakpoint:** the amber gas sac hanging underneath, the side the player naturally sees. Destroying it makes the Lantern fall and burst (60 damage, 3 m): drop it on a pack.
- **Counter:** pistol (accurate, never runs dry); the rifle's spread wastes ammo at this range. Grapple to its height for a flat shot. Parry. Satchel only if it drifts low.
- **Design brief:** a floating scrap furnace-creature, about 1.6 m tall. A rounded, soot-black riveted cowl like a bent street lamp's head, two small stubby ducted fans at its sides, a large translucent sac slung below behind three jointed shutter blades, a few trailing cables. No legs, no arms, no face beyond one dark slit. Silhouette: **a hanging teardrop with two ears**. Palette: soot black and bone-white patches; amber only on the sac. Dark body so it reads against the sunset sky.

### 4. Brute (centaur gunner)
- **Role:** anchor. Owns a lane of the arena and forces the player to reposition.
- **Behaviour:** 1, later 2. Walks at 3.5 m/s to hold 10–20 m. **Turns slowly (60°/s)**, so a moving player can get behind it.
- **Attacks:**
  - *Gatling burst:* 3 heavy rounds (8 each). Tell: barrel spins up with a whine for 1 s. One round has a cyan outline. **Parry that one:** it reflects into the gun and staggers the Brute.
  - *Stomp* (25, 4 m ring): forelegs rear up for 0.8 s. Not parryable: back off or jump.
  - *Hind kick* (20, anyone behind): tail lashes, one hoof lifts for 0.5 s, hoof flashes cyan. **Parryable.**
  - *Charge* (30), only once disarmed: paws the ground twice, bellows, head down. Not parryable: sidestep or grapple away.
- **Weakpoints:**
  - **Ammo feed** on the gun arm (front, part health 225): destroyed, the burst is gone for good and the Brute becomes a charger.
  - **Fuel drum** on the hindquarters (rear, part health 200): destroyed, it explodes for 250 damage to the Brute and 80 to enemies within 4 m.
- **Counter:** a real choice: shoot the feed from the front (pistol; safe, removes its range, gains a charger) or get behind with grapple and volley the drum (fast, risks the kick). Satchel on the floor under it is strong body damage. The Rage shot into the drum is the big moment.

### 5. Dynamo (AI-made 2)
- **Role:** force multiplier and priority target. Takes away the player's best play until it dies.
- **Behaviour:** never more than 1 alive. Rolls at 6 m/s (player: 10.5), keeping the pack between itself and the player.
  - **Tethers** up to 3 allies within 12 m (at most one Brute) with a thick violet-white cable. Tethered enemies have their **weakpoints shuttered**: no bonus damage, no Rage.
  - Carries a **5 m dome**: bullets and pellets fired from outside stop on it. The player, melee and satchels pass through.
- **Attacks:**
  - *Rod jab* (15) at 2.5 m: rod drawn back 0.5 s, tip flashes cyan. **Parryable**, and the stagger leaves the coil exposed for double damage.
  - *Discharge* (20, fills the dome): coil crackles and a hum climbs for 1.2 s. Not parryable: leave the dome, or hit the coil to cancel it.
- **Weakpoint:** the **coil ring** on top of its mast (2.8 m). Killing it drops all tethers and staggers the tethered enemies for 1 s.
- **Counter:** grapple or run inside the dome and volley the coil (one clean shell kills it). A satchel detonated inside knocks the dome down for 4 s, opening it to pistol fire from outside. Rage dash gets in fast.
- **Design brief:** a gaunt scrap preacher, about 3 m tall and under 1 m wide, riding **one fat tyre**. A hunched torso of welded battery casings wrapped in a ragged tarp robe, one long arm holding a cattle-prod rod, no second arm, and a tall mast rising from its back that ends in a big open coil ring like a halo. Silhouette: **a thin vertical with a ring on top**. Palette: oxidised copper and dirty cream; violet-white cable glow; amber only on the coil.

### How they cover each other's gaps
| | Claw | Pouncer | Lantern | Brute | Dynamo |
|---|---|---|---|---|---|
| Range | touch | leap | far | mid | support |
| Height | ground | arcs | air | tall, wide | tall, thin |
| Threat | numbers | timing | attrition | space | protects others |
| Sound (unique loop) | panting, claw scrape | spring ratchet | wheeze, fans | hoof clank | electric hum |

The pack pins the player on the ground, the Lantern punishes camping a high perch or standing off, the Brute denies a lane, and the Dynamo stops the mix being solved by headshots alone.

### Three arena setups (never more than about 12 alive)
| Setup | Waves | Why it's interesting |
|---|---|---|
| **A. Junkyard cranes** (L2, arena 2, ~2 min) | 6 Claws → 4 Claws + 2 Pouncers → 5 Claws + 2 Lanterns | Grapple points escape the pack but put you level with the Lanterns. Parry and mode switching meet. |
| **B. The Street** (L3, arena 2, ~2.5 min) | 6 Claws + 2 Pouncers → 1 Brute + 3 Claws → 1 Brute + 3 Pouncers | The Brute is learned almost alone, then Pouncers punish lining up the drum shot; parry them while flanking. |
| **C. Military yard** (L4, big arena, ~4 min) | 8 Claws + Dynamo → 2 Lanterns + 3 Pouncers → Dynamo + Brute + 4 Claws → 2 Brutes + 2 Lanterns | Wave 1 teaches the Dynamo on harmless targets. Wave 3: a shuttered Brute forces the dive. Wave 4: choose which Brute to disarm and which to flank, with Lanterns overhead. |

### Every tool has a job
| Tool | Where it matters most |
|---|---|
| Pistol | Lantern sacs, Pouncer cells, Brute ammo feed |
| Assault rifle | Claw packs |
| Volley gun | Dynamo coil, Brute fuel drum |
| Parry | Pouncer (kill), Lantern ember (kill), Brute round and kick, Claw swipe, Dynamo jab |
| Grapple | getting behind the Brute, up to Lanterns, into the dome |
| Satchel | Claw clumps, popping the Dynamo's dome, under the Brute |
| Rage | Burst clears a surrounding pack; the shot ruptures a drum; the dash enters a dome. The Dynamo blocks Rage *gain* from its tethered allies, so killing it first pays |

## How it serves the pillars
1. **Precision pays:** every weakpoint does something beyond ×2.5 (cancels a leap, drops a bomb, disarms, detonates, frees allies), and the Dynamo makes the player feel what losing precision costs.
2. **Never stand still:** circling beats the Brute's turn, Lanterns punish perches and open ground, and the dome and drum require travelling to the target.
3. **Short power spikes:** setups are built with one peak (Dynamo plus Brute) where Rage is the release.

## Fit with what exists
- Uses the Jackal Claw as painted, and the Brute as sculpted (its gun arm and rear drum are already in the art). The Pouncer swaps parts the concept sheet already separates.
- Reserved colours keep their meanings; amber is only on weakpoints, cyan only on parryables. No olive on any enemy.
- **Departures from the DESIGN.md draft:** Brute weakpoints are ammo feed + fuel drum (not head), keeping the 2-weakpoint limit and giving a front option; the Lantern arrives in L2 (not L4), so level 2 has its "new thing" at about 5 min and level 4 isn't teaching two enemies at once. Debuts land at roughly 0, 3, 5, 8.5 and 10.5 minutes.
- **For D-002:** satchels pass through the dome; a shuttered weakpoint gives no Rage; a parried Pouncer or ember dies outright.

## Cost to build
| Lane | Tasks (about) | Notes |
|---|---|---|
| enemies | 9 | shared enemy base (health, weakpoint parts, attack tokens) 1; Claw 1, Pouncer 1, Lantern 1, Brute 2, Dynamo 2; wave setups 1 |
| art | 13 | Claw 3 (retopo, rig, animate), Pouncer 1, Brute 4, Lantern 2, Dynamo 3 |
| feel | 6 | tells, tether and dome, part destruction, per-enemy sounds |

- **Risky:** the Brute's six-limbed rig (needs a machine with the rigging tool); making tether and dome read clearly in comic shading; judging a Lantern's distance against the sky.
- **Cheap:** the Pouncer reuses the Claw; Lantern and Dynamo animate as rigid parts (fans, shutters, tyre, one arm) with no leg cycles or skin weights to fix.

## Risks and what you'd cut first
Cut in this order: (1) Lantern crash damage; (2) the Brute's hind kick; (3) the Dynamo's dome, keeping only the tether, with its coil still a volley target; (4) the Pouncer's spring-cell weakpoint, keeping head and parry. Playtest watch: if the Dynamo feels like a chore, drop its tethers to 2; if parry-kills make Pouncers trivial, make the parry stagger instead.

## Sources
All from [research.md](../research.md):
- §1: roles and gaps (Stout, Level Design Book); Archvile-style visible protection.
- §2: silhouette at range, stacked tells, unique per-enemy sound (Devil Daggers), few off-screen attacks and limited simultaneous attackers (Vossen).
- §3: teach alone, then combine (Trinity 7).
- §4: weakpoints that disarm (Mancubus) or detonate from behind (Streetcleaner).
- §6: avoid stat-only variety and instant unseen ranged hits.
