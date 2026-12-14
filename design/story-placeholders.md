# Story text in the game

For NEFER: fill in the **your text** column top to bottom, then hand the file back (or edit the source file named above each table).
Written on 14 Dec 2026 by the orchestrator in the doctor's voice (D-013); anything NEFER writes in **your text** wins. "Current placeholder text" below is what ships today. `game/tests/test_story_placeholders_listed.gd` fails when a Remnant, story beat, sign or Bad Idea has no row here.
A new placeholder of another kind (a level label, a hint) is not caught by the test: add its row by hand.

## Counts

- 25 Remnants (name and hint each)
- 3 story captions (the lines in `story_lines.tres`), 2 of them repeated as marker fallbacks and 1 in the ending screen
- 2 "failed last stand" wall labels and 1 beat marker with no text
- 12 signs
- 10 Secret hints and 5 Contraband hints
- 6 other level labels (status board, 3 crate stubs, 2 arena labels)
- To approve, not numbered placeholders: 7 Bad Ideas cards, 1 boss title, 3 fallback Ledger hints

## 1. Story captions

Source: `game/ui/story/story_lines.tres` (write here; it wins over the fallback text in the level).
DESIGN.md: "Story beats: _(NEFER)_." A caption is a short comic narrator box, shown for 4 s.

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| `l5_c5a_breach_intake.tscn` marker (fallback text in the scene) | `StoryBeat_WhatTheWreckWasHarvesting` | `Not oil. It was never drilling for oil.` | short narrator caption (on screen 4 s) | |
| `l5_c5b_spine_catwalk.tscn` marker (fallback text in the scene) | `StoryBeat_TheWreckWakesUp` | `It felt you come in.` | short narrator caption (on screen 4 s) | |
| ending screen (`ending_screen.gd` `STORY_PLACEHOLDER`, `ending_screen.tscn`) | `ending` | `The pump stopped. They can lie down now.` | NEFER's ending line on the THE END card | |

## 2. Story beats in the level scenes

These are not in `story_lines.tres`: the text is a 3D label in the level (Level 4), or there is none.

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| `l4_c4a_perimeter_trench.tscn` label | `StoryBeat_FailedLastStand` | `The wall was to keep it in.` | short narrator caption (on screen 4 s) | |
| `l4_c4b_armory_gallery.tscn` label | `StoryBeat_FailedLastStandGallery` | `They held this door for nine hours.` | short narrator caption (on screen 4 s) | |
| `l3_a2_overpass_plaza.tscn` scorched bus hull | `StoryBeat_ScorchedBusHull` | `The last bus left on time. It didn't get far.` (marker in `level_2.tscn`) | optional caption; nothing shows today | |

## 3. Remnants

