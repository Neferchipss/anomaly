---
name: elevenlabs-sfx-prompter
description: Write ElevenLabs Sound Effects (text-to-sound-effects) prompts and settings for Anomaly's game SFX — weapon shots, impacts, explosions, UI clicks, footsteps, creature tells, boss/mechanical sounds, ambience loops — with duration, prompt influence, loop, variations, naming, credit budget and licence record. Use whenever a task mentions ElevenLabs, sound effects, SFX generation, gunshots, impacts, footsteps, UI sounds, ambience beds, foley, or "make the sounds for X", or when driving ElevenLabs in NEFER's browser — even if the task only says "we need sounds for the grapple".
---

# ElevenLabs SFX prompter

Anomaly's sound effects are generated with **ElevenLabs Sound Effects** (text-to-sound-effects). Music is Suno (see `suno-prompter`); this skill is for everything else. Workers write the prompts into `game/audio/sfx/SFX-PROMPTS.md` and ship placeholders; the Opus orchestrator chat generates in NEFER's logged-in ElevenLabs tab; NEFER has the final ear.

## 0. Facts (researched 2026-12-10; every line has its source)

| Fact | Value | Source |
|---|---|---|
| Models | `eleven_text_to_sound_v2` (API default) and `eleven_text_to_sound_v3` ("SFX v3": follows multi-part prompts closer, better vocals/music, less clipping of high-frequency sounds like gongs/chimes) | https://elevenlabs.io/docs/api-reference/text-to-sound-effects/convert , https://elevenlabs.io/blog/sfx-v3-for-developers |
| v2 deprecation | v2 deprecated, to be removed 2027-03-01 | https://elevenlabs.io/docs/overview/capabilities/sound-effects |
| Duration | max 30 s per generation. Min: overview page says 0.1 s, API reference says `duration_seconds` "at least 0.5" (CONFLICT: use >= 0.5 s). Unset = model decides from prompt | https://elevenlabs.io/docs/overview/capabilities/sound-effects , API reference above |
| Looping | `loop: true` makes a seamless loop (end blends into start). **Only works with v2** ("Looping currently only works with eleven_text_to_sound_v2") | https://elevenlabs.io/blog/sfx-v3-for-developers , https://elevenlabs.io/docs/eleven-creative/playground/sound-effects |
| prompt_influence | 0..1, default 0.3 (30% in the UI). Higher = follows the prompt more literally AND less variable between generations; lower = more creative | API reference above, product guide above |
| Prompt length | capped at 450 characters (web UI) | https://elevenlabs.io/docs/eleven-creative/playground/sound-effects |
| Variations | the web UI creates **4 sound effects per generation** | same product guide |
| Output | MP3 default `mp3_44100_128`; MP3 192 kbps needs Creator tier+; PCM/WAV 44.1 kHz needs Pro+; docs list WAV 48 kHz for non-looping effects | API reference; capabilities page |
| Credit cost (measured 2026-12-10 in the web UI, v3) | about 7-8 credits for a 0.5 s generation, 28 at 2.0 s, 68 on Auto; one generation = 4 variations for that cost. The pricing page's "200 / 40 per s" did not match the UI. | measured: sfx/GENERATION-LOG.md |
| Free plan | 10,000 credits per month | https://elevenlabs.io/pricing |
| Free-plan licence | **No commercial licence.** Commercial licence is a paid-plan feature (Starter, 30,000 credits, $6/month). Help Center wording (quoted via a third party): "The free plan does not include a commercial license and cannot be used for any commercial purpose." | https://elevenlabs.io/pricing ; https://bigvu.tv/blog/elevenlabs-pricing-2026-plan-worth/ (secondary; official help-center page "Can I publish the content I generate on the platform?" returned 403, NOT confirmed first-hand) |

NOT confirmed: whether one web-UI click (4 variations) costs 200 credits or 4 x 200 (the docs say cost "varies with how many sound effects are produced and the duration of each"); whether Starter's commercial licence covers audio made earlier on the free plan (one third-party guide says only audio generated while subscribed — treat as no); exact v3 max duration; whether v3 has the same 30 s cap. **First task of any session: generate once, read the credit balance before and after, and confirm the cost still matches the measured numbers above.** Turn OFF the prompt auto-improve (magic wand) switch so the exact prompt generates.

