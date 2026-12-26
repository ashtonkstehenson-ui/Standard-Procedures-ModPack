[CmdletBinding()]
param(
    [string]$GameDir,
    [switch]$PrepareOnly,
    [switch]$CashRun,
    [string]$CashRunDir
)
# Windows PowerShell 5.1 or higher. Copy the five stock files into a disposable
# local run directory. Do not edit Steam, its Workshop cache or the base profile.
$ErrorActionPreference = 'Stop'
Import-Module "$PSHOME\Modules\Microsoft.PowerShell.Utility"
$build = '27664263'
$runtime = 'Standard_Procedures.exe'
$bundle = 'Standard_Procedures.pck'
$files = @{
    'Standard_Procedures.exe' = '207D3CE20528B82A45FEC2302B11E8E4949BC0E2657B1F08350097A3DC34409C'
    'Standard_Procedures.pck' = '5B502A374C48D76CCC5DEA01EA95563EF97E12602E9D4F0D2C01AA4BF6E0A2B3'
    'libdd3d.windows.template_release.x86_64.dll' = 'C2DAA6BA64696F1B5AEBD84E19331FBDFA31CE8745F48203B6F2E628507D7043'
    'libgodotsteam.windows.template_release.x86_64.dll' = '176A0CC3B9C8E0F29C58126A98F0ED28EB772D0C859AAA8F894011BD54C94873'
    'steam_api64.dll' = '8DE54D32508E216C9135B8BF025749243D44E404C1C22A8E5FE35ACECABE7A9C'
}

