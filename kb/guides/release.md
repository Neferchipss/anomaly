# Release: from green `main` to a Windows game folder

For a person or an agent. Route: a green `main` → the tests → the export → `CREDITS.md` → launch and check.
Verified for Godot 4.6.2 on Windows 11, 2026-12-11 (commands read from `game/tools/export_windows.mjs` and `scripts/agent-tools.mjs`; the Godot setup follows `kb/guides/worker-setup-windows.md`).

## 1. Godot and export templates
- **Godot 4.6.2** (not 4.6.x in general). Put `godot.exe` on PATH, or in `C:\Tools\Godot`, or set `GODOT_BIN` to the exe or its folder. The export script checks that folder before PATH.
- **Export templates 4.6.2.stable**: Godot editor → Editor → Manage Export Templates. The script never downloads them; if they are missing it stops and prints the folder it expected.
- `main` must be green first: check its latest CI run on GitHub before you export.

## 2. Run the full test suite
From the repo root:
```
node scripts/agent-tools.mjs test
```
It runs `game/tests/run_all.gd` headless with a 480 s limit. The same thing by hand:
```
godot --headless --path game --script res://tests/run_all.gd
```
Pass = the last line reads `N/N passed` with no `FAIL` lines. On Windows, trust that line over the exit code. The suite takes several minutes; CI runs it in 4 shards on every PR.

## 3. Export the Windows build
From the repo root:
```
node game/tools/export_windows.mjs
```
It deletes the old `build/windows/`, imports the project, exports the preset `Windows Desktop` (`game/export_presets.cfg`) and zips the folder. Output:
- `build/windows/DEADPUMP.exe` (the game data is embedded in the exe, so the exe is the game)
- `build/DEADPUMP-windows.zip` (the same folder, zipped for NEFER)

Both are git-ignored. The import step rewrites tracked `game/art/**.import` files: run `git checkout -- game/art` before you commit anything.

## 4. CREDITS.md
`CREDITS.md` must list every third-party asset and every asset the swarm did not make itself, one row each, with: Asset, Used in, Author, Licence, Source. The `## Tools` section names Godot, Blender and the AI tools. Before a release, check every row:
- Any row marked "NOT cleared for commercial release" (ElevenLabs free plan, Suno free plan) must be regenerated on a paid plan or removed. Do not ship with one.
- Team sculpts with "licence to be confirmed" need NEFER's answer first.

## 5. Launch the exported game
Double-click `build\windows\DEADPUMP.exe`, or in PowerShell from the repo root:
```
.\build\windows\DEADPUMP.exe
```
Keep the exe in its folder; for NEFER's copy, unzip `build/DEADPUMP-windows.zip` and run the exe from there.

## 6. Checklist (play for about 10 minutes)
1. The game starts with no error window or console error.
2. The title / main menu loads with its buttons (play, Options, Credits, Quit).
3. Play from the menu → Level 1 loads and the player spawns in the arena.
4. Fire, and an enemy reacts (hit or chase).
5. Esc (or gamepad Start) opens Pause; Resume closes it and the game carries on.
6. Options: change one setting, then leave the screen.
7. Close the game and start it again: the changed setting is still set (Options saves).
8. Die once: the arena restarts (DESIGN → Mechanics: death restarts the current arena).
9. Open the Credits screen from the menu: it opens and shows its text.
10. Quit from the menu: the window closes with no error.

If any line fails, the release is not ready: file it as a bug with the line number and the output of step 2.