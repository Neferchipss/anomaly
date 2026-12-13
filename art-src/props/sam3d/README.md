# Props batch: Higgsfield nano_banana_2_1 image, then sam_3_3d single-view lift

- Source images: `src/<name>.png`. GLBs: `glb/<name>.glb`. Check renders: `renders/<name>_{front,three_quarter,side,back,strip}.png`.
- SAM 3D normalises most outputs so the longest side is about 1 m. Some came out near 0.5 m. Scale every prop to world size on import.
- Credits: the batch started at 391.5 and ended at 346.5, so 45 were spent. Higgsfield refunded every failed lift.

| prop | purpose | tris | size_m | verdict | image job | 3D job |
|---|---|---|---|---|---|---|
| padlock | gameplay | 12,144 | [0.742, 0.382, 0.998] | good | 3ad3de76-e57b-47fa-9c8e-b14c3cce1d78 | 143efa49-c372-428e-81be-fd90a364a4f5 |
| hatch | gameplay | - | - | **no GLB**: sam_3_3d failed 3 times on this image (with a prompt, with a simpler prompt, with no prompt) | e777ff70-639f-4af8-8149-8149309cf942 | failed: e08f3b26-f6c0-4aa3-9b09-9c295b4c039c, 34dcdbe3-578f-4eed-9286-530347cd0db3, fe13cc8e-35ce-4a1d-bc35-9c6319331935 |
| grapple_anchor | gameplay | - | - | **no GLB**: sam_3_3d failed 3 times | 55a5ed8e-a84f-45e1-812d-5bf868f3c2b0 | failed: 3b02abea-8ef9-4eed-81dc-9bb9f7e612a0, ff41306b-0f67-4670-95a8-157a4b0c5d6b, 4d23c575-c5bb-41aa-b801-8c80e4594ea0 |
| furnace_vent | gameplay | 25,870 | [0.991, 0.991, 0.237] | good: solid frame, bars and bolts, closed base | 146bba51-a5d9-44e6-9c9c-a763db19c10f | 837caa84-44b2-434d-b6a6-6afc5515158c |
| sealed_vent | gameplay | - | - | **no GLB**: sam_3_3d failed 3 times | f8c35f63-7634-440e-8a25-41ea36ddd76d | failed: 103ae28e-d361-48f5-a0d8-e16de9296aea, 0a7f133f-75a0-41f1-a654-cedefe71552b, dfd91261-1be7-4141-8916-12adcc992e29 |
| sandbags | dressing | 18,856 | [0.795, 1.0, 0.516] | good: full stack, plausible back | 3faea053-e05f-4d45-8281-4507332ceab9 | 62f1e50e-53a3-42f8-8f43-347c5e3138d9 |
| jerry_can | dressing | 21,276 | [0.535, 0.795, 0.995] | good: closed, all sides plausible | d4473425-9336-4bf5-857f-ff2693bba9b0 | 13876c91-fb92-4afd-8a2b-8b0c7129dd1c |
| gas_cylinders | dressing | 41,179 | [0.846, 0.426, 0.999] | good: two cylinders with strap, clean back (high tri count, decimate) | 298308c6-569f-4fbf-ba28-18de0f65e090 | 83fdbb25-1bb6-4fd8-b4d3-0bd032d5d4e7 |
| cable_spool | dressing | 21,767 | [0.731, 0.891, 1.0] | good: both flanges solid, cable drum closed | ea3d50a4-eb50-4458-ac2c-6bb3ab9018aa | d3508b9c-f962-40e9-b713-f801b724e62a |
| toolbox | dressing | 24,468 | [0.79, 0.994, 0.706] | usable-with-fixes: the tools (hammer, wrenches) were lost and only show as painted texture on one side. The cantilever trays are oddly split. Reads OK as a box at distance. | a14a088c-647a-463e-b263-e8c37c076274 | 8655c39d-3554-4e66-9d68-9f0a7b29bb64 |
| field_radio | dressing | 15,694 | [0.828, 0.764, 0.998] | good: box, antenna, handset and coiled cord all present. Back is plain but closed. | a872a21f-8ecb-4c04-bb2b-cd660d8182c1 | abb0e1da-36b3-4075-8ca3-51881f092b4a |
| searchlight | dressing | - | - | **no GLB**: sam_3_3d failed 3 times | 62592ea9-88bd-4343-8e7b-fb4ede6dd027 | failed: 5fce5bf5-5368-41f8-8d0f-52d448c86947, 8d960f54-661c-4373-a4c1-79a68ee8681c, 51e52f95-2b64-4524-99c3-39c55a9724cd |
| scrap_pile | dressing | 38,285 | [0.967, 0.999, 0.536] | good: dense mound with pipe, gears and wheel, back filled in (high tri count, decimate) | 48c439e1-911a-4440-9d8c-030379938c79 | 74ccbdf8-4452-4423-8fa6-c31f65762b7b |
| tyre_stack | dressing | 10,194 | [0.488, 0.483, 0.412] | good: solid stack. It has 3 tyres, not 4 (the image showed 3), and faint pseudo-glyph marks on the sidewall texture. | 83255dd2-f707-40a9-bfb6-66cf18da511a | 6d0f7fca-d342-4ee5-a3b6-9498d7183ab5 |
| pallet_stack | dressing | 15,582 | [0.448, 0.489, 0.413] | good: 4 pallets with readable slats and feet | 3f5ed838-12a0-4f52-a484-2045c167ef54 | d3182adb-516a-4347-8300-b8059905f2f3 |
| road_barrier | dressing | - | - | **no GLB**: sam_3_3d failed twice (with a prompt, with no prompt) | eee0628c-a8a3-4fa2-bfc3-24f46a2b59dd | failed: f57149b6-dd4f-4c56-91e8-534d01a95f6c, 5e50c79f-1ed6-46d2-ba84-de2cda8e6a01 |
| ammo_crate | dressing | 10,453 | [0.999, 0.508, 0.352] | good: closed crate with straps, latches and rope handles, no lettering | f8599b40-7fd3-4505-a4b7-872a8669509d | 114bb884-55b3-4990-a480-cc4d1f8dc754 |
| wheelbarrow | dressing | 10,424 | [0.503, 1.0, 0.446] | good: tray, wheel, handles and legs all separate and solid | 544c76f1-7988-4684-a278-a6491336e9ac | c1749ad4-e526-44bb-9cfa-b324328f4427 |
| oil_lantern | dressing | 15,384 | [0.641, 0.491, 0.998] | good: frame, globe, wire guard and handle present, closed | 8fb1adf9-3497-4bdd-9724-5c6564e92cc7 | 9ebca062-2226-415e-9428-6ac904012b50 |
| water_tank | dressing | 6,092 | [0.472, 0.49, 0.424] | **bad**: SAM lifted only the tank drum and ladder. The steel stilts, platform and railing are missing. Use it as a ground-level tank or rebuild the stand. | 4a985683-35bf-48b4-a903-bc3f376889c4 | b1de497b-30d6-4c96-99e2-52e38d4db958 |

