# Placeholder text still in the game

For NEFER: fill in the **your text** column top to bottom, then hand the file back (or edit the source file named above each table).
The game ships these as they are until then. `game/tests/test_story_placeholders_listed.gd` fails when a Remnant, story beat, sign or Bad Idea has no row here.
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
| `l5_c5a_breach_intake.tscn` marker (fallback text in the scene) | `StoryBeat_WhatTheWreckWasHarvesting` | `[STORY BEAT: what the wreck was harvesting]` | short narrator caption (on screen 4 s) | |
| `l5_c5b_spine_catwalk.tscn` marker (fallback text in the scene) | `StoryBeat_TheWreckWakesUp` | `[STORY BEAT: The Wreck Wakes Up]` | short narrator caption (on screen 4 s) | |
| ending screen (`ending_screen.gd` `STORY_PLACEHOLDER`, `ending_screen.tscn`) | `ending` | `[STORY BEAT: ending]` | NEFER's ending line on the THE END card | |

## 2. Story beats in the level scenes

These are not in `story_lines.tres`: the text is a 3D label in the level (Level 4), or there is none.

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| `l4_c4a_perimeter_trench.tscn` label | `StoryBeat_FailedLastStand` | `[STORY BEAT: the military's failed last stand]` | short narrator caption (on screen 4 s) | |
| `l4_c4b_armory_gallery.tscn` label | `StoryBeat_FailedLastStandGallery` | `[STORY BEAT: the military's failed last stand]` | short narrator caption (on screen 4 s) | |
| `l3_a2_overpass_plaza.tscn` scorched bus hull | `StoryBeat_ScorchedBusHull` | none (the props only, no text) | optional caption; nothing shows today | |

## 3. Remnants

Source: `game/pickups/remnant/remnant_catalog.gd` (`name`, `hint`).
DESIGN.md: "5 belongings of the dead, 25 in all, one-line captions by NEFER". The name shows on pickup and on the Ledger page; the hint shows under a silhouette not found yet.
A caption under the pickup toast is supported (`caption` key in the catalog) but no Remnant has one yet. The level number is the one in the catalog (the old 5-level numbering).

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| Level 1, object: ration tag | `l1_ration_tag` | name `Remnant L1-1`, hint `Hint L1-1` | name, one-line hint, one-line caption | |
| Level 1, object: boot | `l1_boot` | name `Remnant L1-2`, hint `Hint L1-2` | name, one-line hint, one-line caption | |
| Level 1, object: wedding wire | `l1_wedding_wire` | name `Remnant L1-3`, hint `Hint L1-3` | name, one-line hint, one-line caption | |
| Level 1, object: work card | `l1_work_card` | name `Remnant L1-4`, hint `Hint L1-4` | name, one-line hint, one-line caption | |
| Level 1, object: radio battery | `l1_radio_battery` | name `Remnant L1-5`, hint `Hint L1-5` | name, one-line hint, one-line caption | |
| Level 2, object: tin cup | `l2_tin_cup` | name `Remnant L2-1`, hint `Hint L2-1` | name, one-line hint, one-line caption | |
| Level 2, object: spectacles | `l2_spectacles` | name `Remnant L2-2`, hint `Hint L2-2` | name, one-line hint, one-line caption | |
| Level 2, object: key ring | `l2_key_ring` | name `Remnant L2-3`, hint `Hint L2-3` | name, one-line hint, one-line caption | |
| Level 2, object: spoon | `l2_spoon` | name `Remnant L2-4`, hint `Hint L2-4` | name, one-line hint, one-line caption | |
| Level 2, object: dog tag | `l2_dog_tag` | name `Remnant L2-5`, hint `Hint L2-5` | name, one-line hint, one-line caption | |
| Level 3, object: ration tag | `l3_ration_tag` | name `Remnant L3-1`, hint `Hint L3-1` | name, one-line hint, one-line caption | |
| Level 3, object: boot | `l3_boot` | name `Remnant L3-2`, hint `Hint L3-2` | name, one-line hint, one-line caption | |
| Level 3, object: wedding wire | `l3_wedding_wire` | name `Remnant L3-3`, hint `Hint L3-3` | name, one-line hint, one-line caption | |
| Level 3, object: work card | `l3_work_card` | name `Remnant L3-4`, hint `Hint L3-4` | name, one-line hint, one-line caption | |
| Level 3, object: radio battery | `l3_radio_battery` | name `Remnant L3-5`, hint `Hint L3-5` | name, one-line hint, one-line caption | |
| Level 4, object: tin cup | `l4_tin_cup` | name `Remnant L4-1`, hint `Hint L4-1` | name, one-line hint, one-line caption | |
| Level 4, object: spectacles | `l4_spectacles` | name `Remnant L4-2`, hint `Hint L4-2` | name, one-line hint, one-line caption | |
| Level 4, object: key ring | `l4_key_ring` | name `Remnant L4-3`, hint `Hint L4-3` | name, one-line hint, one-line caption | |
| Level 4, object: spoon | `l4_spoon` | name `Remnant L4-4`, hint `Hint L4-4` | name, one-line hint, one-line caption | |
| Level 4, object: dog tag | `l4_dog_tag` | name `Remnant L4-5`, hint `Hint L4-5` | name, one-line hint, one-line caption | |
| Level 5, object: ration tag | `l5_ration_tag` | name `Remnant L5-1`, hint `Hint L5-1` | name, one-line hint, one-line caption | |
| Level 5, object: boot | `l5_boot` | name `Remnant L5-2`, hint `Hint L5-2` | name, one-line hint, one-line caption | |
| Level 5, object: wedding wire | `l5_wedding_wire` | name `Remnant L5-3`, hint `Hint L5-3` | name, one-line hint, one-line caption | |
| Level 5, object: work card | `l5_work_card` | name `Remnant L5-4`, hint `Hint L5-4` | name, one-line hint, one-line caption | |
| Level 5, object: radio battery | `l5_radio_battery` | name `Remnant L5-5`, hint `Hint L5-5` | name, one-line hint, one-line caption | |

