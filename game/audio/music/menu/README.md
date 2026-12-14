# Menu music

Played by `MenuMusic` (`res://audio/menu_music.gd`) on the `Music` bus. Drop a file in under its name and let
Godot import it; no code or `.import` edits (the node sets looping itself). A missing file is silence.

| File | Heard | Loops |
|---|---|---|
| `title.ogg` | splash, title, level select, options, Codex, Tutorials, Upgrades | yes |
| `credits.ogg` | credits (from the title and after the ending) | yes |
| `level_clear.ogg` | the level cleared card | no |

New Game fades the title out over 0.8 s before the opening comic; any level launch fades it behind the loading
screen. Each `.ogg` added needs its recipe and a `CREDITS.md` line.

Gotcha: `test_menu_music.gd` points `folder` at an empty path and injects short streams, so real files here
never change its result.
