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

## Failed lifts
The source images for hatch, grapple_anchor, sealed_vent, searchlight and road_barrier all look fine: one whole object, centred, plain background, no text. Even so, sam_3_3d returns "Something went wrong" within seconds every time, with or without a prompt. The failure seems tied to the image rather than to chance. Next options:
- Regenerate those images with a different seed or composition.
- Lift them with `image_to_3d` instead.


Made 2026-12-10 by the orchestrator on Higgsfield (nano_banana_2_1 source image, then Meta SAM 3D, sam_3_3d), NEFER's budget of 50 credits. Raw lifts: about 1 m on the longest side, 6k-41k tris. Each needs scaling to world size, decimating to the prop budget (≤3k tris for small props, ≤6k for big ones) and a VRAM-compressed texture before game use. The water tank (bad) and the five failed lifts are not included.
