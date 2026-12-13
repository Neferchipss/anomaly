# Options menu (FPS settings + rebinding)
Used by: #174. Builds on [pause-menu](pause-menu.md) for the frame, palette and type.

## References
| Game | Where | Why it's good |
|---|---|---|
| DOOM Eternal | [Interface In Game](https://interfaceingame.com/games/doom-eternal/) | Tabs along the top, one setting per row: name left, control and value right. |
| Borderlands 3 | [Interface In Game](https://interfaceingame.com/games/borderlands-3/) | Comic-FPS framing; shoulder buttons switch tabs, hint shown on screen. |
| Guidelines | [Game Accessibility Guidelines: remappable controls](https://gameaccessibilityguidelines.com/allow-controls-to-be-remapped-reconfigured/) | Every control remappable on every device. |

The game rows are from general knowledge of those menus; no frames were captured or measured for this task.

## What makes it good
- One screen per topic, no nested sub-menus; the focused control is always outlined.
- Rebinding is a modal prompt that names the action and says how to cancel.
- A clash is never silent: say what already uses the input and offer a swap, so nothing ends up unbound.

## In our style
Pause card widened to 760 px, same slanted crimson ribbon, ink borders and halftone; toggles are full-width buttons so mouse, keyboard and pad use them the same way.

## Checklist
- [x] Readable at 1280×720 and 2560×1440
- [x] No reserved gameplay colours
- [x] Keyboard and gamepad reach every control (focus scrolls the bindings list)

## Audio volumes (#539)
| Source | Where | What it sets |
|---|---|---|
| Guidelines | [Game Accessibility Guidelines: separate volume controls](https://gameaccessibilityguidelines.com/provide-separate-volume-controls-or-mutes-for-effects-speech-and-background-music/) | Effects and music are controlled or muted separately, so one never has to drown the other. It names the Diablo 3, Killer Instinct and StarCraft II audio options as good examples (their screens were not viewed for this task). |

What we take: one slider per bus (Master, Music, Sound effects, Interface), shown as a percentage, 0 mutes, changes apply at once. Same row builder, frame and focus as the other sliders.

- [x] Music can be turned down or muted without touching gunfire
- [x] Values survive a restart

## Camera shake and hit-stop (#612)
| Source | Where | What it sets |
|---|---|---|
| ULTRAKILL | [wiki](https://ultrakill.wiki.gg/wiki/Parry), breakdown in [fps-impact-juice](fps-impact-juice.md) | A single screen-shake accessibility slider (0–200%). |

What we take: one slider on Gameplay for the shared multiplier, 0 is off. Unlike ULTRAKILL ours stops at 100%: the menu only turns the effect down.

## Reset tab (#690)
| Source | Where | What it sets |
|---|---|---|
| Guidelines | [Xbox Accessibility Guideline 115: error messages and destructive actions](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/115) | Let players confirm a destructive action; don't require a button hold to confirm it. Its Grounded example resets settings to "Factory Default". |

What we take: the reset is two separate presses (no hold), scoped to the open tab. The armed state is the same button with a crimson label, no pop-up, and it clears after 3 s.

- [x] One press never changes a setting
- [x] Keyboard and gamepad reach and press it on every tab

## Leaving a rebind prompt (#1824)
The prompt names a way out for the device in the player's hands: a keyboard or mouse capture cancels with ESC or the pad's B / Back (named per pad type). A pad capture cancels with ESC / Back only, so B stays bindable.
