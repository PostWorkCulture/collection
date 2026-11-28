# Files one Tripo export: moves the newest .glb in Downloads to art_source/tripo/<room>/<Name>.glb (never overwrites,
# checks the copy byte for byte, then removes the download) and records it in tools/tripo/sources.json.
# art_source/ stays on the PC (gitignored): the raw exports are 5-70 MB each. Only the game's own baked copies are committed.
# Usage: .\tools\tripo\file_export.ps1 -Room hall -Name "Walnut Grandfather Clock" -Slot "Grandfather clock" -Tripo <slug-uuid>
param(
	[Parameter(Mandatory)][string]$Room,
	[Parameter(Mandatory)][string]$Name,
	[Parameter(Mandatory)][string]$Slot,
	[Parameter(Mandatory)][string]$Tripo,
	[int]$MaxAgeMinutes = 10,
	[string]$Source = ''   # a given download instead of the newest .glb
)
$ErrorActionPreference = 'Stop'
$repo = Resolve-Path (Join-Path $PSScriptRoot '..\..')
if ($Source) { $src = Get-Item $Source } else {
	$src = Get-ChildItem "$env:USERPROFILE\Downloads" -File -Filter *.glb |
		Where-Object { $_.LastWriteTime -gt (Get-Date).AddMinutes(-$MaxAgeMinutes) } |
		Sort-Object LastWriteTime -Descending | Select-Object -First 1
}
if (-not $src) { throw "No .glb from the last $MaxAgeMinutes minutes in Downloads" }

$dir = Join-Path $repo "art_source\tripo\$Room"
New-Item -ItemType Directory -Force $dir | Out-Null
$dest = Join-Path $dir "$Name.glb"
$n = 2
while (Test-Path $dest) { $dest = Join-Path $dir "$Name $n.glb"; $n++ }
Copy-Item $src.FullName $dest
if ((Get-FileHash $src.FullName).Hash -ne (Get-FileHash $dest).Hash) { throw "Copy differs from the download; left both in place" }
try { Remove-Item $src.FullName -ErrorAction Stop } catch { Write-Warning "Copied, but could not remove $($src.FullName)" }

$manifest = Join-Path $PSScriptRoot 'sources.json'
$list = @()
if (Test-Path $manifest) { $list = @(Get-Content $manifest -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }   # (5.1 hands back the array as one object)
$rel = (Resolve-Path $dest).Path.Substring($repo.Path.Length + 1).Replace('\', '/')
$list += [pscustomobject]@{
	name = $Name; room = $Room; slot = $Slot; file = $rel; bytes = (Get-Item $dest).Length
	tripo = "https://studio.tripo3d.ai/3d-model/$Tripo"; exported = (Get-Date -Format 'yyyy-MM-dd')
}
[IO.File]::WriteAllText($manifest, (ConvertTo-Json -InputObject $list -Depth 4), (New-Object Text.UTF8Encoding $false))
"$rel ($([math]::Round((Get-Item $dest).Length/1MB,1)) MB)"
