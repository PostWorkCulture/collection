# Bakes every raw export listed in tools/tripo/sources.json into collection/props/<room>/<name>.glb with bake_prop.py.
# Skips ones already baked unless -Force. Triangle and texture budgets by slot: big pieces and trees get more.
param([switch]$Force, [int]$From = 0, [int]$To = 9999)   # -From / -To: only that part of the list (to run two at once)
$ErrorActionPreference = 'Stop'
$repo = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$blender = "$env:LOCALAPPDATA\BlenderPortable\blender-4.2.3-windows-x64\blender.exe"
## triangles and texture size: 6k triangles indoors (the house's lamps draw each piece into their shadows several times;
## 12-30k cost 8-12 fps at the reference spots), bigger textures for the big pieces; trees, cypresses and hedges are
## many copies, so lighter still
$budget = @{
	'Kitchen counter' = @(6000, 2048); 'Back bar' = @(6000, 2048); 'Lounge sofa' = @(6000, 2048); 'Bed' = @(6000, 2048)
	'Dresser' = @(6000, 2048); 'Trees' = @(12000, 1024); 'Cypress' = @(8000, 1024); 'Clipped hedges' = @(3000, 1024)
	'Topiary' = @(10000, 1024)
	'Dragon' = @(20000, 2048)   # the Valley fort's cave dragon: one copy, the centrepiece, lit by its own fire
}
$list = @(Get-Content (Join-Path $PSScriptRoot 'sources.json') -Raw | ConvertFrom-Json | ForEach-Object { $_ })
for ($i = $From; $i -lt [math]::Min($To, $list.Count); $i++) {
	$s = $list[$i]
	if ($s.slot -like '*duplicate*') { continue }
	$b = $budget[$s.slot]; if (-not $b) { $b = @(6000, 1024) }
	$name = ($s.name.ToLower() -replace '[^a-z0-9]+', '_').Trim('_')
	$out = Join-Path $repo "collection\props\$($s.room)\$name.glb"
	if ((Test-Path $out) -and -not $Force) { continue }
	$ErrorActionPreference = 'Continue'   # Blender writes harmless notes to stderr
	$log = & $blender -b --factory-startup --python (Join-Path $PSScriptRoot 'bake_prop.py') -- (Join-Path $repo $s.file) $out $b[0] $b[1] 2>&1
	$ErrorActionPreference = 'Stop'
	$line = $log | Select-String 'BAKED' | Select-Object -First 1
	if ($line) { $line.Line } else { "FAILED $($s.name)"; $log | Select-Object -Last 8 }
}
