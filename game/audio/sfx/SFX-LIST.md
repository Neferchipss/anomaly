# Anomaly: sound-effects list for ElevenLabs Sound Effects

> #916: every id below has its recorded file, and the old synth code is deleted. Synth names in the table and in the migration notes are history: what each recording replaced.

Source: `orch-roster` checkout at origin/main `6f07fca4` (2026-12-10). All paths are relative to `game/` unless they start with `design/` or `swarm/`. Music (Suno) and voice lines are excluded.

Columns: **id** `sfx_<category>_<name>`; **what the player experiences**; **trigger** (signal or function, file:line); **current source** (synth function, baked file, or `none`); **dur** target in seconds; **loop**; **vars** = takes to generate (1-4); **prio**: P1 = combat core heard every few seconds, P2 = enemies, boss, world, abilities, P3 = UI, ambience, rare moments.

Generation notes: P1 sounds that overlap (rifle 10/s, footsteps, hits) get 4 takes so the game can rotate them; loops are generated with the ElevenLabs loop option and need a seam check. Lengths are targets; trim silence and normalise after download. Enemy and boss sounds stay mono for `AudioStreamPlayer3D`. Chime-family pitches (G6 1568 Hz, D7 2349 Hz, G7 3136 Hz) belong only to the parryable tells (`sfx_combat_parry_chime`, `sfx_boss_jab_chime`, `sfx_boss_plasma_chime`, `sfx_boss_lash_chime`); prompt every other sound away from them.


## 1. Weapons (Multi-F gun)

Paths are relative to `game/`. Weapon fire is driven only by `Events`; reload, empty and rage shot have no sound yet.

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_weapon_pistol_fire` | Heavy comic hand-cannon shot: sharp snap, chest punch, short wasteland slap tail | `Events.weapon_fired` (autoload/events.gd:19) -> `WeaponAudio._on_weapon_fired` (audio/weapons/weapon_audio.gd:224) | `WeaponSfxSynth` pistol (audio/weapons/weapon_sfx_synth.gd:314), baked audio/sfx/weapons/pistol_shot.wav, 0.28 s | 0.3 | no | 4 | P1 |
| `sfx_weapon_rifle_fire` | Tight staccato industrial bark built to overlap at 10 shots/s (must not smear); mechanical bolt clack in the tail | `Events.weapon_fired` mode `rifle` (autoload/events.gd:19) -> weapon_audio.gd:224 | `WeaponSfxSynth` rifle (weapon_sfx_synth.gd:395), baked rifle_shot.wav, 0.22 s | 0.22 | no | 4 | P1 |
| `sfx_weapon_volley_fire` | Earth-shaking 8-pellet scatter blast with a low boom and a heavy two-step breech rack | `Events.weapon_fired` mode `volley` (autoload/events.gd:19) -> weapon_audio.gd:224 | `WeaponSfxSynth` volley (weapon_sfx_synth.gd:471), baked volley_shot.wav, 0.52 s | 0.55 | no | 3 | P1 |
| `sfx_weapon_mode_switch` | Gun transforms between modes: detent click, rising electro-mechanical rail slide, steel lock clunk | `Events.weapon_mode_changed` (autoload/events.gd:21) -> `WeaponAudio._on_weapon_mode_changed` (weapon_audio.gd:263) | `WeaponSfxSynth` mode_switch (weapon_sfx_synth.gd:576), baked mode_switch.wav, 0.24 s | 0.25 | no | 3 | P1 |
| `sfx_weapon_reload_pistol` | Pistol mag out/in with a slide rack, snappy | `MultiF.reload()` starts (weapons/multi_f/multi_f.gd:244, `_reload_left` set from `pistol_reload_s` = 1.0 s); no event, hook on `ammo_changed` (events.gd:24) or add a signal | none | 1 | no | 2 | P1 |
| `sfx_weapon_reload_rifle` | Rifle magazine drop, fresh mag slap, bolt charge | `MultiF.reload()` (multi_f.gd:244, `rifle_reload_s` = 1.6 s) | none | 1.6 | no | 2 | P1 |
| `sfx_weapon_reload_volley` | Scatter cannon: shells loaded one by one, pump slide to close | `MultiF.reload()` (multi_f.gd:244, `volley_reload_s` = 2.0 s) | none | 2 | no | 2 | P1 |
| `sfx_weapon_dry_fire` | Empty click when the trigger is pulled on an empty magazine | Trigger gated at multi_f.gd:126-127 (`in_mag > 0` check); silent today | none | 0.12 | no | 2 | P1 |
| `sfx_weapon_mag_refill` | Instant magazine refill reward (parry): bright mechanical reload snap | `MultiF.refill_mag()` (multi_f.gd:240) | none | 0.4 | no | 1 | P2 |
| `sfx_weapon_rage_shot` | The one huge Rage shot: charged-up thump and wide energy crack, bigger than a volley | Rage shot path in multi_f.gd (`_rage_shot_ready`, line 127) on `weapon_fired` during Rage | none (plays the plain mode sound) | 0.7 | no | 2 | P2 |

## 2. Combat feedback (hits, parry, kills)

All of these are heard every few seconds in a fight. The cues must stay clearly different from each other (weakpoint bright and high, body dark and dry, parry metallic).

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_combat_hit_body` | Dry, muted thud when a shot hits an enemy body (low spectral contrast on purpose, never competes with weakpoint) | `Events.hit_landed` (autoload/events.gd:28) -> `CombatAudio._on_hit_landed` (audio/combat_audio.gd:306) -> `_play_body_hit` (:256) | `CombatSfxSynth.build_body_hit` (audio/combat_sfx_synth.gd:187), 0.085 s | 0.1 | no | 4 | P1 |
| `sfx_combat_hit_weakpoint` | Precision pop-chirp plus bright ping when you hit a weakpoint (the reward sound) | `Events.hit_landed` is_weakpoint -> combat_audio.gd:306 -> `_play_weakpoint_hit` (:242) | `CombatSfxSynth.build_weakpoint_hit(false)` (combat_sfx_synth.gd:126), 0.19 s | 0.2 | no | 4 | P1 |
| `sfx_combat_hit_weakpoint_rage` | Same weakpoint ping with heavier sub bite and brighter shimmer during Rage | `Events.hit_landed` is_weakpoint + is_rage_shot -> combat_audio.gd:242 | `CombatSfxSynth.build_weakpoint_hit(true)` (combat_sfx_synth.gd:126), 0.23 s | 0.25 | no | 2 | P1 |
| `sfx_combat_parry_clang` | Steel-on-steel deflect clang with spark tail when a parry lands | `Events.parry_succeeded` (autoload/events.gd:71) -> `CombatAudio._on_parry_succeeded` (combat_audio.gd:302) -> `_play_parry_clang` (:223) | `CombatSfxSynth.build_parry_clang` (combat_sfx_synth.gd:17), 0.56 s | 0.55 | no | 3 | P1 |
| `sfx_combat_parry_chime` | Bright rising glint plus crystalline G6/D7/G7 triad when an enemy attack becomes parryable (cyan tell); the 'press RMB now' sound. Bolt version is the same file pitched up | `CombatAudio.poll_armed_attacks()` (combat_audio.gd:115) -> `_play_parry_chime` (:232) | `CombatSfxSynth.build_parry_chime` (combat_sfx_synth.gd:77), 0.30 s | 0.3 | no | 2 | P1 |
| `sfx_combat_parry_swing` | Short melee/parry swing whoosh when you press the parry button | `Parry.press()` / `swing_started` (player/abilities/parry.gd:96, signal :8); no sound | none | 0.2 | no | 3 | P1 |
| `sfx_combat_melee_hit` | Melee smack when the parry swing connects with an enemy (not a deflect) | `Parry.melee_landed` (player/abilities/parry.gd:9) | none | 0.25 | no | 3 | P1 |
| `sfx_combat_kill_weakpoint` | Satisfying finishing 'ding-pop' layered on a weakpoint kill (the kill that feeds Rage and skills) | `Events.enemy_killed` by_weakpoint (autoload/events.gd:37) | none | 0.35 | no | 2 | P1 |
| `sfx_combat_impact_dirt` | Bullet strikes sand/dirt: soft puff and grit | `Events.hit_landed` with damage <= 0 is dropped at combat_audio.gd:312 (visuals in vfx/gunfire/gunfire_vfx.gd) | none | 0.15 | no | 3 | P1 |
| `sfx_combat_impact_stone` | Bullet strikes concrete/rock: sharp chip and crack | same as above | none | 0.15 | no | 3 | P1 |
| `sfx_combat_impact_metal` | Bullet strikes metal plate: bright ping-ricochet | same as above | none | 0.2 | no | 3 | P1 |
| `sfx_combat_gore_gib` | Wet comic splat when an enemy dies (only with the Options gore toggle on) | `Events.enemy_killed` (autoload/events.gd:37) when gore enabled | none | 0.45 | no | 3 | P2 |

