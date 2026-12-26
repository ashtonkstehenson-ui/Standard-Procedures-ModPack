[CmdletBinding()]
param([string] $GameDir, [switch] $PrepareOnly)
# Windows PowerShell 5.1. No downloads. The Steam install is read only.
$ErrorActionPreference = 'Stop'
Import-Module "$PSHOME\Modules\Microsoft.PowerShell.Utility"
$build = '27664263'
$exe = 'Standard_Procedures.exe'
$pack = 'Standard_Procedures.pck'
$stock = @{
    'Standard_Procedures.exe' = '207D3CE20528B82A45FEC2302B11E8E4949BC0E2657B1F08350097A3DC34409C'
    'Standard_Procedures.pck' = '5B502A374C48D76CCC5DEA01EA95563EF97E12602E9D4F0D2C01AA4BF6E0A2B3'
    'libdd3d.windows.template_release.x86_64.dll' = 'C2DAA6BA64696F1B5AEBD84E19331FBDFA31CE8745F48203B6F2E628507D7043'
    'libgodotsteam.windows.template_release.x86_64.dll' = '176A0CC3B9C8E0F29C58126A98F0ED28EB772D0C859AAA8F894011BD54C94873'
    'steam_api64.dll' = '8DE54D32508E216C9135B8BF025749243D44E404C1C22A8E5FE35ACECABE7A9C'
}
$patched = 'DE33E44DF9B9F4ABC2BEE93E3AF610359467D232711A43F84079CC83DB2D2B4E'
$delta = '497DEE5DB025DC0919FA3CC66ED4811413D397DAF91590B0EBB6F295BCB65DC9'
$marker = '; Double Stitch private copy 1'
$utf8 = [Text.UTF8Encoding]::new($false)

function Find-DoubleStitchGame {
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 3585490'
    $path = Get-ItemPropertyValue -LiteralPath $key -Name InstallLocation -ErrorAction SilentlyContinue
    if ($path -and [IO.File]::Exists([IO.Path]::Combine($path, $pack))) { return $path }
    $steam = Get-ItemPropertyValue -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction SilentlyContinue
    if ($steam) {
        $libraries = @($steam)
        $config = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if ([IO.File]::Exists($config)) {
            foreach ($line in Get-Content -LiteralPath $config -Encoding UTF8) {
                if ($line -match '^\s*"path"\s+"([^"]+)"') { $libraries += $Matches[1].Replace('\\','\') }
            }
        }
        foreach ($library in $libraries) {
            $path = Join-Path $library 'steamapps\common\Standard Procedures'
            if ([IO.File]::Exists([IO.Path]::Combine($path, $pack))) { return $path }
        }
    }
    throw 'Cannot find Standard Procedures. Supply -GameDir with the path to your Steam installation.'
}

function Assert-DoubleStitchPath([string] $Path, [switch] $Directory) {
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.PSIsContainer -ne $Directory.IsPresent -or $item.LinkType -or
        ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Unexpected file type or link at $Path."
    }
}

function Assert-DoubleStitchHash([string] $Path, [string] $Hash) {
    Assert-DoubleStitchPath $Path
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Hash) {
        throw "Unexpected file at $Path. Double Stitch requires Standard Procedures 1.0.8 build $build."
    }
}

