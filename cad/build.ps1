# Exports every printed part to cad\stl, plus the assembly pictures.
# Run build.cmd after changing params.scad.
$ErrorActionPreference = 'Continue'   # OpenSCAD writes progress to stderr; exit codes are checked instead
$scad = @('C:\Program Files\OpenSCAD\openscad.exe', 'C:\Program Files\OpenSCAD (Nightly)\openscad.exe') |
        Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $scad) { Write-Host 'OpenSCAD not found. Install it:  winget install OpenSCAD.OpenSCAD'; exit 1 }

$here = $PSScriptRoot
$out  = Join-Path $here 'stl'
New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out -Filter *.stl | Remove-Item   # start clean so old parts don't linger

# name, source file, -D overrides
$jobs = @(
    @('00_fit_check',          'fit_check.scad',       @()),
    @('01_lid_clips',          'lid_clips.scad',       @()),
    @('02_pi_cradle',          'pi_cradle.scad',       @()),
    @('03_fan_stand',          'fan_stand.scad',       @()),
    @('04_pc_plinth',          'k12_plinth.scad',      @()),
    @('05_storage_bins',       'storage_bins.scad',    @()),
    @('06_strip_bay',          'strip_bay.scad',       @()),
    @('07_brick_cradle',       'brick_cradle.scad',    @()),
    @('08_cable_organizer',    'cable_organizer.scad', @())
)
foreach ($c in 0..2) { foreach ($r in 0..1) { $jobs += ,@("09_floor_tile_c${c}_r${r}", 'floor_tile.scad', @("col=$c", "row=$r")) } }

foreach ($j in $jobs) {
    $name, $src, $defs = $j
    $oargs = @('-o', (Join-Path $out "$name.stl"))
    foreach ($d in $defs) { $oargs += @('-D', $d) }
    $oargs += (Join-Path $here $src)
    $t = Get-Date
    Write-Host ("{0,-24}" -f $name) -NoNewline
    & $scad @oargs 2>&1 | Where-Object { $_ -match 'WARNING|ERROR' } | ForEach-Object { Write-Host "`n   $_" -ForegroundColor Yellow -NoNewline }
    if ($LASTEXITCODE -ne 0) { Write-Host "`nOpenSCAD failed on $name" -ForegroundColor Red; exit 1 }
    Write-Host (" ok  ({0:n0} s)" -f ((Get-Date) - $t).TotalSeconds)
}

Write-Host 'assembly_top.png' -NoNewline
& $scad -o (Join-Path $here 'assembly_top.png') --preview --projection=o --imgsize=1800,1300 `
    --camera=222,156,0,0,0,0,1150 --colorscheme=Tomorrow (Join-Path $here 'assembly.scad') 2>$null
& $scad -o (Join-Path $here 'assembly_3d.png') --preview --imgsize=1800,1300 `
    --camera=222,140,20,55,0,25,1100 --colorscheme=Tomorrow (Join-Path $here 'assembly.scad') 2>$null
Write-Host ' ok'

$py = Get-Command python -ErrorAction SilentlyContinue
if ($py) { & python (Join-Path $here 'check_sizes.py') $out }

# ---- Blender: realistic renders + a lid-closed fit check (skipped if Blender isn't installed)
$blender = @('C:\Program Files\Blender Foundation\Blender 5.3\blender.exe') +
           (Get-ChildItem 'C:\Program Files\Blender Foundation' -Recurse -Filter blender.exe -ErrorAction SilentlyContinue | ForEach-Object FullName) |
           Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $blender) { Write-Host "`nBlender not found - skipping the renders."; exit 0 }
$bdir = Join-Path $here 'blender'
New-Item -ItemType Directory -Force $bdir | Out-Null
$groups = 'case_base','case_lid','tiles','holders','accent','bins','clips',
          'hw_pc','hw_pi','hw_switch','hw_brick','hw_strip','hw_fan','hw_fan_hub','hw_monitor'
Write-Host "`nBlender groups " -NoNewline
foreach ($g in $groups) {
    # \" so Windows PowerShell 5.1 hands OpenSCAD real quotes (which="hw_pc")
    # (piped so PowerShell waits: openscad.exe is a GUI program and would return at once)
    & $scad -o (Join-Path $bdir "$g.stl") -D "which=\`"$g\`"" (Join-Path $here 'assembly_parts.scad') 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path (Join-Path $bdir "$g.stl"))) { Write-Host "`nOpenSCAD failed on group $g" -ForegroundColor Red; exit 1 }
    Write-Host '.' -NoNewline
}
& $scad -o (Join-Path $bdir 'params.echo') (Join-Path $here 'scene_params.scad') 2>&1 | Out-Null
$json = [regex]::Match((Get-Content (Join-Path $bdir 'params.echo') -Raw), 'JSON(\{.*\})').Groups[1].Value -replace '\\"', '"'
[IO.File]::WriteAllText((Join-Path $bdir 'params.json'), $json, (New-Object Text.UTF8Encoding $false))
Write-Host ' ok'
& $blender -b --factory-startup -P (Join-Path $here 'blender_scene.py') -- $bdir $here (Join-Path $bdir 'params.json') 2>&1 |
    Where-Object { $_ -match '^(FIT|RENDER|SAVED)|Error|Traceback' } | ForEach-Object { Write-Host $_ }