## Failed lifts (batch 1)
The source images for hatch, grapple_anchor, sealed_vent, searchlight and road_barrier all look fine: one whole object, centred, plain background, no text. Even so, sam_3_3d returned "Something went wrong" every time. All five are now replaced in batch 2 below.

## Batch 2 (redos and new dressing props)
Credits: 346.5 -> 312.0, so 34.5 were spent: 15 images at 1.5 = 22.5, plus 12 successful lifts at 1 = 12. Every failed lift was refunded. Images are 3/4 view, slightly high, about 70% of frame, plain mid-grey background (road_barrier_v2: white).
Redo GLBs replace the batch-1 rows above for hatch, grapple_anchor, sealed_vent, searchlight and road_barrier. `water_tank_v2.glb` sits next to the old, bad `water_tank.glb`; use the v2.

| prop | purpose | tris | size_m | verdict | source image | image job | 3D job (prompt) |
|---|---|---|---|---|---|---|---|
| hatch | gameplay | 23,930 | [0.997, 0.698, 0.998] | good: deep riveted box with door, wheel and hinges in relief. Back and sides plain but closed. | hatch_v2.png | f924fe3a-0b4f-46f6-a2cd-5c261bc66285 | 65cf57ec-2e4d-4501-b87a-d93a9c86b063 ("steel hatch box") |
| grapple_anchor | gameplay | 10,620 | [0.573, 0.574, 1.0] | good: solid block with a thick closed ring and weld bead on top | grapple_anchor_v2.png | f7cb55bd-ceb3-4d70-b18c-fbf6e827409e | 40764150-64c2-42e6-85d7-6c5a1c7f7346 ("anchor block with ring") |
| sealed_vent | gameplay | 8,392 | [0.487, 0.466, 0.406] | good: riveted box, bulging round cover with boss and 4 bolts, side pipe stub. The top face is a recessed open panel; reads fine. (The pipe-stub-with-dome image sealed_vent_v2.png never lifted.) | sealed_vent_v3.png | b18eb012-1bb6-4dcd-9e86-6a38a05797d2 | f2058c49-950f-40f7-afb4-581b364d5719 ("box") |
| searchlight | dressing | 14,442 | [0.659, 0.517, 1.0] | good: drum, glass, yoke, turntable and box base all solid; closed back | searchlight_v2.png | 71c9dd51-f415-47de-b4b3-0d7e8b51e0f2 | fccdee01-1ee8-4a5b-b5c3-1281e890f7d8 ("searchlight on box base") |
| road_barrier | dressing | 38,354 | [0.994, 0.481, 0.581] | usable-with-fixes: right jersey-barrier shape, but a deep slit runs down the length, splitting it into two slabs (fill or weld the gap). Back mirrors the front. High tri count, decimate. | road_barrier_v2.png | 01b19133-b3fc-4ba3-947f-820e2d85ce38 | 735b868d-81e4-404f-b225-46a3870bc83e ("block") |
| water_tank | dressing | 17,152 | [0.658, 0.989, 0.735] | good: horizontal riveted tank on two thick saddle blocks, top hatch, valve and pipe stub. Closed back end. File: glb/water_tank_v2.glb. | water_tank_v3.png | f4e20fcd-1704-49ba-afad-d6c7fe04ff73 | 249589b0-355f-4035-aa4e-77e6a35a3b44 ("tank") |
| barrel | dressing | 18,248 | [0.853, 0.852, 1.0] | good: oil drum with rings, rim and bungs, closed all round | barrel.png | d574b9f9-14d8-4dc0-8df0-67d983233359 | 77895a7c-5c0e-4027-b9aa-5e551ff5d359 ("barrel") |
| fuel_pump | dressing | 14,620 | [0.783, 0.515, 1.0] | good: cabinet, blank dial, crank handle, hose and nozzle in holster, base. Back plain. | fuel_pump.png | 694b49c8-7d6e-4411-9bab-a6745ba2cc53 | bcfc8b8b-4669-4413-b523-79192fabb247 ("fuel pump") |
| generator | dressing | 32,382 | [0.728, 0.943, 0.999] | good: tube frame, tank, engine, exhaust, panel all separate and solid (high tri count, decimate). It has one red and one blue knob from the image; repaint if they clash. | generator.png | 443714e1-4e6e-4270-9565-9f37da1998fd | 533ff312-c1b2-4454-ad85-ea239b7a81e1 failed (no prompt); beec26fc-0f19-4825-b0fe-97870c72d633 ("generator") |
| crate_stack | dressing | 23,294 | [0.996, 0.638, 0.824] | usable-with-fixes: three crates with brackets and rope handles, but SAM made them open-topped (hollow when seen from above). Cap the tops or keep the camera low. | crate_stack.png | b3f8d1a0-ff39-4606-ac1f-e0fac2b684e8 | 479dec2a-b12d-4104-a10e-7da920036088 ("stack of wooden crates") |
| tarp_bundle | dressing | 20,402 | [0.994, 0.956, 0.808] | good: lumpy patched bundle with ropes all round, closed | tarp_bundle.png | 774186f1-6366-4ac9-966b-151f0b724370 | f9fbeb86-f85a-45a1-99b7-13de47896873 ("sack") |
| car_battery | dressing | 17,352 | [0.988, 0.696, 0.828] | good: case, lid, two terminals and strap handle, all sides closed | car_battery.png | 92733038-f06a-428c-8995-5b727ee6c52a | f6f07570-28b3-4123-879a-31a2b35576f9 ("battery") |