## 4. Signs

Source: `game/art/props/signs/sign_texts.gd`.
DESIGN.md: dry signs, "at most 8 words, no reserved colours". The sign file adds: no cameos, no slapstick, nothing about gameplay colours.
"Scenes" lists where the sign is placed; a level may strip or not use some of those scenes.

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| scenes: l1_c1a_sunlit_ridge, l1_ledger, l2_ledger, l3_ledger_layer | `sign_01` | `SIGN TEXT 01` | at most 8 words, dry | |
| scenes: l1_c1a_sunlit_ridge, l2_ledger, l3_ledger_layer | `sign_02` | `SIGN TEXT 02` | at most 8 words, dry | |
| scenes: l1_c1b_siphon_culvert, l2_ledger, l3_ledger_layer | `sign_03` | `SIGN TEXT 03` | at most 8 words, dry | |
| scenes: l1_c2_exit_connector, l2_ledger, l4_ledger_layer | `sign_04` | `SIGN TEXT 04` | at most 8 words, dry | |
| scenes: l2_c2a_riggers_gap, l2_ledger, l4_ledger_layer | `sign_05` | `SIGN TEXT 05` | at most 8 words, dry | |
| scenes: l2_c2a_riggers_gap, l3_ledger_layer, l4_ledger_layer | `sign_06` | `SIGN TEXT 06` | at most 8 words, dry | |
| scenes: l2_c2b_cable_catwalk, l3_ledger_layer | `sign_07` | `SIGN TEXT 07` | at most 8 words, dry | |
| scenes: l2_c2b_cable_catwalk, l5_ledger_layer | `sign_08` | `SIGN TEXT 08` | at most 8 words, dry | |
| scenes: l3_c3a_shanty_overpass, l5_ledger_layer | `sign_09` | `SIGN TEXT 09` | at most 8 words, dry | |
| scenes: l3_c3a_shanty_overpass, l5_ledger_layer | `sign_10` | `SIGN TEXT 10` | at most 8 words, dry | |
| scenes: l3_c3b_blast_breach, l5_ledger_layer | `sign_11` | `SIGN TEXT 11` | at most 8 words, dry | |
| scenes: l3_c3b_blast_breach, l5_ledger_layer | `sign_12` | `SIGN TEXT 12` | at most 8 words, dry | |

## 5. Ledger hints

Source: `game/ui/ledger/ledger_hints.gd`. Shown on the Ledger page under a thing not found yet. DESIGN.md: "a Ledger page with silhouette hints"; UI one-liners need NEFER's approval.

| where | id | current placeholder text | what the design says it should be | your text |
|---|---|---|---|---|
| Level 1 open Secret | `secret_1_open` | `Secret hint L1-A` | one-line hint | |
| Level 1 Tool Secret | `secret_1_tool` | `Secret hint L1-B` | one-line hint | |
| Level 2 open Secret | `secret_2_open` | `Secret hint L2-A` | one-line hint | |
| Level 2 Tool Secret | `secret_2_tool` | `Secret hint L2-B` | one-line hint | |
| Level 3 open Secret | `secret_3_open` | `Secret hint L3-A` | one-line hint | |
| Level 3 Tool Secret | `secret_3_tool` | `Secret hint L3-B` | one-line hint | |
| Level 4 open Secret | `secret_4_open` | `Secret hint L4-A` | one-line hint | |
| Level 4 Tool Secret | `secret_4_tool` | `Secret hint L4-B` | one-line hint | |
| Level 5 open Secret | `secret_5_open` | `Secret hint L5-A` | one-line hint | |
| Level 5 Tool Secret | `secret_5_tool` | `Secret hint L5-B` | one-line hint | |
| Level 1 Contraband | `contraband_1` | `Contraband hint L1` | one-line hint | |
| Level 2 Contraband | `contraband_2` | `Contraband hint L2` | one-line hint | |
| Level 3 Contraband | `contraband_3` | `Contraband hint L3` | one-line hint | |
| Level 4 Contraband | `contraband_4` | `Contraband hint L4` | one-line hint | |
| Level 5 Contraband | `contraband_5` | `Contraband hint L5` | one-line hint | |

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