function Get-BankRaidSource {
    $uninstall = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 3585490'
    $location = Get-ItemPropertyValue -LiteralPath $uninstall -Name InstallLocation -ErrorAction SilentlyContinue
    if ($location -and [IO.File]::Exists([IO.Path]::Combine($location, $bundle))) { return $location }
    $steam = Get-ItemPropertyValue -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath
    $locations = @($steam)
    foreach ($line in Get-Content -LiteralPath (Join-Path $steam 'steamapps\libraryfolders.vdf') -Encoding UTF8) {
        if ($line -match '^\s*"path"\s+"([^"]+)"') { $locations += $Matches[1].Replace('\\','\') }
    }
    foreach ($candidate in $locations) {
        $place = Join-Path $candidate 'steamapps\common\Standard Procedures'
        if ([IO.File]::Exists([IO.Path]::Combine($place,$bundle))) { return $place }
    }
    throw 'Standard Procedures not found. Supply -GameDir with the path to the installed Steam game.'
}

function Test-BankRaidFile([string]$Path, [string]$Expected) {
    return ([IO.File]::Exists($Path) -and !(Get-Item -LiteralPath $Path).LinkType -and
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $Expected)
}

try {
    $mod = Join-Path $PSScriptRoot 'mod\register.gd'
    if ($CashRun) {
        # The map and mode folders are siblings in a combined source checkout.
        if (!$CashRunDir) { $CashRunDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'Cash Run' }
        # Pin only the six runtime files. No download or install here.
        $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'cash-run.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $cashRoot = (Get-Item -LiteralPath (Join-Path $CashRunDir 'mod') -ErrorAction SilentlyContinue)
        if (!$cashRoot -or !$cashRoot.PSIsContainer) {
            throw 'Cash Run is missing. Use the combined v1.2.0 installer or specify -CashRunDir for a source checkout.'
        }
        foreach ($file in 'register.gd','cash_run.gd','cash_run.tscn','sealed_bag.gd','sealed_bag.tscn','status.gd') {
            if (!(Test-BankRaidFile (Join-Path $cashRoot.FullName $file) $manifest.$file)) {
                throw "Missing or incompatible Cash Run file $file. Restore the matching Cash Run files from this checkout."
            }
        }
        $cashMod = Join-Path $cashRoot.FullName 'register.gd'
    }
    foreach ($name in 'mod\register.gd','mod\bank.tscn','Local\scene.bin','Local\scene.json','Local\sky-v2.png','cache.json') {
        if (![IO.File]::Exists((Join-Path $PSScriptRoot $name))) {
            throw "Missing $name. See the map preparation steps in Sperm Bank/README.md."
        }
    }
    $index = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'cache.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($entry in $index.PSObject.Properties) {
        if ($entry.Name -notmatch '^[a-zA-Z0-9_.-]+$') { throw 'Invalid file entry.' }
        if (!(Test-BankRaidFile (Join-Path $PSScriptRoot ('Local\' + $entry.Name)) $entry.Value)) {
            throw "Wrong or incomplete map resource $($entry.Name). Check your local cache."
        }
    }
    if (!$GameDir) { $GameDir = Get-BankRaidSource }
    if (!$PrepareOnly -and (Get-Process -Name Standard_Procedures -ErrorAction SilentlyContinue)) {
        throw 'Close Standard Procedures before starting the mod.'
    }
    Write-Host "Sperm Bank / checking Standard Procedures 1.0.8, Steam build $build"
    foreach ($name in $files.Keys) {
        if (!(Test-BankRaidFile (Join-Path $GameDir $name) $files[$name])) {
            throw "Incompatible game file $name. This map targets Steam build $build. No game files changed."
        }
    }
    $work = Join-Path $env:LOCALAPPDATA "SPBankRaid\Game-$build"
    if ($CashRun) { $work = Join-Path $env:LOCALAPPDATA "SPBankRaid\CashRun-$build" }
    $marker = Join-Path $work 'override.cfg'
    $first = '; SP Bank Raid local copy 1'
    if (Test-Path -LiteralPath $work) {
        if ((Get-Item -LiteralPath $work).LinkType -or ![IO.File]::Exists($marker) -or
            (Get-Item -LiteralPath $marker).LinkType -or (Get-Content -LiteralPath $marker -TotalCount 1) -ne $first) {
            throw "This folder does not belong to the map launcher. $work"
        }
    } else {
        [IO.Directory]::CreateDirectory($work) | Out-Null
    }
    $settings = @($first,'[application]','run/flush_stdout_on_print=true','config/name="Standard Procedures - Bank Raid"','[autoload]',('BankRaid="*'+ $mod.Replace('\','/') +'"'))
    if ($CashRun) {
        # Both players must see the same mode list. Load Bank Raid first.
        $settings += 'CashRun="*' + $cashMod.Replace('\','/') + '"'
    }
    # Standalone folders may bundle the helper locally. A source checkout
    # shares one copy across the three independent launchers.
    $previewFile = Join-Path $PSScriptRoot 'tools\standalone.gd'
    if (!(Test-Path -LiteralPath $previewFile -PathType Leaf)) {
        $previewFile = Join-Path (Split-Path -Parent $PSScriptRoot) 'Double Stitch\tools\standalone.gd'
    }
    if (Test-Path -LiteralPath $previewFile -PathType Leaf) {
        $settings += 'StandalonePreviews="*' + $previewFile.Replace('\','/') + '"'
    } else {
        Write-Warning 'Missing tools\standalone.gd. Use the complete source checkout for item preview cleanup.'
    }
    [IO.File]::WriteAllLines($marker, [string[]]$settings, [Text.UTF8Encoding]::new($false))
    foreach ($name in $files.Keys) {
        $dest = Join-Path $work $name
        if (!(Test-Path -LiteralPath $dest)) { [IO.File]::Copy((Join-Path $GameDir $name),$dest,$false) }
        if (!(Test-BankRaidFile $dest $files[$name])) { throw "Unexpected cached game file $dest." }
    }
    if ($CashRun) {
        Write-Host 'Ready. Host offline or friends only. Select CASH RUN and Sperm Bank.'
    } else {
        Write-Host 'Ready. Host offline or friends only. Select BANK RAID and Sperm Bank.'
    }
    if (!$PrepareOnly) {
        Start-Process -FilePath (Join-Path $work $runtime) -WorkingDirectory $work
    }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
