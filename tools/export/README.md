# tools/export: the Windows build

`windows.ps1` exports the game with the "Windows Desktop" preset in `collection/export_presets.cfg` and zips it:

```powershell
.\tools\export\windows.ps1
```

- **Output:** `build\windows\FunTazeeYah.exe` and `FunTazeeYah.pck`, plus
  `build\funtazeeyah-windows-<commit>.zip` with both in a `FunTazeeYah` folder. The .exe and the .pck must
  stay side by side. `build\` is gitignored. (Until 11 Dec 2026 the game was "imok Collection" and so were its files.)
- **What goes in:** every resource the game uses, plus `level/valley/valley_flow.bin`, the Valley's flow map, which
  is read as a plain file. **What stays out:** the godot-ai and lightmap_bake add-ons, `tests/`, `autotest*.json`,
  `shots/`, the two character review scenes and the lightmap's bake scene.
- **Shaders baked at export** (the preset's `shader_baker/enabled`): a player's first launch then takes about 30 s to
  playable instead of about 106 s (measured 9 Dec, empty user folder). Godot only bakes in a windowed export, and a
  windowed export of the project would start the godot-ai plugin, which could join another session's editor bridge.
  So the script copies `collection\` to `build\export_project\` (about 1 GB, kept between runs so later copies are
  quick) and takes the plugin and its `_mcp_game_helper` autoload out of the copy's `project.godot`, then exports
  from the copy. A Godot window shows for about a minute; leave it be. The log is `build\export_windows.log`; the
  script warns if the baker didn't run.
- **Export templates:** Godot's own, `Godot_v4.7.2-stable_export_templates.tpz` from
  https://github.com/godotengine/godot/releases/tag/4.7.2-stable (1.2 GB; check it against that release's
  `SHA512-SUMS.txt`). Only the four `windows_*_x86_64*.exe` files and `version.txt` are needed, in
  `%APPDATA%\Godot\export_templates\4.7.2.stable\`. Installed on the "bakes" PC on 9 Dec 2026. Moving to another
  Godot version needs that version's templates.
- A whole run takes about 100 s: the copy, the export (about 60 s) and the zip.
- The .exe's icon is `collection/icon.png` (the preset's `application/icon`; drawn by `tools/icon/make_icon.py`). Its version is
  stamped into the copy's preset by the script, never the repo's: the commit's date, then how many commits `main` has
  (`2026.12.15.482`). Right-click the .exe → Properties → Details shows it. The copy's `project.godot` gets it too, with the
  commit (`application/config/version`), which the game shows on its start and pause screens and logs (18 Dec, `ui/version.gd`).

## Updates on itch.io (Pete, 10 Dec 2026)
Builds go out on itch.io. Players who install with the itch app get each new build by themselves, as a patch.

```powershell
.\tools\export\windows.ps1 -Push
```

exports, uploads `build\windows\` with butler to the page in `tools\export\itch.txt` (one line, `user/game`, the end
of the page's address `https://user.itch.io/game`) on the `windows` channel, tagged with the commit, then zips as usual.
It stops before exporting if butler is missing, `itch.txt` is missing or `collection\` has changes or new (untracked, not ignored) files that aren't committed.

Once per PC: install butler (itch's own download, https://itch.io/docs/butler/installing.html, put on the PATH), then
`butler login`, which opens the browser to sign in to itch.io; the key it keeps stays on the PC. Check with
`butler status <user/game>:windows` after a push: it shows the build being processed, then live.

## Testing a build like a new player's PC
The build keeps its settings, logs and shader cache in `%APPDATA%\Godot\app_userdata\FunTazeeYah\`, the same
folder as the game run from the editor (it was `imok Collection\` before the rename; the first start under the new
name copies the old folder's `settings.cfg` across, `autoload/settings.gd`). To start it as on a fresh PC, point
`APPDATA` at an empty folder for that one run:

```powershell
$env:APPDATA = "C:\some\empty\folder"; & ".\build\windows\FunTazeeYah.exe"
```

Its log is then in that folder's `Godot\app_userdata\FunTazeeYah\logs\godot.log`. A checks file runs in the
build too (`& ".\build\windows\FunTazeeYah.exe" -- --autotest=C:\full\path\checks.json`); it writes its log and
pictures to a `shots\` folder next to the .exe, so delete that before zipping by hand (`windows.ps1` starts clean).

## If the build loads slowly
About 11 s to playable is normal on the "bakes" laptop; the game run from the editor is about 12 s. If the build takes
40 s or more every launch (Quit to menu a minute), Godot's pipeline cache has probably gone stale: it stops being used
and is never written again (9 Dec 2026, DESIGN.md Known issues "The Windows build"). Delete
`%APPDATA%\Godot\app_userdata\FunTazeeYah\vulkan\pipelines.forward_plus.*.cache` (not the `.editor.cache`, the
editor's own); the next launch is slow while it makes a new one, and the ones after are quick. To time it, the checks'
`"quit_menu": true` logs the load and a Quit to menu (`autotest.json` in CLAUDE.md).
