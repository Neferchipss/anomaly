# Boss pips HUD (no boss health bar)

Task #557. Three phase pips at top centre; under the current pip one dot per weakpoint still alive.

- **Hades / Elden Ring boss bars** are the thing we avoid: a long bar tells you a number, not what to do. Our pips tell you the *next objective*.
- **Shadow of the Colossus** (no boss HP bar; the grip meter and glowing sigils are the only guide): the weakpoints are the progress. Same idea, dots stand in for sigils.
- **Cuphead boss phase markers** (phase changes are discrete, readable beats): pips fill on `boss_phase_changed`.
- Ours: 64x18 px skewed pips, dots 12 px; reads at 1280x720 with no red/amber/cyan/acid green. Highlight is cream, border is the HUD magenta.

## Boss title card (task #1122)
- **Sekiro / Elden Ring**: a name slammed across the screen for ~2 s, game keeps running or the fight hasn't started; the name is the whole message.
- **Hades**: short banner, never blocks input. **DOOM Eternal**: a quick name sting, no cutscene.
- Ours: 2.0 s (`Tune.data.boss_title_card_s`), cream comic lettering with ink outline in the tool-card family, slams in over 0.14 s, sits in the upper third below the pips, takes no input, shows once per fight.