## 3. Player (movement, damage, grapple, satchel, Rage)

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_player_footstep_sand` | Boot step on sand and dust (Level 1 outskirts) | `PlayerMovementAudio.step` (audio/player/player_movement_audio.gd:49, stride set by `player_footstep_stride_m`) | `PlayerSfxSynth.get_step(v, false)` (audio/player/player_sfx_synth.gd:17), 0.14 s, 2 variants (dust/rock shared) | 0.18 | no | 4 | P1 |
| `sfx_player_footstep_concrete` | Boot step on concrete, asphalt and rock (Level 3 street, Level 4 cordon) | player_movement_audio.gd:49 | `PlayerSfxSynth.get_step(v, false)` (shared with sand) | 0.18 | no | 4 | P1 |
| `sfx_player_footstep_scrap` | Boot step on loose scrap and gravel (Level 2 junkyard) | player_movement_audio.gd:49 | none (uses the dust/rock step) | 0.2 | no | 4 | P1 |
| `sfx_player_footstep_metal` | Boot step on metal plating and catwalks (collider in the metal group) | player_movement_audio.gd:49, `_floor_is_metal` (:92) | `PlayerSfxSynth.get_step(v, true)` (player_sfx_synth.gd:17), 0.14 s | 0.2 | no | 4 | P1 |
| `sfx_player_footstep_grating` | Hollow steps on factory grating (Level 5 interior, boss gallery) | player_movement_audio.gd:49 | none (uses the metal step) | 0.22 | no | 4 | P1 |
| `sfx_player_jump` | Boot push-off and a small gear clank as you jump | player_movement_audio.gd:75 (`jump` cue) | `PlayerSfxSynth.get_jump` (player_sfx_synth.gd:24), 0.20 s | 0.25 | no | 2 | P2 |
| `sfx_player_land_soft` | Landing thump on sand/dirt/scrap; scaled in volume by fall speed at runtime | `Events.player_landed` (autoload/events.gd:67); played at player_movement_audio.gd:61 | `PlayerSfxSynth.get_landing` (player_sfx_synth.gd:31), 0.34 s | 0.35 | no | 2 | P2 |
| `sfx_player_land_hard` | Landing impact on concrete and rock | player_movement_audio.gd:61 | none (same landing sound) | 0.35 | no | 2 | P2 |
| `sfx_player_land_metal` | Landing clang on metal plating, with a short rattle | player_movement_audio.gd:61 | none (same landing sound) | 0.4 | no | 2 | P2 |
| `sfx_player_hurt` | Impact grunt-free body hit: crunch and a ringing thud when the player takes damage (no voice) | `Events.player_damaged` (autoload/events.gd:6) | none | 0.35 | no | 3 | P1 |
| `sfx_player_death` | Heavy collapse and a power-down sigh when the player dies | `Events.player_died` (autoload/events.gd:8) | none | 1.6 | no | 1 | P2 |
| `sfx_player_respawn` | Short rewind-whoosh and a thump as the player restarts the arena | `Events.player_respawned` (autoload/events.gd:15) | none | 0.8 | no | 1 | P3 |
| `sfx_player_heartbeat_low_health` | Low pulsing heartbeat under 25% health (lub-dub, about 1.2 Hz), fades out above 35% | `Events.player_health_changed` (autoload/events.gd:10); planned in issue #692 (game/audio/player/low_health_heartbeat.gd) | none (issue says synthesised; we replace it) | 1 | yes | 1 | P2 |
| `sfx_grapple_lock_on` | Small ratchet tick when a grapple point is acquired | `Events.grapple_target_changed` (autoload/events.gd:61) | none | 0.12 | no | 2 | P2 |
| `sfx_grapple_launch` | Winch latch clank, pneumatic kick and rising whoosh as the hook fires | `Events.grapple_started` (autoload/events.gd:63) -> GrappleFx launch (vfx/grapple/grapple_fx.gd:413) | `GrappleSfxSynth._build_launch_stream` (audio/grapple/grapple_sfx_synth.gd:65), 0.42 s | 0.45 | no | 2 | P2 |
| `sfx_grapple_flight_loop` | Rushing air and taut cable whir while you swing/fly (seamless loop) | grapple_fx.gd:424 (play) and :257 (stop) | `GrappleSfxSynth._build_flight_loop_stream` (grapple_sfx_synth.gd:130), 0.40 s loop | 0.8 | yes | 1 | P2 |
| `sfx_grapple_arrival` | Tether detach snap, vault-pop thump and a braking whoosh on arrival | `Events.grapple_ended` (autoload/events.gd:65) -> grapple_fx.gd:449 | `GrappleSfxSynth._build_arrival_stream` (grapple_sfx_synth.gd:182), 0.30 s | 0.35 | no | 2 | P2 |
| `sfx_satchel_throw` | Satchel tossed: cloth-and-metal whip, then a soft landing tick | `Satchel.thrown` (player/abilities/satchel.gd:7) | none | 0.4 | no | 2 | P2 |
| `sfx_satchel_arm_beep` | Short electronic beep on the satchel once planted/armed | satchel_charge.gd (spawned from satchel.gd) | none | 0.2 | no | 1 | P2 |
| `sfx_satchel_blast` | Comic KA-BOOM: crack, sub thump, fireball roar, debris clatter. Also the blast-jump launch | `Events.explosion` (autoload/events.gd:73); `Satchel.detonated` (satchel.gd:8); played by vfx/explosion/explosion_vfx.gd:264-269 | `SatchelBlastSynth.build_stream` (audio/sfx/satchel_blast_synth.gd:30), baked audio/sfx/satchel_blast.wav, 0.85 s | 0.9 | no | 3 | P2 |
| `sfx_rage_activate` | Rage starts: low drum hit, rising roar and a metallic power-up swell | `Events.rage_activated` (autoload/events.gd:53) | none | 1.2 | no | 1 | P2 |
| `sfx_rage_loop` | Underlying Rage state bed: low pulsing growl and fast heartbeat while Rage is active | between `rage_activated` (autoload/events.gd:53) and `rage_ended` (autoload/events.gd:55) | none | 2 | yes | 1 | P2 |
| `sfx_rage_end` | Rage fades: power-down whoosh and a heavy breath out | `Events.rage_ended` (autoload/events.gd:55) | none | 0.7 | no | 1 | P2 |
| `sfx_rage_ready` | Rage bar reaches 100: bright charged chime and a crackle (press R) | `Events.rage_changed` (autoload/events.gd:51) when value reaches max | none | 0.6 | no | 1 | P2 |
| `sfx_rage_burst` | Rage Burst shockwave: huge sub thump with an expanding ring roar | `Events.rage_burst` (autoload/events.gd:57), player/abilities/rage_burst.gd:69 | none (reuses the satchel blast via `Events.explosion`) | 1.2 | no | 2 | P2 |
| `sfx_rage_dash` | Rage dash: sharp air tear and a trailing crackle | `RageDash.try_dash()` (player/abilities/rage_dash.gd:64) | none | 0.35 | no | 3 | P2 |

## 4. Skills (skill-tree effects heard in play)

Skill nodes fire on what the player does. The first five have sounds; the rest have a moment but no sound.

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_skill_deadeye_tick` | Bright glass tick for each consecutive pistol weakpoint hit; pitch climbs per streak (make 3 pitches) | `DeadeyeStreak` (vfx/skills/deadeye_streak.gd:24) | `SkillSfxSynth.deadeye_tick(count)` (audio/skills/skill_sfx_synth.gd:17), 22.05 kHz | 0.15 | no | 3 | P2 |
| `sfx_skill_deadeye_ready` | Third-hit chime: next pistol shot pierces | deadeye_streak.gd:24 (3rd tick adds a chime) | `SkillSfxSynth.deadeye_tick(3)` chime layer | 0.4 | no | 1 | P2 |
| `sfx_skill_deadeye_pierce` | Rising zip and sharp crack of the piercing shot | `DeadeyePierce` (vfx/skills/deadeye_pierce.gd:25) | `SkillSfxSynth.deadeye_pierce` (skill_sfx_synth.gd:22) | 0.35 | no | 2 | P2 |
| `sfx_skill_domino_ripple` | Two low thumps with a gritty skitter as fodder is staggered | vfx/skills/domino_ripple.gd:14 | `SkillSfxSynth.domino_ripple` (skill_sfx_synth.gd:26) | 0.45 | no | 2 | P2 |
| `sfx_skill_comet_slam` | Sub drop, crack and debris rattle as a grapple/blast landing knocks fodder down | vfx/skills/comet_shockwave.gd:16 | `SkillSfxSynth.comet_slam` (skill_sfx_synth.gd:30) | 0.7 | no | 2 | P2 |
| `sfx_skill_second_round_load` | Metal clack-clack and a warm swell: half-strength Rage shot loaded | vfx/skills/second_round_glint.gd:17 | `SkillSfxSynth.second_round_load` (skill_sfx_synth.gd:34) | 0.6 | no | 1 | P2 |
| `sfx_skill_hang_time` | Air catches you: soft airy stall when a weakpoint hit freezes your fall for 0.25 s | Hang Time node (design/DESIGN.md skill table), no code hook yet | none | 0.3 | no | 1 | P3 |
| `sfx_skill_return_charge` | Satchel returns to the player: magnetic snap and a ding | Return Charge node, no code hook yet | none | 0.4 | no | 1 | P3 |
| `sfx_skill_chain_feed` | Magazine refills from reserve after a weakpoint kill: quick ratchet | Chain Feed node, no code hook yet | none | 0.3 | no | 1 | P3 |
| `sfx_skill_scavenger_pull` | Ammo pickups fly to you: rising magnetic whoosh | Scavenger node, no code hook yet | none | 0.5 | no | 1 | P3 |

