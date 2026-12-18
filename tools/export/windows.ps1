# Builds the Windows release of FunTazeeYah (Pete, 9 Dec 2026: "let's start with Windows"; the game's name since 11 Dec).
#
#   .\tools\export\windows.ps1             export, then zip
#   .\tools\export\windows.ps1 -NoZip      export only
#   .\tools\export\windows.ps1 -Push       export, zip, then upload to itch.io with butler (Pete, 10 Dec: players on the
#                                          itch app get the update by themselves; only the changed parts download)
#
# -Push sends build\windows\ to the itch.io page in tools\export\itch.txt ("user/game"), channel "windows", tagged
# with the commit. It refuses a build of a collection\ with changes or new files that aren't committed, so every
# upload is a commit on main. butler must be installed and logged in once (`butler login`, see README.md).
#
# Uses the "Windows Desktop" preset in collection/export_presets.cfg and Godot 4.7.2's export templates, which live
# outside the repo in %APPDATA%\Godot\export_templates\4.7.2.stable (Godot's own download, see README.md here).
# Output: build\windows\ (the .exe and its .pck, which must stay side by side) and
# build\funtazeeyah-windows-<commit>.zip. build\ is gitignored.
#
# Godot's shader baker (the preset's shader_baker/enabled) only runs in a windowed export: a headless one skips it,
# and then a player's first launch spends about 80 s more compiling shaders (106 s to playable against 27.5 s).
# A windowed export would also start the godot-ai plugin, which could join another session's editor bridge, so this
# exports from a copy of collection/ in build\export_project with the plugin and its _mcp_game_helper autoload taken
# out of the copy's project.godot. A Godot window shows for about a minute while it exports.

param(
    [string]$Godot = "",
    [switch]$NoZip,
    [switch]$Push
)
$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path

# (before the minute of exporting: everything -Push needs is there, and the build will be a commit)
if ($Push) {
    $butler = Get-Command butler -ErrorAction SilentlyContinue
    if ($null -eq $butler) { throw "butler not found: install it and run 'butler login' (tools\export\README.md)" }
    $itchFile = Join-Path $PSScriptRoot "itch.txt"
    if (-not (Test-Path $itchFile)) { throw "No itch.io page set: put 'user/game' in $itchFile" }
    $target = (Get-Content $itchFile -TotalCount 1).Trim()
    Push-Location $root
    # (18 Dec, the review's B13: new files too, not only changed ones. The copy below takes the folder as it is, so an
    # untracked file went up in a build that said it was a commit. Ignored files, such as .godot\, don't count)
    $pending = $null -ne (git status --porcelain -- collection)
    Pop-Location
    if ($pending) { throw "collection\ has changes or new files that aren't committed: commit them first (or build from a clean worktree), so the upload is a commit" }
}

if ($Godot -eq "") {
    $found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4.7*_win64_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $found) { throw "Godot 4.7 console exe not found; pass -Godot <path>" }
    $Godot = $found.FullName
}
$templates = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable\windows_release_x86_64.exe"
if (-not (Test-Path $templates)) { throw "Export templates missing: $templates (see tools\export\README.md)" }

