# Records a bot match as a smooth video with Godot's Movie Maker, from the repo root:
#   .\tools\movie\record.ps1 -Map valley -Secs 30 -Out docs\screenshots\clips\valley.mp4
# The game plays an 8-bot match (you are one of the bots, seen in first person) and Godot writes every frame at a
# fixed 60 fps however long each takes to draw, so the clip is smooth even when the PC isn't. ffmpeg then makes an
# MP4 from it, starting -Skip seconds in (past the loading screen), 1280 wide: about 15 MB for 30 s, under the 30 MB
# a file can be to reach Pete's phone.
# -Mode collection or king. -Keep leaves the raw .avi (about 7 MB a second) beside the MP4.
# Needs ffmpeg on the PATH (winget install Gyan.FFmpeg). Close nothing: it runs its own window.
param(
  [string]$Map = 'mansion',
  [string]$Mode = 'collection',
  [int]$Secs = 30,
  [double]$Skip = 3,
  [string]$Out = '',
  [switch]$Keep
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$proj = Join-Path $repo 'collection'
$console = (Get-Command Godot_v4.7.2-stable_win64_console.exe).Source
$ffmpeg = (Get-Command ffmpeg).Source
if ($Out -eq '') { $Out = Join-Path $repo "docs\screenshots\clips\$Map`_$Mode.mp4" }
$Out = [IO.Path]::GetFullPath($Out)
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
$avi = [IO.Path]::ChangeExtension($Out, '.avi')

# a one-off autotest.json (put back after, whatever happens)
$cfgPath = Join-Path $proj 'autotest.json'
$orig = [IO.File]::ReadAllText($cfgPath)
$cfg = "{`"enabled`": true, `"quit`": true, `"map`": `"$Map`", `"mode`": `"$Mode`", `"bots_match`": true, `"match_secs`": $Secs, `"log`": `"movie`"}"
try {
  [IO.File]::WriteAllText($cfgPath, $cfg, (New-Object Text.UTF8Encoding $false))
  # (Godot's log goes to a file beside the clip: Movie Maker reads every frame back, and with drawing on its own
  # thread Godot warns about that on every frame)
  $log = [IO.Path]::ChangeExtension($Out, '.log')
  $p = Start-Process -FilePath $console -ArgumentList '--path', "`"$proj`"", '--windowed', '--write-movie', "`"$avi`"", '--fixed-fps', '60' -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
  if (-not $p.WaitForExit(1800000)) { Stop-Process -Id $p.Id -Force; throw 'the recording ran over 30 minutes' }
} finally {
  [IO.File]::WriteAllText($cfgPath, $orig, (New-Object Text.UTF8Encoding $false))
}
if (-not (Test-Path $avi)) { throw "no recording at $avi" }
& $ffmpeg -v error -y -ss $Skip -i $avi -vf scale=1280:-2 -c:v libx264 -preset slow -crf 26 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart $Out
if (-not (Test-Path $Out)) { throw "ffmpeg made no MP4; the recording is kept at $avi" }
if (-not $Keep) { Remove-Item $avi, $log, "$log.err" -ErrorAction SilentlyContinue }
$mb = [math]::Round((Get-Item $Out).Length / 1MB, 1)
"Recorded $Out ($mb MB)"