## 5. Enemies

Voices must stay mechanical/animal, no speech. Positional (3D) sounds, mono. Parry-chime pitches (G6/D7/G7) are reserved for parryable tells only.

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_enemy_claw_presence_loop` | Low feral pant plus scrabbling claw skitter, so a Jackal Claw is placed without looking | `presence_cue_id` jackal_claw (enemies/jackal_claw/jackal_claw.tscn:25) -> `EnemyPresenceAudio` (enemies/base/enemy_presence_audio.gd) | `EnemyAudioSynth.build_jackal_claw_loop` (enemies/base/enemy_audio_synth.gd:42), 1.6 s loop | 1.6 | yes | 1 | P2 |
| `sfx_enemy_claw_snarl` | Low rough growl while circling | `JackalClawAudio` (audio/jackal_claw_audio.gd:155 `_play(&"snarl")`) | `JackalClawSfxSynth._snarl` (audio/sfx/jackal_claw/jackal_claw_sfx_synth.gd:45), baked snarl_1-3.wav, 0.7-1.0 s | 0.9 | no | 3 | P2 |
| `sfx_enemy_claw_windup` | Servo whine and blade scrape rising to the swipe: the attack tell | `swipe_tell_started` -> audio/jackal_claw_audio.gd:158 | `_windup` (jackal_claw_sfx_synth.gd:54), baked windup_1-2.wav, 0.52 s | 0.5 | no | 2 | P2 |
| `sfx_enemy_claw_swipe` | Claw cutting air and a metal clack (miss) | `swipe_struck` miss -> jackal_claw_audio.gd:163 | `_swipe` (jackal_claw_sfx_synth.gd:80), baked swipe_1-2.wav, 0.22 s | 0.25 | no | 2 | P2 |
| `sfx_enemy_claw_hit` | Claw tears the player: swipe plus low thud and tearing rasp | `swipe_struck` hit -> jackal_claw_audio.gd:163 | `_swipe(hit)` (jackal_claw_sfx_synth.gd:80), baked hit_1-2.wav, 0.30 s | 0.3 | no | 2 | P2 |
| `sfx_enemy_claw_parried` | Claw stalls: motor drops and chokes, choked yip | `parried` -> jackal_claw_audio.gd:173 | `_parried` (jackal_claw_sfx_synth.gd:105), baked parried_1.wav, 0.35 s | 0.35 | no | 2 | P2 |
| `sfx_enemy_claw_pain` | Up-down yip when shot on the body | `Damageable.damaged` -> jackal_claw_audio.gd:178 | `_pain` (jackal_claw_sfx_synth.gd:119), baked pain_1-3.wav, 0.20 s | 0.2 | no | 3 | P2 |
| `sfx_enemy_claw_pain_weak` | Higher, longer yip with the mask cracking when a weakpoint is hit | jackal_claw_audio.gd:178 | `_pain(weak)` (jackal_claw_sfx_synth.gd:119), baked pain_weak_1-2.wav, 0.34 s | 0.35 | no | 2 | P2 |
| `sfx_enemy_claw_death` | Four falling laugh-like notes, servo spinning down, scrap hitting the ground | `died` -> jackal_claw_audio.gd:193 | `_death` (jackal_claw_sfx_synth.gd:135), baked death_1-2.wav, 1.05 s | 1 | no | 2 | P2 |
| `sfx_enemy_pouncer_hiss_loop` | Pressurised gas-bottle valve hiss with a faint bottle ring while circling | `JackalPouncerAudio` loops (audio/jackal_pouncer_audio.gd:79 node_added); presence cue jackal_pouncer (enemies/jackal_pouncer/jackal_pouncer.tscn:21) | `CombatSfxSynth.build_pouncer_hiss_loop` (audio/combat_sfx_synth.gd:233), 1.6 s loop; also `EnemyAudioSynth.build_jackal_pouncer_loop` (1.5 s) | 1.6 | yes | 1 | P2 |
| `sfx_enemy_pouncer_whistle` | Crouch tell: a rising two-octave whistle that swells to the take-off, exactly as long as the tell (0.7 s); NOT a chime | `tell_started` -> audio/jackal_pouncer_audio.gd:197; also old placeholder enemies/jackal_pouncer/pouncer_whistle.gd:10 (muted) | `CombatSfxSynth.build_pouncer_whistle(d)` (combat_sfx_synth.gd:272) | 0.7 | no | 2 | P2 |
| `sfx_enemy_pouncer_whoosh` | Band-passed leap whoosh as the body flies | `leap_started` -> jackal_pouncer_audio.gd:201 | `build_pouncer_whoosh` (combat_sfx_synth.gd:295), 0.42 s | 0.45 | no | 2 | P2 |
| `sfx_enemy_pouncer_landing` | Paw thud, scraping claws and a hollow bottle clink | `landed` -> jackal_pouncer_audio.gd:205 | `build_pouncer_landing` (combat_sfx_synth.gd:317), 0.3 s | 0.35 | no | 2 | P2 |
| `sfx_enemy_pouncer_yelp` | Parry stagger: gassy bark and a leaking puff | `parried` -> jackal_pouncer_audio.gd:210 | `build_pouncer_yelp` (combat_sfx_synth.gd:342), 0.34 s | 0.35 | no | 2 | P2 |
| `sfx_enemy_pouncer_pain` | Short hurt squeal when shot on the body | `Damageable.damaged` (no handler in jackal_pouncer_audio.gd today) | none | 0.2 | no | 3 | P2 |
| `sfx_enemy_pouncer_bottle_burst` | Pressure bottle bursts when its weakpoint is shot: crack, ringing bang, hard punch, gas spray | `bottle_burst` -> jackal_pouncer_audio.gd:215 | `build_pouncer_bottle_burst` (combat_sfx_synth.gd:367), 0.62 s | 0.65 | no | 2 | P2 |
| `sfx_enemy_pouncer_death` | Last of the gas venting out as pitch sags, ends on a dull drop | `died` -> jackal_pouncer_audio.gd:220 | `build_pouncer_death` (combat_sfx_synth.gd:397), 0.8 s | 0.8 | no | 2 | P2 |
| `sfx_enemy_kite_circle_loop` | Rusted hinges and a flapping sail overhead, so the flying Scrap Kite is placed without looking up | spawn -> `ScrapKiteAudio` (audio/scrap_kite_audio.gd:54 area); loop `circle` | `ScrapKiteSfxSynth` circle (audio/sfx/scrap_kite/scrap_kite_sfx_synth.gd:44), baked circle.wav, 2.4 s loop | 2.4 | yes | 1 | P2 |
| `sfx_enemy_kite_tell_ratchet` | Winch ratchet clicking faster and faster, latching just before the harpoon throw (no sustained tone) | `tell_started` -> scrap_kite_audio.gd:111 | synth (scrap_kite_sfx_synth.gd:107), baked tell.wav, 1.08 s | 1 | no | 1 | P2 |
| `sfx_enemy_kite_throw` | Harpoon leaves the winch: release clack, rushing whoosh, thin cable zip | `harpoon_thrown` -> scrap_kite_audio.gd:117 | synth (scrap_kite_sfx_synth.gd:155), baked throw.wav, 0.55 s | 0.55 | no | 2 | P2 |
| `sfx_enemy_kite_return` | Reflected harpoon whooshes back to the Kite (currently reuses the throw sound) | `harpoon_parried` -> scrap_kite_audio.gd:131 | reuses `throw.wav` | 0.5 | no | 1 | P2 |
| `sfx_enemy_kite_impact` | Harpoon bites into player or wall: dull metallic thud, short ring, scattering grit | `harpoon_landed` -> scrap_kite_audio.gd:126 | synth (scrap_kite_sfx_synth.gd:173), baked impact.wav, 0.5 s | 0.5 | no | 2 | P2 |
| `sfx_enemy_kite_clang` | Reflected harpoon rings the lift core: loud bell-like clang | `_on_harpoon_exiting` -> scrap_kite_audio.gd:138-144 | synth (scrap_kite_sfx_synth.gd:189), baked clang.wav, 1.0 s | 1 | no | 1 | P2 |
| `sfx_enemy_kite_core_break` | Lift core breaks: electric crack then the motor sputtering and choking, slowing down | `core_destroyed` -> scrap_kite_audio.gd:147 | synth (scrap_kite_sfx_synth.gd:210), baked core_break.wav, 1.3 s | 1.3 | no | 1 | P2 |
| `sfx_enemy_kite_crash` | Kite hits the ground: heavy low thud, crunch, scrap bouncing and settling | `crashed` -> scrap_kite_audio.gd:153 | synth (scrap_kite_sfx_synth.gd:238), baked crash.wav, 1.3 s | 1.3 | no | 2 | P2 |
| `sfx_enemy_kite_pain` | Metal rattle and spark when the Kite is shot but not yet downed | `Damageable.damaged` (no handler today) | none | 0.25 | no | 2 | P2 |
| `sfx_enemy_brute_presence_loop` | Diesel idle chug on a very low drone with pump hiss and loose drum rattle: something heavy is near | `BruteAudio._start(_presence)` (audio/brute_audio.gd:78 area, from `_ready`) | `BruteSfxSynth._presence` (audio/sfx/brute/brute_sfx_synth.gd:69), 2.0 s loop | 2 | yes | 1 | P2 |
| `sfx_enemy_brute_footstep` | Heavy walking footfall of a 3.4 m machine: thud, hydraulic hiss and plate rattle | Brute walk cycle (no hook yet; enemies/brute/brute.gd) | none | 0.6 | no | 4 | P2 |
| `sfx_enemy_brute_whine` | Gatling spin-up: rising whine and a ratchet flutter (the sweep tell, not parryable) | enemies/brute/brute.gd:375 `_whine.play()`; stopped :362 | `BruteWhine.build` (enemies/brute/brute_whine.gd:10), 1.0 s (`brute_gatling_spinup_s`) | 1 | no | 1 | P2 |
| `sfx_enemy_brute_fire_loop` | Rotary cannon roar, 14 shots/s with barrel spin buzz | `gatling_sweep_started` -> audio/brute_audio.gd:165 | `_fire_loop` (brute_sfx_synth.gd:111), 1.0 s loop | 1 | yes | 1 | P2 |
| `sfx_enemy_brute_winddown` | Fire dies: rate stutters, barrels spin down, last clank and a hiss of hydraulic air | `gatling_sweep_ended` -> brute_audio.gd:172 | `_winddown` (brute_sfx_synth.gd:142), ~0.8 s | 0.8 | no | 1 | P2 |
| `sfx_enemy_brute_shatter` | Feed drum bursts: crack, boom, falling metal shards, fluid hiss | `drum_broken` -> brute_audio.gd:179 | `_shatter` (brute_sfx_synth.gd:181), ~1.1 s | 1.1 | no | 2 | P2 |
| `sfx_enemy_brute_stomp_tell` | Hydraulic leg winding up: falling strained groan, slowing ratchet, held breath before landing (stretched to the 0.8 s tell) | `stomp_tell_started` -> brute_audio.gd:124 | `_stomp_tell` (brute_sfx_synth.gd:222), 0.8 s | 0.8 | no | 1 | P2 |
| `sfx_enemy_brute_stomp_land` | Stomp: sub thud, hard crack, debris rattle, metal ring | `stomp_landed` -> brute_audio.gd:131 | `_stomp_land` (brute_sfx_synth.gd:252), ~0.9 s | 0.9 | no | 2 | P2 |
| `sfx_enemy_brute_charge_windup` | Diesel gunned and hoof dragged on the deck, ending on a roar into the run | `charge_windup_started` -> brute_audio.gd:138 | `_charge_windup` (brute_sfx_synth.gd:273), 0.6 s | 0.6 | no | 1 | P2 |
| `sfx_enemy_brute_charge_run_loop` | Roaring diesel, grinding hooves, heavy footfall at 3 Hz | `charge_started` -> brute_audio.gd:145 (stops on `charge_ended` :152) | `_charge_run` (brute_sfx_synth.gd:299), 1.0 s loop | 1 | yes | 1 | P2 |
| `sfx_enemy_brute_wall_hit` | Charge ends against a wall: huge metal crunch, screech of tearing plate, long groan | `charge_ended(hit_wall)` -> brute_audio.gd:152 | `_wall_hit` (brute_sfx_synth.gd:329), ~1.6 s | 1.6 | no | 1 | P2 |
| `sfx_enemy_brute_tank_blast` | Rear tank explodes: pressure crack, huge sub boom, gas blast, burning flutter | `tank_detonated` -> brute_audio.gd:159 | `_tank_blast` (brute_sfx_synth.gd:354), ~1.6 s | 1.6 | no | 2 | P2 |
| `sfx_enemy_brute_pain` | Armour clang and groan when the Brute is shot on plating | `Damageable.damaged` (no handler today) | none | 0.3 | no | 3 | P2 |
| `sfx_enemy_brute_death` | Brute collapses: loud mechanical failure, long falling groan, plates hitting the floor | `died` -> brute_audio.gd:187 (only stops loops today) | none | 2.2 | no | 1 | P2 |
| `sfx_enemy_herald_presence_loop` | Piston stilts stepping with pneumatic hiss and creak over a loudspeaker feedback hum | `HeraldAudio` (audio/herald_audio.gd:~30, started in `_ready`) | `HeraldSfxSynth._presence` (audio/sfx/herald/herald_sfx_synth.gd:49), 2.4 s loop | 2.4 | yes | 1 | P2 |
| `sfx_enemy_herald_cable_attach` | Electric snap as a cable attaches to an ally (bright crack, zap, spark rattle) | `cable_attached` -> herald_audio.gd:63 | synth (herald_sfx_synth.gd:81), ~0.25 s | 0.25 | no | 2 | P2 |
| `sfx_enemy_herald_cable_removed` | Dull falling fizz as a cable is cut or slackens (also a pitched-down snap for Rage Burst) | `cable_removed` -> herald_audio.gd:67 | synth (herald_sfx_synth.gd:81, slack), ~0.35 s | 0.35 | no | 2 | P2 |
| `sfx_enemy_herald_blast_tell` | PA feedback howl climbing with a siren vibrato and growing static (the blast tell, 0.7 s) | `blast_tell_started` -> herald_audio.gd:79 | `_tell` (herald_sfx_synth.gd:106), 0.7 s | 0.7 | no | 1 | P2 |
| `sfx_enemy_herald_blast` | Air-raid horn blast: hard onset, falling horn, crushing low boom, ringing tail | `blast_fired` -> herald_audio.gd:84 | `_blast` (herald_sfx_synth.gd:129), ~1.3 s | 1.3 | no | 2 | P2 |
| `sfx_enemy_herald_crown_break` | Blown speaker: brutal noise rip, clipped squeal collapsing into flutter, rattle and short-circuit hiss (death) | `crown_broken` / `died` -> herald_audio.gd:74, :89 | `_crown` (herald_sfx_synth.gd:156), ~1.4 s | 1.4 | no | 1 | P2 |
| `sfx_enemy_herald_pain` | Speaker crackle and metal ping when the Herald is shot | `Damageable.damaged` (no handler today) | none | 0.3 | no | 3 | P2 |

## 6. Boss: the Heart of the Wreck (D-004)

Every attack tell has a sound. Chime cues (jab, plasma, lash) are parryable only; all other tells must avoid G6/D7/G7 energy. The boss is the loudest thing in the game.

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_boss_slam_windup` | Hydraulics straining up the arm's stroke, pitch rising to the top (slam tell, 1.2 s) | `BossAudio._on_attack_started` kind slam (audio/boss_audio.gd:164) | `BossSfxSynth._slam_windup` (audio/sfx/boss/boss_sfx_synth.gd:114), 1.2 s | 1.2 | no | 1 | P2 |
| `sfx_boss_slam_impact` | Fist hits the floor: sub drop, crack, rubble | boss_audio.gd:164 (after `CUE_DB` delay) | `_slam_impact` (boss_sfx_synth.gd:136), 1.7 s | 1.7 | no | 2 | P2 |
| `sfx_boss_sweep_horn` | One low horn blast bending down with a saw edge (sweep tell) | boss_audio.gd:164 kind sweep | `_sweep_horn` (boss_sfx_synth.gd:157), 1.1 s | 1.1 | no | 1 | P2 |
| `sfx_boss_arm_sweep_whoosh` | The big arm sweeping across the floor: huge heavy air whoosh and metal scrape | arm sweep attack (enemies/boss/boss_arm.gd), issue #554; no sound | none | 0.9 | no | 1 | P2 |
| `sfx_boss_jab_chime` | Knuckle jab parry chime: two quick pings of the parry triad | boss_audio.gd:164 kind jab | `_jab_chime` (boss_sfx_synth.gd:177), 0.55 s | 0.55 | no | 1 | P2 |
| `sfx_boss_arm_jab_hit` | The jabbing arm hits the floor or player: short heavy metal punch | arm jab strike (boss_arm.gd), no sound | none | 0.5 | no | 2 | P2 |
| `sfx_boss_arm_hurt` | Knuckle weakpoint struck: metal crack and a hydraulic hiss of pain | `Events.boss_weakpoint_destroyed` precursor / `BossPartDamageable.damaged` (enemies/boss/boss_part_damageable.gd) | none | 0.4 | no | 3 | P2 |
| `sfx_boss_arm_tear` | An arm tears out of its socket: long metal shriek dropping, the rip, slag gush | `BossArm.destroyed` -> boss_audio.gd:173 | `_arm_tear` (boss_sfx_synth.gd:189), 1.5 s | 1.5 | no | 1 | P2 |
| `sfx_boss_petals_drop` | Four armour plates hit the floor one after another: dull inharmonic clangs | `petals_dropped` -> boss_audio.gd:192 | `_petals_drop` (boss_sfx_synth.gd:213), 1.6 s | 1.6 | no | 1 | P2 |
| `sfx_boss_geyser_crack` | Floor cracks, then slag boils up (before a geyser) | `geyser_started` -> boss_audio.gd:200; levels/level5/l5_slag_geyser.gd | `_geyser_crack` (boss_sfx_synth.gd:236), 1.1 s | 1.1 | no | 1 | P2 |
| `sfx_boss_geyser_erupt` | Slag geyser erupts: roaring jet of molten metal, spitting | levels/level5/l5_slag_geyser.gd, no sound | none | 1.6 | no | 2 | P2 |
| `sfx_boss_plasma_chime` | Plasma bolt parry chime: the triad climbing step by step | boss_audio.gd:164 kind plasma; also `BossCore` chime (enemies/boss/boss_core.gd:113) | `_plasma_chime` (boss_sfx_synth.gd:255), 0.95 s; duplicate in `BossCoreAudio.build_chime` (enemies/boss/boss_core_audio.gd:10), 0.9 s | 0.95 | no | 1 | P2 |
| `sfx_boss_plasma_bolt_fly` | Plasma bolt travelling through the air: fizzing hum with a doppler feel | `BossPlasmaBolt` (enemies/boss/boss_plasma_bolt.gd), no sound | none | 0.8 | yes | 1 | P2 |
| `sfx_boss_plasma_impact` | Plasma bolt hits a wall or the player: sizzling burst | boss_plasma_bolt.gd, no sound | none | 0.6 | no | 2 | P2 |
| `sfx_boss_flame_roar` | Furnace breath: iris snaps wide and the core roars, swelling noise with a sub growl (2.3 s) | boss_audio.gd:164 kind breath; also `BossCore` roar (boss_core.gd:118) | `_flame_roar` (boss_sfx_synth.gd:272), 2.3 s; duplicate `BossCoreAudio.build_roar` (boss_core_audio.gd:22) | 2.3 | no | 1 | P2 |
| `sfx_boss_cable_groan` | Cable under strain: stressed steel tone creeping up, stick-slip creaks (1.5 s taut tell) | `BossCable.taut_changed` -> boss_audio.gd:187; issue #556 | `_cable_groan` (boss_sfx_synth.gd:294), 1.6 s | 1.6 | no | 1 | P2 |
| `sfx_boss_lash_chime` | Cable lash parry chime: quick triplet of the triad | `BossCable.lashed` -> boss_audio.gd:181 | `_lash_chime` (boss_sfx_synth.gd:319), 0.5 s | 0.5 | no | 1 | P2 |
| `sfx_boss_lash_crack` | Whip-crack as the lash lands: sharp snap, tail, floor thump | boss_audio.gd:181 | `_lash_crack` (boss_sfx_synth.gd:333), 0.55 s | 0.55 | no | 2 | P2 |
| `sfx_boss_cable_cut` | Cable cut at its anchor: steel snap, loose twang, heavy drop | `BossCable.cut` -> boss_audio.gd:177; `Events.boss_weakpoint_destroyed` (autoload/events.gd:99) | `_cable_cut` (boss_sfx_synth.gd:350), 1.1 s | 1.1 | no | 2 | P2 |
| `sfx_boss_iris_open` | Core's eye opens: shutter grind then a huge rising roar settling to a held growl | `iris_opened` -> boss_audio.gd:196 | `_iris_open` (boss_sfx_synth.gd:371), 2.0 s | 2 | no | 1 | P2 |
| `sfx_boss_core_hurt` | Core takes damage: deep metal clang and a spark crackle | `BossCore` damage (enemies/boss/boss_core.gd), no sound | none | 0.4 | no | 3 | P2 |
| `sfx_boss_core_crash` | Core crashes onto the plinth: biggest sound in the game, sub drop, crushed metal, collapsing debris | `Events.boss_weakpoint_destroyed` last anchor -> boss_audio.gd:216 (delay 0.45 s) | `_core_crash` (boss_sfx_synth.gd:397), 2.8 s | 2.8 | no | 1 | P2 |
| `sfx_boss_phase_horn` | Colossal two-note horn (low fifth), swelling, brass-bright alarm that something new is awake | `Events.boss_phase_changed` (autoload/events.gd:96) -> boss_audio.gd:210 | `_phase_horn` (boss_sfx_synth.gd:422), 2.6 s | 2.6 | no | 1 | P2 |
| `sfx_boss_end_silence` | Last low breath of the machine falling away to nothing; everything else is cut | `Events.boss_defeated` (autoload/events.gd:104) -> boss_audio.gd:222 | `_end_silence` (boss_sfx_synth.gd:445), 0.9 s | 0.9 | no | 1 | P2 |
| `sfx_boss_intro_wake` | The wreck wakes: deep structural groan, pistons and cables starting up (fight start) | `Events.boss_started` (autoload/events.gd:93) -> boss_audio.gd:206 (no cue today) | none | 3 | no | 1 | P2 |
| `sfx_boss_window_open` | Vulnerable window opens: steam vent, plates shifting, glowing weakpoint charge | `Events.boss_window` (autoload/events.gd:102) | none | 0.8 | no | 1 | P2 |
| `sfx_boss_slag_flood_loop` | Phase 2: slag flooding the floor, thick molten bubbling and hiss | l5_boss_heart.gd (#563 phase 2 flood), no sound | none | 4 | yes | 1 | P2 |
| `sfx_boss_supply_drop` | Refill drops in a window: soft mechanical release and a pickup-ready ping | `SupplyStation` (levels/level5/l5_supply_station.gd), no sound | none | 0.5 | no | 2 | P2 |

## 7. World (doors, props, pickups, breakables, Ledger)

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_world_arena_door_lock` | Arena door slams shut behind you: heavy grind then thud | `ArenaDoor.locked` (levels/arena/arena_door.gd:57, `lock` :48) on `Events.arena_started` (autoload/events.gd:40); planned in issue #693 | none | 1.2 | no | 2 | P2 |
| `sfx_world_arena_door_unlock` | Arena door opens after the fight: lighter clang with a rising servo | `ArenaDoor.unlocked` (arena_door.gd:82, `unlock` :73) on `Events.arena_cleared` (autoload/events.gd:42); issue #693 | none | 1 | no | 2 | P2 |
| `sfx_world_arena_alarm` | Short klaxon/horn as the arena locks and the fight begins (no music) | `Events.arena_started` (autoload/events.gd:40) | none | 1 | no | 1 | P2 |
| `sfx_world_wave_incoming` | Next wave warning: low horn pulse and chute rattle | `Events.wave_started` (autoload/events.gd:44) | none | 0.8 | no | 1 | P2 |
| `sfx_world_arena_clear` | Arena cleared: relieved descending sting of settling metal and a bright all-clear ping | `Events.arena_cleared` (autoload/events.gd:42) | none | 1.5 | no | 1 | P2 |
| `sfx_world_shutter_open` | Blast shutter opens: pneumatic lock-release clunk, hydraulic hiss, track slide | `BlastShutter._play_hiss` (levels/props/blast_shutter.gd:95) | `ArenaPropSfxSynth.get_shutter_hiss_stream` (levels/props/arena_prop_sfx_synth.gd:56), 0.56 s | 0.8 | no | 2 | P2 |
| `sfx_world_shutter_close` | Blast shutter slams and seals (boss entry, fight trigger) | BlastShutter close (blast_shutter.gd), no sound | none | 0.8 | no | 2 | P2 |
| `sfx_world_chute_clang` | Spawn chute latch slam, duct ring and dust puff right before an enemy drops out | `SpawnChute._trigger_tell` (levels/props/spawn_chute.gd:179) | `ArenaPropSfxSynth.get_chute_clang_stream` (arena_prop_sfx_synth.gd:115), 0.46 s | 0.5 | no | 3 | P2 |
| `sfx_world_chute_drop` | Enemy dropped out of a chute: metal scrape and a thump on the floor | SpawnChute spawn moment (spawn_chute.gd), no sound | none | 0.5 | no | 2 | P2 |
| `sfx_world_vent_hiss_rise` | Furnace vent tell: steam hiss that climbs in level and brightness | `FurnaceVent._on_phase_entered` TELL (levels/props/furnace_vent.gd:248-249) | `FurnaceVent._build_noise_stream` rising (furnace_vent.gd:474), 1.5 s | 1.5 | no | 1 | P2 |
| `sfx_world_vent_roar_loop` | Live steam column: white-hot roar with a slow rumble | furnace_vent.gd:253 (ACTIVE) | `_build_noise_stream` loop (furnace_vent.gd:474), 1.0 s | 1 | yes | 1 | P2 |
| `sfx_world_vent_clang` | Vent latch clang at tell start and cooldown | furnace_vent.gd:248, :257 | reuses chute clang | 0.5 | no | 2 | P2 |
| `sfx_pickup_health_small` | Health pickup: warm rising chime with a small metallic click | `Events.pickup_collected` kind health (autoload/events.gd:76; pickups/pickup.gd:59, scene pickups/health_small.tscn) | none | 0.45 | no | 2 | P2 |
| `sfx_pickup_health_large` | Large health pickup: fuller two-tone chime and a soft whoosh | pickups/health_large.tscn via pickup.gd:59 | none | 0.7 | no | 2 | P2 |
| `sfx_pickup_ammo_rifle` | Rifle ammo pickup: chunky metal mag scoop | kind ammo_rifle (pickups/ammo_rifle_pickup.tscn) | none | 0.4 | no | 2 | P2 |
| `sfx_pickup_ammo_volley` | Shotgun shells pickup: rattle of shells in a pouch | kind ammo_volley (pickups/ammo_volley_pickup.tscn) | none | 0.45 | no | 2 | P2 |
| `sfx_pickup_satchel` | Satchel charge pickup: canvas thump and a fuse-switch click | kind satchel (pickups/satchel_pickup.tscn; `Events.satchels_changed` :69) | none | 0.5 | no | 2 | P2 |
| `sfx_pickup_supply_respawn` | Supply station restocks: soft mechanical pop and a hum | SupplyStation respawn (levels/level5/l5_supply_station.gd) | none | 0.5 | no | 1 | P3 |
| `sfx_pickup_tool_unlock` | Grapple and tool pickup: big warm discovery sting of unlocking mechanism and a bright resonant chime | `Events.tool_unlocked` (autoload/events.gd:79) from pickups/tool_pickup.gd | none | 1.5 | no | 1 | P3 |
| `sfx_break_wood_crate` | Wooden crate smashes: splintering crunch and planks falling | issue #631 (`BreakableProp` art/props/breakables/breakable_prop.gd, kind crate); issue #628 | none | 0.6 | no | 3 | P2 |
| `sfx_break_cover_crate` | Cover crate bursts: deeper, heavier splintering crack and thud | issue #631 (cover crates) | none | 0.8 | no | 2 | P2 |
| `sfx_break_metal_drum` | Oil drum bursts: dented metal bang and a sloshing clatter | issue #631 (kind drum) | none | 0.7 | no | 3 | P2 |
| `sfx_break_glass_lamp` | Lamp shatters: glass pop, tinkle and sparks | issue #631 (kind lamp) | none | 0.6 | no | 3 | P2 |
| `sfx_break_jar` | Jar breaks: ceramic crack and shards skittering | issue #631 (kind jar) | none | 0.5 | no | 3 | P2 |
| `sfx_break_junk` | Scrap pile collapses: clattering metal and rubble | issue #631 (kind junk) | none | 0.6 | no | 3 | P2 |
| `sfx_break_prop_hit` | Marked prop or cover crate takes a hit but holds (crate breaks after 2 hits) | breakable hit (issue #628) | none | 0.2 | no | 3 | P2 |
| `sfx_world_salvage_mark_break` | Bone-white rivet-mark prop breaks with an extra papery ink crackle (Salvage piece) | issue #631 (kind rivet_mark) + Ledger `salvage` | none | 0.5 | no | 2 | P3 |
| `sfx_world_padlock_break` | Padlock on a secret snaps when its amber weakpoint is shot: metal crack and a clatter | Secret padlock weakpoint (design/DESIGN.md Ledger Secrets; `EnemyWeakpoint` enemies/base/enemy_weakpoint.gd), no sound | none | 0.6 | no | 2 | P3 |
| `sfx_world_secret_open` | Secret area opens: grinding stone/metal slab and a dusty exhale | grapple/satchel secret (levels/level2/l2_c2b_cable_catwalk.gd, level3 shortcuts), no sound | none | 1.4 | no | 1 | P3 |
| `sfx_world_barricade_break` | Cracked barricade blown by a satchel: concrete burst and a rubble avalanche | levels/level3/l3_cracked_barricade.gd, no sound | none | 1.5 | no | 2 | P2 |
| `sfx_world_exit_open` | Level exit opens: warm ringing metal door and a soft hum | `LevelExit._on_arena_cleared` (levels/level1/level_exit.gd:53) | none | 1.2 | no | 1 | P3 |
| `sfx_world_checkpoint` | Checkpoint reached: small bright confirm tick | levels/arena/arena_checkpoint.gd | none | 0.5 | no | 1 | P3 |
| `sfx_ledger_remnant` | Remnant (a dead person's belonging) found: soft bone tick and a low short bell | `Events.ledger_item_found` kind remnant (autoload/events.gd:83) -> `LedgerAudio._on_item_found` (audio/ledger_audio.gd:105) | `LedgerAudioSynth._remnant` (audio/ledger_audio_synth.gd:72), 0.4 s | 0.4 | no | 2 | P3 |
| `sfx_ledger_salvage` | Salvage piece counted: very light tick (the break sound is separate) | ledger_audio.gd:105 kind salvage | `_salvage` (ledger_audio_synth.gd:89), 0.09 s | 0.12 | no | 3 | P3 |
| `sfx_ledger_secret` | Secret found: latch click and a dry wooden creak | ledger_audio.gd:105 kind secret | `_secret` (ledger_audio_synth.gd:105), 0.6 s | 0.6 | no | 2 | P3 |
| `sfx_ledger_contraband` | Contraband found: sparse low stinger of two sub thuds and a detuned drone | ledger_audio.gd:105 kind contraband | `_contraband` (ledger_audio_synth.gd:136), 0.9 s | 0.9 | no | 1 | P3 |
| `sfx_ledger_mark_complete` | Mark completed: ink-stamp thump with a short ring-out | `Events.ledger_mark_completed` (autoload/events.gd:86) -> ledger_audio.gd:121 | `_mark` (ledger_audio_synth.gd:153), 0.8 s | 0.8 | no | 1 | P3 |

## 8. UI

UI sounds are not positional. Keep them short, comic-book/paper/ink flavoured, none longer than 2 s except stings.

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_ui_hover` | Menu button hover/focus: tiny paper-and-ink tick | `ComicButton` mouse_entered/focus_entered (ui/menu/comic_button.gd:111, :119); death screen buttons (ui/death/death_screen.gd:360, :364) | none | 0.08 | no | 3 | P3 |
| `sfx_ui_click` | Button confirm: chunky stamp-press click | `Button.pressed` in ui/menu/main_menu.gd, ui/pause/pause_menu.gd:262-266, death_screen.gd:208-209 | none | 0.2 | no | 2 | P3 |
| `sfx_ui_back` | Back/cancel: softer lower tick | options and upgrades close (pause_menu.gd:164, :181), ui_cancel | none | 0.2 | no | 2 | P3 |
| `sfx_ui_start_game` | Play pressed in the main menu: heavier stamp and a rising whoosh | ui/menu/main_menu.gd (level row / demo entry buttons) | none | 0.7 | no | 1 | P3 |
| `sfx_ui_slider_tick` | Slider step tick (volume, sensitivity, FOV); pitch shifts with the value at runtime | ui/options/options_menu.gd, ui/pause/pause_menu.gd:329, :335 | none | 0.05 | no | 2 | P3 |
| `sfx_ui_toggle_on` | Checkbox/toggle switched on: clicky snap | ui/options/options_menu.gd | none | 0.12 | no | 1 | P3 |
| `sfx_ui_toggle_off` | Toggle switched off: softer descending click | ui/options/options_menu.gd | none | 0.12 | no | 1 | P3 |
| `sfx_ui_pause_open` | Game pauses: low thud and a muffled world-dampening swoosh | `PauseMenu.pause_changed(true)` (ui/pause/pause_menu.gd:21) | none | 0.35 | no | 1 | P3 |
| `sfx_ui_pause_close` | Game resumes: reverse swoosh and a light snap | pause_menu.gd:21 `resumed` (:22) | none | 0.3 | no | 1 | P3 |
| `sfx_ui_death_screen` | Death screen appears: heavy slow stamp with a dying electric buzz | `DeathScreen.opened` (ui/death/death_screen.gd:16) | none | 1.5 | no | 1 | P3 |
| `sfx_ui_level_clear_sting` | Level cleared: big, triumphant-but-grim machine-and-metal sting (not music): heavy impact, ringing steel, release of steam | `Events.level_completed` (autoload/events.gd:47); `LevelClearScreen.opened` (ui/level_clear/level_clear_screen.gd:6) | none | 2.5 | no | 1 | P3 |
| `sfx_ui_tally_tick` | Counting-up tick for time and Ledger numbers on the level-clear card | level_clear_screen.gd (tally) | none | 0.06 | no | 2 | P3 |
| `sfx_ui_new_best` | New best time stamp | level_clear_screen.gd / speedrun timer (ui/hud/speedrun_timer.gd) | none | 0.8 | no | 1 | P3 |
| `sfx_ui_skill_buy` | Skill bought: heavy iron clunk with a steel ring (down, heavy) | `SkillSfx.play_buy` (audio/skills/skill_sfx.gd) from ui/skills/upgrades_screen.gd:138 | `SkillUiSfxSynth._synth_buy` (audio/skills/skill_ui_sfx_synth.gd:102), baked buy.wav, 0.42 s | 0.45 | no | 1 | P3 |
| `sfx_ui_skill_refund` | Skill refunded: three descending pawl clicks and a loose spring thunk | upgrades_screen.gd:149 `play_refund` | `_synth_refund` (skill_ui_sfx_synth.gd:125), baked refund.wav, 0.36 s | 0.4 | no | 1 | P3 |
| `sfx_ui_skill_denied` | Cannot afford or locked: two dull low knocks | upgrades_screen.gd:141, :146 `play_denied` | `_synth_denied` (skill_ui_sfx_synth.gd:178), baked denied.wav, 0.17 s | 0.2 | no | 1 | P3 |
| `sfx_ui_skill_point_earned` | Skill point earned: two struck-pipe chimes a fifth apart, rising (also the in-game point award) | `Events.skill_point_awarded` (autoload/events.gd:114); `SkillSfx.play_point_earned` (skill_sfx.gd:46) is not wired to the event today | `_synth_point_earned` (skill_ui_sfx_synth.gd:152), baked point_earned.wav, 0.5 s | 0.55 | no | 1 | P3 |
| `sfx_ui_upgrades_open` | Upgrades screen opens: terminal power-up blip and mechanical shuffle | `Events.skills_open_changed` (autoload/events.gd:117) | none | 0.4 | no | 1 | P3 |
| `sfx_ui_ledger_page` | Ledger page opened or turned: heavy paper page flip and ink rustle | Ledger page UI (autoload/ledger.gd), `ComicPageOverlay` (ui/menu/comic_page_overlay.gd) | none | 0.45 | no | 3 | P3 |
| `sfx_ui_story_caption` | Story caption slides in: soft ink swipe and a faint stamp | ui/story/story_captions.gd | none | 0.3 | no | 2 | P3 |
| `sfx_ui_hud_ammo_low` | Low-ammo warning tick on the HUD counter | `Events.ammo_changed` (autoload/events.gd:24) when mag low | none | 0.2 | no | 1 | P3 |

## 9. Ambience (beds and one-shots, no music)

Ambience beds are 20-30 s seamless loops (ElevenLabs loop option) played under the traversal walks, faded out on `arena_started` and back in on `arena_cleared`. One-shots are random, timed and placed by `TraversalAmbience`. Settings from the level READMEs.

| id | what the player experiences | trigger | current source | dur (s) | loop | vars | prio |
|---|---|---|---|---|---|---|---|
| `sfx_amb_l1_wind_loop` | Level 1 Abandoned Outskirts: low rumble with gusting sand hiss, dry open dusty plain, wreck far on the horizon | `TraversalAmbience` bed `outskirts` (audio/ambience/traversal_ambience.gd:41; levels/level1/level_1.tscn:50) | `AmbienceSynth._wind` (audio/ambience/ambience_synth.gd:47), 16 s loop | 24 | yes | 1 | P3 |
| `sfx_amb_l1_knock` | Loose sheet-metal knocks in the wind (1-3 hits) | traversal_ambience.gd:119 `_play_one_shot` kind knock | `_knock` (ambience_synth.gd:79), 3 variants | 1.5 | no | 3 | P3 |
| `sfx_amb_l1_skitter` | Small stones running over sheet and sand | traversal_ambience.gd:119 kind skitter | `_skitter` (ambience_synth.gd:99), 2 variants | 1.2 | no | 2 | P3 |
| `sfx_amb_wreck_groan` | A huge hull bending very far away: slow sagging low tone, creak, echo (shared by all levels, mixed nearer in L3) | traversal_ambience.gd:119 kind groan, min gap 25 s (`GROAN_MIN_GAP_S`) | `_groan` (ambience_synth.gd:115), 2 variants | 6 | no | 3 | P3 |
| `sfx_amb_l2_wind_loop` | Level 2 Outpost 1 Junkyard: wind whistling through stacked scrap, hanging chains and cables | bed `junkyard` (audio/ambience/ambience_bed_synth.gd; levels/level2/level_2.tscn:150) | `_junk_wind` (ambience_bed_synth.gd), 16 s loop | 24 | yes | 1 | P3 |
| `sfx_amb_l2_cable_creak` | Strained hanging cable creaking | kind knock in junkyard bed | `_cable_creak`, 3 variants | 2 | no | 3 | P3 |
| `sfx_amb_l2_crusher` | Distant crusher grinding and thumping (A1 crusher pit) | kind skitter in junkyard bed | `_crusher`, 2 variants | 3 | no | 2 | P3 |
| `sfx_amb_l2_kite_far` | A Scrap Kite crying far off across the yard (metal squeal, no voice) | kind far in junkyard bed (interval 18-40 s) | `_kite_cry`, 2 variants | 2 | no | 2 | P3 |
| `sfx_amb_l2_conduit_hum_loop` | Humming conduits on the cable catwalk (C2B): steady electrical hum | levels/level2/l2_c2b_cable_catwalk.gd, no sound | none | 8 | yes | 1 | P3 |
| `sfx_amb_l3_wind_loop` | Level 3 The Street: wind down a dead street, flapping tarps and loose signs | bed `dead_street` (ambience_bed_synth.gd; levels/level3/level_3.tscn:109) | dead-street wind (ambience_bed_synth.gd), 16 s loop | 24 | yes | 1 | P3 |
| `sfx_amb_l3_tarp_flap` | A tarp snapping in the wind | kind knock in dead_street bed | tarp flap, 3 variants | 1.5 | no | 3 | P3 |
| `sfx_amb_l3_broken_pa` | A broken public-address speaker stuttering static and a dying tone (no speech) | kind skitter in dead_street bed | broken PA, 2 variants | 3 | no | 2 | P3 |
| `sfx_amb_l3_gunfire_echo` | Distant gunfire echo rolling down the street | kind far in dead_street bed | gunfire echo, 2 variants | 2.5 | no | 2 | P3 |
| `sfx_amb_l4_wind_loop` | Level 4 Outpost 2 military cordon: wind through concrete, floodlight hum, thin radio hiss (trench and armory) | planned in issue #606; levels/level4 (C4A trench, C4B armory) has no ambience node | none | 24 | yes | 1 | P3 |
| `sfx_amb_l4_artillery` | Distant artillery thump aimed at the wreck, with a long rolling echo | issue #606 one-shot | none | 3.5 | no | 3 | P3 |
| `sfx_amb_l4_radio_static` | Burst of radio static and a dying carrier tone (no speech) | issue #606 one-shot | none | 2 | no | 2 | P3 |
| `sfx_amb_l4_floodlight_hum_loop` | Floodlight transformer hum with an occasional buzz (spatial emitter near lights) | issue #606 prop loop | none | 8 | yes | 1 | P3 |
| `sfx_amb_l5_interior_loop` | Level 5 Inside the Factory: low furnace roar, cavernous machine rumble, steady piston thuds every 3.4 s (`PISTON_PERIOD_S`) | planned in issue #606; levels/level5 (C5A breach intake, C5B spine catwalk) | none | 26 | yes | 1 | P3 |
| `sfx_amb_l5_piston_thud` | A giant piston thud, for the 3.4 s piston rhythm | issue #606 one-shot locked to `PISTON_PERIOD_S` | none | 1 | no | 3 | P3 |
| `sfx_amb_l5_cable_creak` | Heavy siphon cable creaking under tension inside the machine | issue #606 one-shot | none | 2.5 | no | 3 | P3 |
| `sfx_amb_l5_core_groan` | Metal groan from the core deep in the factory | issue #606 one-shot | none | 5 | no | 2 | P3 |
| `sfx_amb_l5_wake_drop` | The wreck wakes at the Spine Catwalk: sub-bass mechanical groan and shudder, other layers duck | planned `TraversalAmbience.play_wake_drop()` (issue #606; `wreck_woke` signal in levels/level5/l5_c5b_spine_catwalk.gd) | none | 6 | no | 1 | P3 |
| `sfx_amb_boss_stage_loop` | Boss stage, the Heart of the Wreck: enormous hall, turbine fins turning, slag bubbling far below, deep furnace breath | levels/level5/l5_boss_heart.tscn (no ambience node) | none | 28 | yes | 1 | P3 |
| `sfx_amb_windmill_loop` | Level 1 Windmill Basin: slow creaking wheel and squeaking bearing (spatial emitter on the windmill) | levels/level1/l1_a2_windmill_basin.tscn, no sound | none | 10 | yes | 1 | P3 |
| `sfx_amb_turbine_fin_loop` | Boss hall turbine fins turning: low whooshing chop | levels/level5/l5_boss_heart.tscn, no sound | none | 8 | yes | 1 | P3 |

## Events with a player-facing moment and no sound yet (cross-check)

| Events signal | line | covered by |
|---|---|---|
| `player_damaged / player_died / player_respawned` | 6 / 8 / 15 | sfx_player_hurt, sfx_player_death, sfx_player_respawn, sfx_ui_death_screen |
| `player_health_changed` | 10 | sfx_player_heartbeat_low_health (#692) |
| `weapon_fired / weapon_mode_changed / ammo_changed` | 19 / 21 / 24 | weapon fire and switch (have sound); reload, dry fire, low ammo (new) |
| `hit_landed (damage <= 0)` | 28 | sfx_combat_impact_dirt/stone/metal |
| `enemy_killed` | 37 | sfx_combat_kill_weakpoint, sfx_combat_gore_gib |
| `arena_started / arena_cleared / wave_started` | 40 / 42 / 44 | door lock/unlock, alarm, arena clear, wave incoming |
| `level_completed` | 47 | sfx_ui_level_clear_sting |
| `rage_changed / rage_activated / rage_ended / rage_burst` | 51 / 53 / 55 / 57 | sfx_rage_* (all new) |
| `grapple_target_changed / started / ended` | 61 / 63 / 65 | sfx_grapple_* (launch, loop, arrival have sound) |
| `player_landed` | 67 | sfx_player_land_* (one sound today) |
| `satchels_changed / explosion` | 69 / 73 | sfx_pickup_satchel, sfx_satchel_blast |
| `parry_succeeded` | 71 | sfx_combat_parry_clang (has sound) |
| `pickup_collected` | 76 | sfx_pickup_* (all new) |
| `tool_unlocked` | 79 | sfx_pickup_tool_unlock |
| `ledger_item_found / ledger_mark_completed / ledger_first_mark` | 83 / 86 / 89 | sfx_ledger_* (have sound); first_mark deliberately silent, the skill-point sound covers it |
| `boss_started / boss_phase_changed / boss_weakpoint_destroyed / boss_window / boss_defeated` | 93 / 96 / 99 / 102 / 104 | sfx_boss_intro_wake, phase_horn, arm_tear/cable_cut/core_crash, window_open, end_silence |
| `skill_points_changed / skills_changed / skill_point_awarded / skills_open_changed` | 108 / 111 / 114 / 117 | sfx_ui_skill_point_earned, sfx_ui_upgrades_open |
| `restart_requested` | 13 | sfx_ui_click |

## Totals

- Distinct sounds: **216** (23 of them loops).
- Total generations including variations: **398**.

| priority | distinct sounds | generations |
|---|---|---|
| P1 | 25 | 77 |
| P2 | 128 | 222 |
| P3 | 63 | 99 |
| total | 216 | 398 |

| category | distinct sounds | generations |
|---|---|---|
| 1. Weapons (Multi-F gun) | 10 | 25 |
| 2. Combat feedback (hits, parry, kills) | 12 | 35 |
| 3. Player (movement, damage, grapple, satchel, Rage) | 26 | 56 |
| 4. Skills (skill-tree effects heard in play) | 10 | 15 |
| 5. Enemies | 47 | 82 |
| 6. Boss: the Heart of the Wreck (D-004) | 28 | 39 |
| 7. World (doors, props, pickups, breakables, Ledger) | 37 | 70 |
| 8. UI | 21 | 30 |
| 9. Ambience (beds and one-shots, no music) | 25 | 46 |

## Code locations that need changing to play files instead of synth

One line each (all under `game/`). Replace the synth call with a `load("res://audio/sfx/<group>/<id>_<take>.wav")` (or `.ogg`) and pick a take at random per play; keep the existing pools, buses, pitch jitter and tuning keys.

- `audio/weapons/weapon_audio.gd:171-198` (`_load_streams` / `_load_or_synth`): load takes of `sfx_weapon_*_fire` and `sfx_weapon_mode_switch` instead of `WeaponSfxSynth`; add reload, dry-fire and rage-shot playback (needs a signal or `ammo_changed` hook from `weapons/multi_f/multi_f.gd:126,240,244`).
- `audio/weapons/weapon_sfx_synth.gd` and `audio/dev/weapon_audio_waveform_proof.gd`: delete or park under dev once files ship (baked `audio/sfx/weapons/*.wav` become the old placeholders).
- `audio/combat_audio.gd:183-190` (`_build_streams`) and `get_stream` (:142): load `sfx_combat_*` takes; add pools for the new cues (parry swing, melee hit, kill weakpoint, impacts).
- `audio/combat_sfx_synth.gd`: remove the player cues (:17, :77, :126, :187) and the Pouncer builders (:233-397) after both consumers switch.
- `audio/jackal_pouncer_audio.gd` (`SynthScript` preload at :11, stream build in `_ready`): load `sfx_enemy_pouncer_*` files; whistle is stretched by pitch to the tell length instead of rebuilt per duration. Also `enemies/jackal_pouncer/pouncer_whistle.gd:15` (`_make_sweep`) can be deleted.
- `audio/sfx/jackal_claw/*` and `audio/jackal_claw_audio.gd:10,18`: swap baked synth WAVs for new takes (same `<cue>_<take>.wav` naming works unchanged), delete `bake.gd` and the synth.
- `audio/sfx/scrap_kite/*` and `audio/scrap_kite_audio.gd:21,165`: swap baked WAVs for new files, delete `bake.gd` and the synth; `audio/kite_audio.gd` stays a muted shim.
- `audio/brute_audio.gd:10` (`SynthScript`) and `audio/sfx/brute/brute_sfx_synth.gd`: load files for all 10 cues plus new footstep, pain and death; loops stay `LOOP_FORWARD`.
- `enemies/brute/brute_whine.gd` and `enemies/brute/brute.gd:130`: replace `BruteWhineScript.build(...)` with `sfx_enemy_brute_whine`; stretch with `pitch_scale` for `brute_gatling_spinup_s`.
- `audio/herald_audio.gd:10` and `audio/sfx/herald/herald_sfx_synth.gd`: load files for 6 cues plus new pain.
- `audio/boss_audio.gd:21` and `audio/sfx/boss/boss_sfx_synth.gd`: load files per cue (`CUES` list stays as the id map); add the new boss cues in `TELL_CUES`/`CUE_DB`.
- `enemies/boss/boss_core_audio.gd` and `enemies/boss/boss_core.gd:510-511`: delete the synth chime/roar; reuse `sfx_boss_plasma_chime` and `sfx_boss_flame_roar` from `BossAudio`.
- `enemies/base/enemy_audio_synth.gd:21-160` and `enemies/base/enemy_presence_audio.gd:9`: `get_cue_stream` should load `sfx_enemy_claw_presence_loop` and `sfx_enemy_pouncer_hiss_loop` (loop flags set on import).
- `audio/player/player_sfx_synth.gd` and `audio/player/player_movement_audio.gd:10,61,75`: replace `get_step/get_jump/get_landing` with material-keyed takes (sand, concrete, scrap, metal, grating; soft/hard/metal landing); extend `_floor_is_metal` (:92) into a material lookup by collider group.
- `audio/grapple/grapple_sfx_synth.gd` and `vfx/grapple/grapple_fx.gd:14,209-218`: load the three grapple files; add lock-on tick on `Events.grapple_target_changed`.
- `audio/sfx/satchel_blast_synth.gd` and `vfx/explosion/explosion_vfx.gd:23,264-269`: load `sfx_satchel_blast` takes; add a separate Rage Burst sound on `Events.rage_burst`.
- `audio/skills/skill_sfx_synth.gd` and `vfx/skills/skill_fx.gd:9,111` plus `comet_shockwave.gd:16`, `deadeye_pierce.gd:25`, `deadeye_streak.gd:24`, `domino_ripple.gd:14`, `second_round_glint.gd:17`: load files instead of `SfxSynth.*`.
- `audio/skills/skill_ui_sfx_synth.gd`, `audio/skills/skill_sfx.gd:74` (`_load_stream`) and baked `audio/skills/*.wav`: replace with new files; wire `play_point_earned` to `Events.skill_point_awarded` (`autoload/events.gd:114`).
- `audio/ledger_audio_synth.gd` and `audio/ledger_audio.gd:13,48`: load the five Ledger files instead of `SynthScript.build`.
- `levels/props/arena_prop_sfx_synth.gd`, `levels/props/blast_shutter.gd:9,68`, `levels/props/spawn_chute.gd:10,157`: load shutter-open and chute-clang files; add shutter-close and chute-drop.
- `levels/props/furnace_vent.gd:76-77,461-500` (`get_hiss_stream`, `get_roar_stream`, `_build_noise_stream`): load files; the clang reuses the chute clang.
- `audio/ambience/ambience_synth.gd` and `audio/ambience/ambience_bed_synth.gd`, called from `audio/ambience/traversal_ambience.gd:9-10,119`: load beds and one-shots from files; add L4, L5 and boss beds and `play_wake_drop()` (issue #606).
- New code, no synth to replace: door audio (`ArenaDoor.locked/unlocked`, issue #693), breakables (`art/props/breakables/breakable_prop.gd`, issues #628/#631), low-health heartbeat (issue #692), pickups (`pickups/pickup.gd:59`), rage cues (`player/rage.gd:48,124`, `player/abilities/rage_burst.gd:69`, `rage_dash.gd:64`), player hurt/death (`autoload/events.gd:6,8`), parry swing and melee (`player/abilities/parry.gd:8,9`), UI sounds (`ui/menu/comic_button.gd:111,119`, `ui/pause/pause_menu.gd:262`, `ui/death/death_screen.gd:208`, `ui/level_clear/level_clear_screen.gd:6`), combined wiring from issue #702 (`game/core/combat_fx.tscn`, so Levels 2+ get `combat_audio.tscn`, which today is mounted only in `levels/level1/level_1.tscn`).
- `audio/audio_buses.gd`: no change except confirming the `SFX`, `UI` and `Ambience` bus names stay.

## Open GitHub issues that mention audio (read for planned sounds)

- #693 arena door lock/unlock sounds; #631 and #628 breakables (material sounds, comic words); #692 low-health heartbeat; #606 L4 and L5 ambience plus `play_wake_drop()`; #556 siphon cable groan/lash; #554 boss Piston Arms; #702 wire all combat FX and audio into every level.
- Issues #690 (Options reset) and #702 touch audio only indirectly; no extra sounds beyond the UI click.