# 1. the copy: collection\ as it is on disk, with its import cache (.godot), without the test pictures (shots\)
$copy = Join-Path $root "build\export_project"
robocopy (Join-Path $root "collection") $copy /MIR /XD shots /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Copying collection\ failed (robocopy $LASTEXITCODE)" }
$proj = Join-Path $copy "project.godot"
$text = [IO.File]::ReadAllText($proj)
$text = [regex]::Replace($text, '(?m)^_mcp_game_helper=.*\r?\n', '')
$text = [regex]::Replace($text, '(?m)^enabled=PackedStringArray\(.*godot_ai.*\)\r?\n', '')
[IO.File]::WriteAllText($proj, $text, (New-Object Text.UTF8Encoding $false))
# (15 Dec) the .exe's version, in the copy's preset only: the commit's date, then how many commits main has, so every
# build's is its own and later ones are higher (2026.12.15.1530). Windows wants four numbers, so the commit's hash
# can't go in; the zip's name and the itch upload carry that. The icon is the preset's application/icon.
Push-Location $root
$day = (git show -s --format=%cd --date=format:%Y.%m.%d HEAD).Trim().Split(".") | ForEach-Object { [int]$_ }
$count = [int](git rev-list --count HEAD).Trim() % 65536
Pop-Location
$version = "{0}.{1}.{2}.{3}" -f $day[0], $day[1], $day[2], $count
$presetFile = Join-Path $copy "export_presets.cfg"
$ptext = [IO.File]::ReadAllText($presetFile)
$ptext = $ptext.Replace('application/file_version=""', "application/file_version=`"$version`"").Replace('application/product_version=""', "application/product_version=`"$version`"")
[IO.File]::WriteAllText($presetFile, $ptext, (New-Object Text.UTF8Encoding $false))
# (18 Dec, the review's T7) and the game's own: the version and the commit, which the start and pause screens show
# small and the log starts with (ui/version.gd)
Push-Location $root
$shaV = (git rev-parse --short HEAD).Trim()
Pop-Location
$text = [IO.File]::ReadAllText($proj)
$text = [regex]::Replace($text, '(?m)^config/version=.*\r?\n', '')
$text = [regex]::Replace($text, '(?m)^(config/name=.*\r?\n)', "`$1config/version=`"$version $shaV`"`n")
if ($text -notmatch 'config/version=') { throw "Couldn't write the version into the copy's project.godot" }
[IO.File]::WriteAllText($proj, $text, (New-Object Text.UTF8Encoding $false))

# 2. the export, windowed so the shader baker runs
$out = Join-Path $root "build\windows"
if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory -Force $out | Out-Null
$exe = Join-Path $out "FunTazeeYah.exe"
$pck = Join-Path $out "FunTazeeYah.pck"
$log = Join-Path $root "build\export_windows.log"
$sw = [Diagnostics.Stopwatch]::StartNew()
# (Windows PowerShell 5.1 turns each line Godot writes to stderr into an error record, which "Stop" throws on: an
# import's ERROR line stopped a good export, 12 Dec. The exit code and the files decide, below)
$ErrorActionPreference = "Continue"
& $Godot --path $copy --export-release "Windows Desktop" $exe *> $log
$code = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($code -ne 0 -or -not (Test-Path $exe) -or -not (Test-Path $pck)) { throw "Export failed (exit $code), see $log" }
if (-not (Select-String -Path $log -Pattern "Started Baking shaders" -Quiet)) { Write-Warning "The shader baker didn't run: first launches will be slow. See $log" }
if (Select-String -Path $log -Pattern "_mcp_game_helper" -Quiet) { Write-Warning "The log mentions _mcp_game_helper; check the build doesn't carry it. See $log" }
"Exported in {0:N0} s: exe {1:N0} MB, pck {2:N0} MB, version {3}" -f $sw.Elapsed.TotalSeconds, ((Get-Item $exe).Length / 1MB), ((Get-Item $pck).Length / 1MB), (Get-Item $exe).VersionInfo.FileVersion

if ($Push) {
    # 2b. the upload: butler sends only what changed since the last one, and the itch app patches players' copies
    Push-Location $root
    $ver = (git rev-parse --short HEAD).Trim()
    Pop-Location
    & $butler.Source push $out "${target}:windows" --userversion $ver
    if ($LASTEXITCODE -ne 0) { throw "butler push failed (exit $LASTEXITCODE)" }
    "Pushed $ver to ${target}:windows"
}

if ($NoZip) { return }
# 3. the zip, named for the commit (and "-dirty" if collection\ has changes not committed)
Push-Location $root
$sha = (git rev-parse --short HEAD).Trim()
$dirty = $null -ne (git status --porcelain --untracked-files=no -- collection)
Pop-Location
$name = "funtazeeyah-windows-$sha" + $(if ($dirty) { "-dirty" } else { "" })
$zip = Join-Path $root "build\$name.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
$stageRoot = Join-Path $root "build\zip"
if (Test-Path $stageRoot) { Remove-Item -Recurse -Force $stageRoot }
$stage = Join-Path $stageRoot "FunTazeeYah"
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item $exe, $pck $stage
Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal
Remove-Item -Recurse -Force $stageRoot
"Zipped: {0} ({1:N0} MB)" -f $zip, ((Get-Item $zip).Length / 1MB)