Source: `game/pickups/remnant/remnant_catalog.gd` (`name`, `hint`).
DESIGN.md: "5 belongings of the dead, 25 in all, one-line captions by NEFER". The name shows on pickup and on the Ledger page; the hint shows under a silhouette not found yet.
A caption under the pickup toast is supported (`caption` key in the catalog) but no Remnant has one yet. The level number is the one in the catalog (the old 5-level numbering).

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| Level 1, object: ration tag | `l1_ration_tag` | name `Ration tag`, hint `On the first path, near the start.`, caption `Two a day. He was saving his for someone.` | name, one-line hint, one-line caption | |
| Level 1, object: boot | `l1_boot` | name `Left boot`, hint `On the first path, west side.`, caption `He got this far on one boot.` | name, one-line hint, one-line caption | |
| Level 1, object: wedding wire | `l1_wedding_wire` | name `Copper ring`, hint `Beside the way out of the level.`, caption `Gold was for upstairs.` | name, one-line hint, one-line caption | |
| Level 1, object: work card | `l1_work_card` | name `Work card`, hint `At the far end of the first path.`, caption `Night shift. He clocked in. Nobody clocks out.` | name, one-line hint, one-line caption | |
| Level 1, object: radio battery | `l1_radio_battery` | name `Warm battery`, hint `A shut locker with a dead hook.`, caption `Somebody out here was still listening.` | name, one-line hint, one-line caption | |
| Level 2, object: tin cup | `l2_tin_cup` | name `Tin cup`, hint `In the Bazaar, up on the east roofs.`, caption `I kept meaning to bring it.` | name, one-line hint, one-line caption | |
| Level 2, object: spectacles | `l2_spectacles` | name `Spectacles`, hint `On the Plaza, by the way out.`, caption `She read the label before any of us did.` | name, one-line hint, one-line caption | |
| Level 2, object: key ring | `l2_key_ring` | name `Eleven keys`, hint `On the Plaza, along the west side.`, caption `Eleven doors. All of them open now.` | name, one-line hint, one-line caption | |
| Level 2, object: spoon | `l2_spoon` | name `Sharp spoon`, hint `Under the Derrick, south-west.`, caption `Not for soup.` | name, one-line hint, one-line caption | |
| Level 2, object: dog tag | `l2_dog_tag` | name `Blank tag`, hint `Under the overpass. Bring a hook.`, caption `We gave him a new number.` | name, one-line hint, one-line caption | |
| Level 3, object: ration tag | `l3_ration_tag` | name `Spare ration`, hint `Rampart, behind the west bunker.`, caption `Last day of the month. He was being careful.` | name, one-line hint, one-line caption | |
| Level 3, object: boot | `l3_boot` | name `Guard's boot`, hint `Rampart, high on the east side.`, caption `Polished that morning.` | name, one-line hint, one-line caption | |
| Level 3, object: wedding wire | `l3_wedding_wire` | name `Smaller ring`, hint `Killing Yard, north bunker roof.`, caption `The other half of the pair.` | name, one-line hint, one-line caption | |
| Level 3, object: work card | `l3_work_card` | name `Fitter's card`, hint `Foundry, far west corner.`, caption `He fitted two hundred. Then it was his turn.` | name, one-line hint, one-line caption | |
| Level 3, object: radio battery | `l3_radio_battery` | name `Flat battery`, hint `Rampart, behind the sealed plate.`, caption `They called for help. I was told not to pick up.` | name, one-line hint, one-line caption | |
| Level 4, object: tin cup | `l4_tin_cup` | name `Dented cup`, hint `Where the guards slept.`, caption `Shared by four. Then by three.` | name, one-line hint, one-line caption | |
| Level 4, object: spectacles | `l4_spectacles` | name `One lens`, hint `Where the guards kept watch.`, caption `He saw it stand up. Nobody believed him.` | name, one-line hint, one-line caption | |
| Level 4, object: key ring | `l4_key_ring` | name `Empty key ring`, hint `Near the last door they locked.`, caption `They threw the keys outside first.` | name, one-line hint, one-line caption | |
| Level 4, object: spoon | `l4_spoon` | name `Bent spoon`, hint `Near the last hot meal.`, caption `Dinner was at six. It moved at five.` | name, one-line hint, one-line caption | |
| Level 4, object: dog tag | `l4_dog_tag` | name `Double tag`, hint `Behind the plate nobody opened.`, caption `They made one out of two. It was my idea.` | name, one-line hint, one-line caption | |
| Level 5, object: ration tag | `l5_ration_tag` | name `Table four`, hint `On the way to the tables.`, caption `He asked what day it was. Every day.` | name, one-line hint, one-line caption | |
| Level 5, object: boot | `l5_boot` | name `Child's boot`, hint `On the way to the tables.`, caption `No. Not one of ours. I checked twice.` | name, one-line hint, one-line caption | |
| Level 5, object: wedding wire | `l5_wedding_wire` | name `Cut ring`, hint `Close to the heart.`, caption `We had to cut it off. His hand kept growing.` | name, one-line hint, one-line caption | |
| Level 5, object: work card | `l5_work_card` | name `Doctor's card`, hint `Close to the heart.`, caption `Mine. Keep it.` | name, one-line hint, one-line caption | |
| Level 5, object: radio battery | `l5_radio_battery` | name `Last battery`, hint `Behind the last shut door.`, caption `Enough left for one more tape.` | name, one-line hint, one-line caption | |