function New-DoubleStitchGame {
    # A unique staging folder makes an interrupted build safe to retry.
    $stage = Join-Path $root ('Stage-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $stage
    Assert-DoubleStitchPath $stage -Directory
    Write-Host "Preparing your own local copy in $stage"
    foreach ($name in $stock.Keys) {
        $to = Join-Path $stage $name
        [IO.File]::Copy((Join-Path $GameDir $name), $to, $false)
        Assert-DoubleStitchHash $to $stock[$name]
    }
    $setup = @($marker, '[application]', 'config/name="SP Double Stitch Builder"', '[autoload]',
        ('StitchBuilder="*' + $builder.Replace('\','/') + '"'))
    $cfg = Join-Path $stage 'override.cfg'
    [IO.File]::WriteAllLines($cfg, [string[]] $setup, $utf8)
    $options = '--headless --audio-driver Dummy --log-file prepare.log --quit-after 2'
    $child = Start-Process -FilePath (Join-Path $stage $exe) -WorkingDirectory $stage -WindowStyle Hidden -ArgumentList $options -PassThru
    $null = $child.Handle
    if (!$child.WaitForExit(90000)) {
        $child.Kill()
        throw "The offline builder timed out. See $stage\prepare.log."
    }
    $patch = Join-Path $stage 'lookup.patch'
    if ($child.ExitCode -ne 0 -or ![IO.File]::Exists($patch)) {
        throw "The offline builder failed (code $($child.ExitCode)). See $stage\prepare.log."
    }
    Assert-DoubleStitchHash $patch $delta
    $bytes = [IO.File]::ReadAllBytes($patch)
    $bundle = Join-Path $stage $pack
    Assert-DoubleStitchHash $bundle $stock[$pack]
    $file = [IO.File]::Open($bundle, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        $file.Position = $file.Length
        $file.Write($bytes, 32, $bytes.Length - 32)
        $file.Position = 320778140
        $file.Write($bytes, 0, 32)
    } finally {
        $file.Dispose()
    }
    Assert-DoubleStitchHash $bundle $patched
    foreach ($temporary in 'lookup.patch','prepare.log') {
        $filePath = Join-Path $stage $temporary
        if ([IO.File]::Exists($filePath)) {
            Assert-DoubleStitchPath $filePath
            Remove-Item -LiteralPath $filePath
        }
    }
    [IO.File]::WriteAllLines($cfg, [string[]] $settings, $utf8)
    [IO.Directory]::Move($stage, $work)
}

try {
    $builder = Join-Path $PSScriptRoot 'tools\prepare.gd'
    $wardrobe = Join-Path $PSScriptRoot 'mod\wardrobe.gd'
    $previews = Join-Path $PSScriptRoot 'tools\standalone.gd'
    Assert-DoubleStitchPath $previews
    Assert-DoubleStitchPath $builder
    Assert-DoubleStitchPath $wardrobe
    $mod = Join-Path $PSScriptRoot 'mod'
    foreach ($entry in 'collection.gd','picker.gd','headgear.gd','millinery.gd','incognito.gd','mascots.gd',
        'novelty.gd','spinner.gd','sweets.gd','lollipop.gd','lollipop.tscn','candy_icon.gd','fabric/colors.json') {
        Assert-DoubleStitchPath (Join-Path $mod $entry)
    }
    $fabric = Get-Content -LiteralPath (Join-Path $mod 'fabric/colors.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if (@($fabric.PSObject.Properties).Count -ne 76) { throw 'Unexpected fabric list. Extract the whole ZIP.' }
    foreach ($entry in $fabric.PSObject.Properties) {
        if ($entry.Name -cnotmatch '^[a-z0-9_-]+$') { throw 'Invalid fabric name.' }
        Assert-DoubleStitchPath (Join-Path $mod ('fabric/' + $entry.Name + '.png'))
    }
    if (!$GameDir) { $GameDir = Find-DoubleStitchGame }
    $GameDir = (Get-Item -LiteralPath $GameDir).FullName
    Assert-DoubleStitchPath $GameDir -Directory
    Write-Host "Checking Standard Procedures 1.0.8, Steam build $build"
    foreach ($name in $stock.Keys) {
        Assert-DoubleStitchHash (Join-Path $GameDir $name) $stock[$name]
    }
    $root = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'SPDoubleStitch'
    $work = Join-Path $root "Game-$build"
    if ($root.StartsWith($GameDir.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) -or $GameDir -eq $root) {
        throw 'The Double Stitch cache must be outside the game installation.'
    }
    if (!(Test-Path -LiteralPath $root)) { $null = New-Item -ItemType Directory -Path $root }
    Assert-DoubleStitchPath $root -Directory
    $settings = @($marker, '[application]', 'run/flush_stdout_on_print=true',
        'config/name="Standard Procedures - Double Stitch"', '[autoload]',
        ('DoubleStitch="*' + $wardrobe.Replace('\','/') + '"'),
        ('StitchPreviews="*' + $previews.Replace('\','/') + '"'))
    if (!(Test-Path -LiteralPath $work)) { New-DoubleStitchGame }
    Assert-DoubleStitchPath $work -Directory
    $config = Join-Path $work 'override.cfg'
    Assert-DoubleStitchPath $config
    if ((Get-Content -LiteralPath $config -TotalCount 1) -ne $marker) {
        throw "This folder does not belong to the Double Stitch launcher. $work"
    }
    foreach ($entry in Get-ChildItem -LiteralPath $work -Force) {
        if (!$stock.ContainsKey($entry.Name) -and $entry.Name -ne 'override.cfg') {
            throw "Unexpected file in the Double Stitch cache. $($entry.FullName)"
        }
    }
    foreach ($name in $stock.Keys) {
        $expected = if ($name -eq $pack) { $patched } else { $stock[$name] }
        Assert-DoubleStitchHash (Join-Path $work $name) $expected
    }
    $game = Join-Path $work $exe
    if (Get-Process -Name 'Standard_Procedures' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $game }) {
        throw 'Double Stitch is already running.'
    }
    # Refresh the autoload path if the user moved the extracted mod folder.
    if ([IO.File]::ReadAllText($config) -ne (($settings -join [Environment]::NewLine) + [Environment]::NewLine)) {
        $newConfig = Join-Path $root ('settings-' + [guid]::NewGuid().ToString('N') + '.tmp')
        [IO.File]::WriteAllLines($newConfig, [string[]] $settings, $utf8)
        [IO.File]::Replace($newConfig, $config, ($newConfig + '.bak'))
        Remove-Item -LiteralPath ($newConfig + '.bak')
    }
    Write-Host "Double Stitch is ready. Open Customize and apply your outfit before joining a private game."
    if (!$PrepareOnly) {
        Start-Process -FilePath $game -WorkingDirectory $work
    }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
