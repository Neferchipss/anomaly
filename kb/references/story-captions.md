# Story captions that never stop play

Reference breakdown for #608 (delivery mechanism only; NEFER writes the words).
From knowledge of the games; no timestamps captured, so each is "recalled", not re-watched.

| Game | How it tells story without stopping play | What we take |
|---|---|---|
| Hades (Supergiant) | Short spoken/text lines in a bottom-of-screen bubble while you keep moving; lines queue and never block input | Bottom placement, queueing, no input capture |
| Bastion (Supergiant) | A narrator line triggers by position in the level, so the story is tied to where you walk | Proximity-triggered, once per run, authored per marker |
| Borderlands 2 / Doom 2016 | Short caption or radio line on a trigger volume; combat continues | Trigger by proximity, 4 s on screen, fades, never over the crosshair |

Comic-style adaptation: hard-edged skewed bubble in the HUD's pink/ink style, 0.3 s fades, 4 s hold.

How ours compares: layout sits above the Rage bar, clear of the centre crosshair at 1280x720 and 1600x900 (see PR proof). Timings match the table above.