## 4. Signs

Source: `game/art/props/signs/sign_texts.gd`.
DESIGN.md: dry signs, "at most 8 words, no reserved colours". The sign file adds: no cameos, no slapstick, nothing about gameplay colours.
"Scenes" lists where the sign is placed; a level may strip or not use some of those scenes.

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| scenes: l1_c1a_sunlit_ridge, l1_ledger, l2_ledger, l3_ledger_layer | `sign_01` | `WATER 4 KM. WATER IS LYING.` | at most 8 words, dry | |
| scenes: l1_c1a_sunlit_ridge, l2_ledger, l3_ledger_layer | `sign_02` | `LEAVE THE BLACK CABLES BE` | at most 8 words, dry | |
| scenes: l1_c1b_siphon_culvert, l2_ledger, l3_ledger_layer | `sign_03` | `LISTEN. IF IT BEATS, LEAVE.` | at most 8 words, dry | |
| scenes: l1_c2_exit_connector, l2_ledger, l4_ledger_layer | `sign_04` | `YOU ARE HERE. SORRY.` | the board is painted with tally marks only, so this line is not shown | |
| scenes: l2_c2a_riggers_gap, l2_ledger, l4_ledger_layer | `sign_05` | `NO STANDING UNDER ANYTHING` | at most 8 words, dry | |
| scenes: l2_c2a_riggers_gap, l3_ledger_layer, l4_ledger_layer | `sign_06` | `DAYS SINCE IT MOVED: 0` | at most 8 words, dry | |
| scenes: l2_c2b_cable_catwalk, l3_ledger_layer | `sign_07` | `LAST CREW LEFT BY THE WINDOW` | at most 8 words, dry | |
| scenes: l2_c2b_cable_catwalk, l5_ledger_layer | `sign_08` | `A RAIL WAS HERE` | at most 8 words, dry | |
| scenes: l3_c3a_shanty_overpass, l5_ledger_layer | `sign_09` | `HOMES. ONCE.` | at most 8 words, dry | |
| scenes: l3_c3a_shanty_overpass, l5_ledger_layer | `sign_10` | `WE PAY IN WATER` | at most 8 words, dry | |
| scenes: l3_c3b_blast_breach, l5_ledger_layer | `sign_11` | `STAFF ONLY. NO STAFF.` | at most 8 words, dry | |
| scenes: l3_c3b_blast_breach, l5_ledger_layer | `sign_12` | `THIS DOOR USED TO BE A WALL` | at most 8 words, dry | |

## 5. Ledger hints

Source: `game/ui/ledger/ledger_hints.gd`. Shown on the Ledger page under a thing not found yet. DESIGN.md: "a Ledger page with silhouette hints"; UI one-liners need NEFER's approval.

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| Level 1 open Secret | `secret_1_open` | `Near the start, or by the gap. Shoot the lock.` | one-line hint | |
| Level 1 Tool Secret | `secret_1_tool` | `Near the start, west side. Hook it.` | one-line hint | |
| Level 2 open Secret | `secret_2_open` | `Overpass, east end. Shoot the lock.` | one-line hint | |
| Level 2 Tool Secret | `secret_2_tool` | `Overpass, west end. Bring a hook.` | one-line hint | |
| Level 3 open Secret | `secret_3_open` | `Yard, east wall. Shoot the lock.` | one-line hint | |
| Level 3 Tool Secret | `secret_3_tool` | `Rampart, south-east. Hook or blast it.` | one-line hint | |
| Level 4 open Secret | `secret_4_open` | `A lock with a bright keyhole.` | one-line hint | |
| Level 4 Tool Secret | `secret_4_tool` | `A plate welded from the inside.` | one-line hint | |
| Level 5 open Secret | `secret_5_open` | `A lock with a bright keyhole.` | one-line hint | |
| Level 5 Tool Secret | `secret_5_tool` | `A plate welded from the inside.` | one-line hint | |
| Level 1 Contraband | `contraband_1` | `In the hook locker, behind the battery.` | one-line hint | |
| Level 2 Contraband | `contraband_2` | `Wherever the dog tag is.` | one-line hint | |
| Level 3 Contraband | `contraband_3` | `Rampart, behind the sealed plate.` | one-line hint | |
| Level 4 Contraband | `contraband_4` | `Where an officer would hide it.` | one-line hint | |
| Level 5 Contraband | `contraband_5` | `Where I would hide it.` | one-line hint | |