Prompting facts from the docs (https://elevenlabs.io/docs/overview/capabilities/sound-effects , https://elevenlabs.io/docs/help-center/product/core-capabilities/sound-effects/how-do-i-prompt-for-sound-effects , https://elevenlabs.io/blog/sfx-v3-for-developers):
- It understands natural language and audio terms (impact, whoosh, ambience, one-shot, loop, stem, braam, glitch, drone, foley).
- Simple: "glass breaking". Better with detail: "high-quality, professionally recorded footsteps on grass, sound effects foley".
- Sequences work (list in order of occurrence) but the docs say generate each sound separately and combine in an editor for best quality.
- Wording matters: "a couple arguing in French" beat "a couple fighting in French". Try several phrasings.
- Exact counts ("triangle hit 4 times") are not always obeyed.
- If outputs drift from the prompt, raise prompt_influence above 0.3.
- Musical sounds are possible ("90s hip-hop drum loop, 90 BPM"), but our music is Suno.

Not in the docs (our own working vocabulary, verify by listening): "dry", "close-mic", "no reverb", "tail". They are plain English the model understands loosely; treat as hints, and trim tails in the editor.

## 1. Good at / bad at

Good: single clear events, impacts, whooshes, foley, mechanical clanks, ambience textures, stylized/exaggerated sounds, short stingers.
Bad: exact counts and exact timing, long multi-event sequences in one prompt, intelligible speech (not our need), guaranteed silence at the end (tails vary), guaranteed identical results (re-run = a different sound; that is how we get variations).

## 2. Settings per category

Assumes the web UI (4 results per click). Cost column uses the pricing page numbers (200 per auto-duration generation, 40/s manual); confirm per section 0.

| Category | Duration | prompt_influence | Loop | Notes |
|---|---|---|---|---|
| One-shot weapon shot | 0.8-1.5 s | 60-70% | off | short fixed duration keeps the tail short; cost at 1 s manual = 40 |
| Explosion | 2-3 s | 50-60% | off | allow a tail, trim to taste |
| Impact (bullet, hit, stomp) | 0.5-1 s | 60-70% | off | many variations needed |
| UI click / confirm | 0.5 s (min) | 70-80% | off | tiny, literal |
| Footsteps (one step) | 0.5-0.8 s | 60% | off | ask for a single step, 3-4 variations |
| Mechanical (reload, servo, grapple) | 1-2 s | 50-60% | off | name the parts: "slide rack", "winch" |
| Creature vocal tell (screech, growl) | 1-2 s | 40-50% | off | lower = more character; our creatures are machines |
| Boss/large mechanical | 2-4 s | 40-50% | off | exaggeration wanted |
| Ambience bed / loop | 20-30 s | 30-40% | **on (v2 only)** | seamless; use `eleven_text_to_sound_v2`; the UI Looping toggle |

Rules of thumb: setting a manual duration is both cheaper for short sounds and shortens the tail. Measured in the UI: cost scales with the set duration (~14 credits/s); Auto cost 68. Always set the duration. Use v3 for one-shots (follows prompts better), v2 for loops.

## 3. Prompt template

`[source/object] + [action] + [material/size] + [acoustic space & mic] + [character/style] + [envelope]`

Example skeleton: `Heavy revolver gunshot, single shot, large-caliber metal gun, dry close-mic, no reverb, punchy comic-book exaggerated bass thump with metallic snap, sharp attack, very short tail.`

Rules:
- Game SFX: one event per prompt; say "single", "one-shot", "dry", "close-mic", "no reverb", "no music", "no voice", "no background noise".
- No reverb tail unless the room matters (explosion in a big hall is the exception).
- Loops: write "seamless loop", turn Loop on, v2, 20-30 s, no distinct one-off events (no single gust that will repeat audibly).
- Positive description beats negatives; a short "no music, no voice" is still useful.
- Keep under 450 characters; ~150-250 is the sweet spot.
- Sequences: generate each part separately; layer in the editor.
- Use words for envelope: "sharp attack", "instant cutoff", "short decay", "long rumbling tail".
- Onomatopoeia helps flavor ("bang-CHK", "clank", "whoomp") but pair it with a source description.

## 4. Anomaly sonic direction

Anomaly is a comic-book first-person shooter (Hi-Fi RUSH / Borderlands comic punch) with heavy-metal adaptive music (Suno). World: scrap-metal, industrial wasteland. Enemies: mechanical scavengers (Jackals, Scrap Kite, Brute, Herald) and a giant mechanical boss.
- Punchy, exaggerated, chunky: a strong low thump plus a bright metallic snap.
- Sounds must read under loud metal music: avoid washy, low-mid mud and long reverb; favor sharp transients in the 2-5 kHz range ("crack", "snap", "clang") and a clear low "thump" for weight.
- Mechanical, metallic, scrap: rattling plates, servo whine, hydraulics, chains, sparks. No organic flesh sounds; creatures are machines with a cry (steam/servo/metal screech).
- Keep each role distinct in pitch and rhythm: player shots mid-high crack, enemy sounds lower/rattly, boss sounds huge and slow.

## 5. Variations and naming

- Every UI generation gives 4 results: keep the best 2-4 for frequent sounds (footsteps 4, impacts 3-4, shots 2-3, UI 1-2, one-offs like explosions 1-2).
- Do not tweak the prompt between takes of the same sound; re-generate with the same text (and a second click) to get siblings. Change wording only to fix a fault.
- Naming: `sfx_<category>_<name>_<nn>.mp3` (two-digit index), e.g. `sfx_weapon_pistol_shot_01.mp3`, `sfx_impact_scrap_metal_03.mp3`, `sfx_amb_wasteland_wind_loop_01.mp3`. Convert to `.ogg` for Godot (ffmpeg `-c:a libvorbis -q:a 5`), keep the mp3 out of the repo or in a `raw/` folder per lane rules. Trim silence, normalise peaks to about -3 dBFS; loops keep sample-accurate ends (no trim).
- Godot: use an `AudioStreamRandomizer` for the siblings (random pitch +-5%) so repeats do not sound identical.

## 6. Credits budget

Free plan: 10,000 credits/month. At 200 per auto-duration generation = 50 generations; at 40/s with 1 s one-shots = 250 one-second sounds (if a UI click producing 4 variations costs 4x, divide by 4: confirm!).
- Typical costs: 1 s one-shot manual = 40; 2 s = 80; 30 s loop manual = 1,200 (auto = 200, but you cannot control the length).
- Plan the list first: count sounds x takes. A 12-sound starter set with 2 clicks each at about 40-120 credits = roughly 1,500-2,500 credits.
- **Rule: if remaining credits drop below the cost of about 5 generations (about 1,000 credits at 200 each, or 200 if you work with 1 s manual one-shots at 40 each: use the larger number, 1,000), stop and tell the orchestrator.** Do not start a new batch.
- Record the balance before/after each batch in SFX-PROMPTS.md.

## 7. Licence

- The **free plan has no commercial licence**. Anything generated on the free plan is **not cleared for release**. In `CREDITS.md`, mark every ElevenLabs file "ElevenLabs free plan, NOT cleared for release - regenerate/replace under a paid plan (Starter, $6/month, includes commercial licence per https://elevenlabs.io/pricing)".
- Record per file in SFX-PROMPTS.md: prompt, model_id, duration, prompt_influence, loop, date, plan tier at generation time. A paid plan only clearly covers audio generated while subscribed, so regenerate (same prompts) after upgrading; do not assume retroactive cover.
- Orchestrator: tell NEFER the cheapest fix is a one-month Starter plan before the release build.

## 8. SFX-PROMPTS.md entry

```markdown
## sfx_weapon_pistol_shot — pistol shot
- Prompt: <text>
- Model: v3 | Duration: 1.0 s | Influence: 65% | Loop: off
- Takes kept: 01, 03 (of 4) | Credits spent: <n> | Plan: free | Licence: NOT cleared
```

## 9. Worked prompts (v3 unless noted; settings: duration / influence)

1. **Pistol shot** (1.0 s / 65%): `Single pistol gunshot, compact sci-fi sidearm, dry close-mic, no reverb. Punchy comic-book exaggerated: a tight low thump with a bright metallic crack, sharp attack, very short tail. No music, no voice.`
2. **Rifle burst** (1.2 s / 65%): `Three-round burst from an assault rifle, rapid bang-bang-bang, heavy metallic action, dry close-mic, no reverb. Chunky, punchy, each shot crisp and distinct, sharp attack, tail cuts off fast. No music, no voice.` (counts are not guaranteed; keep the best take, or generate one shot and repeat it in-engine)
3. **Volley shotgun** (1.5 s / 60%): `One huge sawed-off shotgun blast, double-barrel volley, massive low boom with a loud metallic clack, dry close-mic, short punchy decay, exaggerated cartoon-heavy weight. No reverb, no music, no voice.`
4. **Reload** (1.8 s / 55%): `Futuristic pistol reload: magazine ejected with a metal clack, fresh magazine slammed in, slide racked with a sharp chk-chk. Dry close-mic foley, chunky metallic, clean, no reverb, no music, no voice.` (docs advise separate pieces for best quality: generate eject, insert, rack apart if the result is mushy)
5. **Empty click** (0.5 s / 75%): `Single dry empty-chamber trigger click of a heavy metal gun, tiny hollow mechanical click, close-mic, no reverb, instant cutoff, no music, no voice.`
6. **Bullet impact on scrap metal** (0.7 s / 65%): `Bullet hitting a rusty scrap-metal plate, sharp metallic ping with a short clang and a tiny spark-like sizzle, dry close-mic, no reverb, very short tail, punchy and bright. Make 3-4 takes.`
7. **Satchel explosion** (3.0 s / 55%): `Satchel charge explosion in a junkyard, huge punchy low boom, shower of metal debris and clanging scrap, fast attack, short rumbling tail fading in about two seconds, exaggerated comic-book blast. No music, no voice.`
8. **Grapple fire + zip** (1.5 s / 55%, two takes): `Grappling hook launch: a loud pneumatic thunk, then a fast metallic cable zipping through the air with a rising whine, ending with a hard steel clank. Dry, close, no reverb, no music, no voice.` (if the zip is too short, generate `Fast steel cable zipping and winch whine, one continuous whoosh, 1.5 s` separately)
9. **Jackal pounce screech** (1.2 s / 45%): `Mechanical scavenger beast pouncing: a harsh digital-metallic screech, grinding servo whine and a rattle of loose scrap plates, aggressive, sharp attack, short tail. A machine, not an animal. No music, no speech.`
10. **Brute stomp** (1.0 s / 50%): `A giant robot foot stomp on cracked concrete, one heavy metallic thud with a deep sub boom, rattling scrap debris, hydraulic hiss, dry close-mic, short tail, exaggerated and massive. No music, no voice.`
11. **Menu click** (0.5 s / 80%): `Single short UI button click, crisp metallic tick with a tiny bright chirp, dry, no reverb, instant cutoff, game menu sound, no music, no voice.`
12. **Wasteland wind ambience loop** (v2, loop ON, 30 s / 35%): `Seamless loop. Desolate wasteland wind, steady low howl across metal wreckage, faint creaking of scrap sheet metal and distant rattling chains, no distinct one-off events, no music, no voice, constant level.`

## 10. Workflow checklist

1. Read section 0; check balance and plan tier; write the real credit cost into SFX-PROMPTS.md.
2. List sounds x takes; compute credits; confirm there is margin (section 6).
3. Generate, audition against a loud metal track (the SFX must cut through), keep the best takes.
4. Name per section 5, convert to ogg, add to CREDITS.md with the licence status (section 7).
5. If credits are below ~1,000 or the plan changes, stop and tell the orchestrator.

Sources: https://elevenlabs.io/docs/overview/capabilities/sound-effects , https://elevenlabs.io/docs/api-reference/text-to-sound-effects/convert , https://elevenlabs.io/docs/eleven-creative/playground/sound-effects , https://elevenlabs.io/docs/help-center/product/core-capabilities/sound-effects/how-do-i-prompt-for-sound-effects , https://elevenlabs.io/blog/sfx-v3-for-developers , https://elevenlabs.io/pricing , https://bigvu.tv/blog/elevenlabs-pricing-2026-plan-worth/
