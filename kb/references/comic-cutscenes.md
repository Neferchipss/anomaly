# Comic-page cutscenes (3D comic player)
Used by: #2025, #2038

## References
| Game | Where | Why it's good |
|---|---|---|
| Max Payne (2001) | https://en.wikipedia.org/wiki/Max_Payne_(video_game) | Story told in graphic-novel panels with voice-over between and during levels; panels were cheaper than animated cinematics and easy to reorder |
| XIII (2003) | https://en.wikipedia.org/wiki/XIII_(2003_video_game) | Cel-shaded look; comic insets pop up over the picture as moments happen |

Read as text only: no frames or video were studied, so timing and layout are not measured against either game. Our timings come from the final opening script (D-013).

## In our style
| Reference element | Our version |
|---|---|
| Max Payne: panels collect on a page, voice with written text | Panels fill a 1920x1080 page one by one and stay as stills; caption boxes reveal in step with the voice. Unlike theirs, each live panel is a moving 3D scene |
| Max Payne: panels are easy to reorder | A `ComicScript` resource: pages and panels are data |
| XIII: insets pop in beside the action, cel-shaded | The next panel pops in beside the last (`panel_break`), with the game's comic shader and inked, uneven outlines |

## Checklist
- [x] Panels accumulate on a page and stay readable as stills
- [x] Captions follow the voice and the captions option
- [ ] Side-by-side timing comparison (not done: no footage studied)