## 6. Other labels in the levels

3D labels left from the greybox. They need real text or removal (NEFER says which).

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| `l4_c4b_armory_gallery.tscn` command bunker | `StoryPlaceholder_CommandBunkerStatusBoard` | `[STORY PLACEHOLDER: command bunker status board]` | sign text, at most 8 words | |
| `l4_c4b_armory_gallery.tscn` crate | `AmmoCrateStub_1` | `[D-006 AMMO CRATE STUB]` | no story text; a greybox label to remove | |
| `l4_c4b_armory_gallery.tscn` crate | `AmmoCrateStub_2` | `[D-006 AMMO CRATE STUB]` | no story text; a greybox label to remove | |
| `l4_c4b_armory_gallery.tscn` crate | `AmmoCrateStub_3` | `[D-006 AMMO CRATE STUB]` | no story text; a greybox label to remove | |
| `l4_c4a_perimeter_trench.tscn` (stripped in the assembled Level 4) | `A1Label` | `ARENA 1 PLACEHOLDER: THE CHECKPOINT RAMPART` | no story text; greybox label | |
| `l4_c4b_armory_gallery.tscn` (stripped in the assembled Level 4) | `YardLabel` | `A2 PLACEHOLDER: THE KILLING YARD (58 x 48 m)` | no story text; greybox label | |

## 7. Lines already written that need your approval

Real wording made by agents, marked in the source as waiting for NEFER. Leave "your text" empty to keep a line.
DESIGN.md: "UI one-liners need NEFER's approval."

### Bad Ideas cards

Source: `game/ui/bad_ideas/bad_ideas_panel.gd` (`CARDS`).

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| level select, Bad Ideas card | `ink_only` | name `Ink Only`, line `Colour was a luxury` | one-liner | |
| level select, Bad Ideas card | `red_ink` | name `Red Ink Everywhere`, line `Medical research` | one-liner | |
| level select, Bad Ideas card | `pinata_dead` | name `Pinata Dead`, line `Waste nothing` | one-liner | |
| level select, Bad Ideas card | `hot_volley` | name `Hot Volley`, line `Efficient` | one-liner | |
| level select, Bad Ideas card | `spare_parts` | name `Spare Parts`, line `Someone else's problem` | one-liner | |
| level select, Bad Ideas card | `dead_weight` | name `Dead Weight`, line `Nothing is free` | one-liner | |
| level select, Bad Ideas card | `paper_skin` | name `Paper Skin`, line `Brave` | one-liner | |

### Boss title and fallback hints

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| `ui/hud/boss_title_card.gd` `BOSS_NAME` | `boss_title` | `THE HEART OF THE WRECK` | boss name on the 2 s title card | |
| `ui/ledger/ledger_hints.gd` `SALVAGE_HINT` | `salvage_hint` | `A marked prop is still out there.` | one-line hint | |
| `ui/ledger/ledger_hints.gd` `SECRET_DEFAULT_HINT` | `secret_default_hint` | `A secret hides here.` | one-line hint (only if a level has none) | |
| `ui/ledger/ledger_hints.gd` `CONTRABAND_DEFAULT_HINT` | `contraband_default_hint` | `Something forbidden is hidden here.` | one-line hint (only if a level has none) | |