Not lifted: sealed_vent_v2.png (61d5c3ef-648a-45c7-b13a-06b9aa07a651), water_tank_v2.png (1dfd2434-7c38-4d61-bc1f-24d1085daaa3) and road_barrier_v3.png (6cdea573-10fd-451a-802d-83b7b2e2ef20) failed every lift (prompts tried: the object name, no prompt, "barrier", "bench", "table"). Not made: work_lamp, signpost_stump (budget).

## What makes SAM 3D fail
- **It is not the framing, background or file.** The same failing image also failed after padding it (object at ~55% of frame), cropping it tight, mirroring it, swapping white background for grey, uploading it as a fresh file instead of passing the image job id, and with `export_textured_glb` off. Background tone (white vs grey) made no difference either way.
- **The text prompt matters most.** `sam_3_3d` uses the prompt as a SAM 3 text concept to find the object. With **no prompt**, 8 of 8 lifts in this batch failed, including easy subjects (crate stack, barrel, generator, fuel pump) that then **succeeded on the first try** with a short noun prompt. A vague or odd noun also fails: the tarp failed with "bundle" and worked with "sack". The road barrier failed with "road barrier" and "barrier" but worked with "block".
- **Use one plain everyday noun that names the whole silhouette**: "barrel", "box", "tank", "battery", "sack", "block". Short prompts with a strong head noun worked too ("steel hatch box", "searchlight on box base").
- **Some images fail with every prompt**, and those were round or extruded shapes that read as ambiguous objects: an open-top cylinder tank, a dome-capped pipe stub, and a beam-on-two-feet barricade. For those, change the subject into something that clearly is a common object (the sealed vent as a riveted **box** with a round cover, the water tank **lying on saddle blocks**) rather than re-framing the same design.
- **Volumetric, closed shapes lift best.** Batch-1 failures were flat plates (hatch door, anchor plate, vent disc) or thin open structures (tripod). Every boxy, chunky redo lifted. Thin stilts still get dropped (batch-1 water tank), so put tanks on blocks.
- Failures cost nothing (refunded within about 15 to 30 seconds), so retrying a failed lift with 2 or 3 different one-word prompts is cheaper than a new image.

## Batch 3 (#1675): level dressing

Images: Higgsfield `nano_banana_3` (2k, opaque grey background). Lifts: `sam_3_3d`, textured GLB, all five worked the first time.

| prop | lift prompt | image job | result |
|---|---|---|---|
| wreck_bus | "bus" | e6a9fcb8-4722-4971-86bd-240e2d6a58ec | windows came out see-through on both sides: a dark cabin box is added before the bake |
| wreck_truck | "truck" | 8018120d-b675-49a4-9049-9a9bb241a660 | good; tail lights dulled (`DERED`) |
| market_cart | "cart" | 356cadf7-6bcc-4950-95c8-7a1f6d8bce48 | the sacks and cloth were lost: the `sandbags` and `tarp_bundle` lifts lie in the bed |
| dead_tree | "tree" | c342a75a-0371-47cd-904b-71bcf7c9bda9 | good; loose root tips dropped |
| rubble_pile | "pile of rocks" | e0ef9847-e6f6-4132-bffd-936261d4663f | came out as a ring: a smaller turned copy fills the middle |
