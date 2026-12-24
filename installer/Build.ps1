# Windows PowerShell 5.1 or PowerShell 7, using only the local .NET Framework.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDir,
    [switch]$SignUpdate
)

$ErrorActionPreference = 'Stop'
Import-Module "$PSHOME\Modules\Microsoft.PowerShell.Utility"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$compiler = Join-Path $framework 'csc.exe'
$CashRepo = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName
& (Join-Path $PSScriptRoot 'Restore-Scenes.ps1')
$BankRepo = Join-Path $CashRepo 'Sperm Bank'
$MapDir = Join-Path $BankRepo 'Local'
$Intruder = Join-Path $CashRepo 'Intruder Maps'
$OutputDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)
$base = 'Cash-Run-Map-Pack-1.14.1'
$prefix = 'Cash Run Map Pack/'
$utf8 = [Text.UTF8Encoding]::new($false)
$tempRoot = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName.TrimEnd('\')
$token = 'SPBuild-' + [guid]::NewGuid().ToString('N')
$stage = Join-Path $tempRoot $token
$payload = Join-Path $stage 'payload'
$hashes = @{}

function Get-PayloadHash([string]$File) {
    return (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash.ToUpperInvariant()
}

function Add-PayloadFile([string]$Source, [string]$Relative, [string]$Expected) {
    if ($hashes.ContainsKey($Relative)) { throw "Duplicate payload path $Relative" }
    $item = Get-Item -LiteralPath $Source -Force
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a regular file at $Source"
    }
    $target = Join-Path $payload $Relative
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    [IO.File]::Copy($item.FullName, $target, $false)
    $actual = Get-PayloadHash $target
    if ($Expected -and $actual -ne $Expected) { throw "Checksum mismatch for $Relative" }
    $hashes[$Relative] = $actual
}

# Walk the wardrobe one directory at a time so that a junction is rejected
# before descent. Include runtime art and code only, never a local Game copy.
function Add-WardrobeDirectory([string]$Relative) {
    $dir = Get-Item -LiteralPath (Join-Path $CashRepo $Relative) -Force
    if (!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a regular wardrobe directory at $Relative"
    }
    foreach ($entry in (Get-ChildItem -LiteralPath $dir.FullName -Force)) {
        $path = "$Relative/$($entry.Name)"
        if ($entry.Name -cnotmatch '^[a-zA-Z0-9_+-][a-zA-Z0-9_ +.-]*$' -or $entry.Name.Contains('..') -or
                ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Unexpected wardrobe entry at $path"
        }
        if ($entry.PSIsContainer) {
            Add-WardrobeDirectory $path
        } elseif ($entry.Extension -cin '.gd','.tscn','.png','.json','.gdshader','.tres') {
            Add-PayloadFile $entry.FullName $path
        } else {
            throw "Unexpected file in the wardrobe runtime at $path"
        }
    }
}

function Write-PayloadList {
    [string[]]$lines = foreach ($name in ($hashes.Keys | Sort-Object)) {
        $hashes[$name] + '  ' + $name
    }
    [IO.File]::WriteAllLines((Join-Path $stage 'files.txt'), $lines, $utf8)
}

function Build-Program([string]$Target, [switch]$Setup) {
    # Relative resource names keep spaces and commas in build paths out of csc's
    # resource option syntax. Only Setup includes the archive and Play.exe hash.
    Write-PayloadList
    $options = @('/nologo', '/noconfig', '/target:winexe', '/platform:x64',
        '/codepage:65001', '/optimize+', '/win32manifest:app.manifest',
        '/resource:files.txt,files','/resource:UpdateKey.xml,update-key', '/resource:Heist.png,heist','/resource:Duck.png,duck', "/out:$Target")
    foreach ($lib in 'System','System.Core','System.Web.Extensions','System.Windows.Forms','System.Drawing',
            'System.IO.Compression','System.IO.Compression.FileSystem','Microsoft.CSharp') {
        $options += '/reference:' + (Join-Path $framework "$lib.dll")
    }
    if ($Setup) { $options += '/define:SETUP', '/resource:portable.zip,bundle' }
    & $compiler @options Program.cs Window.cs Theme.cs PackUpdate.cs UpdateFeed.cs
    if ($LASTEXITCODE -ne 0) { throw "csc failed building $Target ($LASTEXITCODE)" }
}

function New-PortableBundle {
    $zipPath = Join-Path $stage 'portable.zip'
    $zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in ($hashes.Keys | Sort-Object)) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $zip, (Join-Path $payload $name), ($prefix + $name),
                $(if ($name.EndsWith('.png') -or $name.EndsWith('.gz')) {[IO.Compression.CompressionLevel]::NoCompression} else {[IO.Compression.CompressionLevel]::Optimal}))
        }
    } finally { $zip.Dispose() }

    # Verify the exact entries that will be embedded in the setup executable.
    $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        if ($zip.Entries.Count -ne $hashes.Count) { throw 'Archive entry count mismatch.' }
        foreach ($name in $hashes.Keys) {
            $entry = $zip.GetEntry($prefix + $name)
            if (!$entry) { throw "Missing archive entry $name" }
            $stream = $entry.Open()
            try { $actual = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
            finally { $stream.Dispose() }
            if ($actual -ne $hashes[$name]) { throw "Archive verification failed for $name" }
        }
    } finally { $zip.Dispose() }
}

if (Test-Path -LiteralPath $stage) { throw "Temporary directory already exists at $stage" }
$cmd = [IO.File]::ReadAllText((Join-Path $CashRepo 'Play Cash Run.cmd'))
if (!$cmd.StartsWith('@echo off' + [Environment]::NewLine) -or !$cmd.Contains('"%~dp0Play.exe" %*')) {
    throw 'Check the CMD entrypoint and its Windows line endings.'
}
[void][IO.Directory]::CreateDirectory($stage)
try {
    foreach ($source in 'Program.cs','Window.cs','Theme.cs','PackUpdate.cs','UpdateFeed.cs','UpdateKey.xml','Heist.png','Duck.png','app.manifest') {
        [IO.File]::Copy((Join-Path $CashRepo "installer\$source"), (Join-Path $stage $source))
    }
    foreach ($name in 'README.md','AI-INSTALL.md','CREDITS.md','images/Field-Kit-Patterns.svg','images/Field-Kit-Premium.png','images/Field-Kit-Ammo.png',
            'images/Incognito-SMOG.png','images/Incognito-Zelenomash.png','images/Match-Rules.png','images/Night-Armory.png','images/Night-Flashlight.png','images/Night-Vision.png','Play Cash Run.cmd',
            'File locations.cmd','Cash Run/README.md','Sperm Bank/README.md','Sperm Bank/cache.json','Sperm Bank/cash-run.json',
            'Intruder Maps/README.md','Intruder Maps/TESTS.md','Intruder Maps/maps.json') {
        Add-PayloadFile (Join-Path $CashRepo $name) $name
    }

    foreach ($name in 'Double Stitch', 'Double Stitch/tools', 'Field Kit', 'Field Kit/Armory', 'Field Kit/Armory/icons','Field Kit/Armory/reports') {
        $dir = Get-Item -LiteralPath (Join-Path $CashRepo $name) -Force
        if (!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Expected a regular directory at $name"
        }
    }
    foreach ($name in 'Double Stitch/README.md','Double Stitch/tools/prepare.gd') {
        Add-PayloadFile (Join-Path $CashRepo $name) $name
    }
    Add-WardrobeDirectory 'Double Stitch/mod'
    foreach ($name in 'wardrobe.gd','collection.gd','picker.gd','headgear.gd','millinery.gd','incognito.gd','mascots.gd','novelty.gd',
            'spinner.gd','sweets.gd','lollipop.gd','lollipop.tscn','candy_icon.gd','fabric/colors.json') {
        if (!$hashes.ContainsKey("Double Stitch/mod/$name")) { throw "Missing Double Stitch file $name" }
    }
    $swatches = Get-Content -LiteralPath (Join-Path $payload 'Double Stitch/mod/fabric/colors.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if (@($swatches.PSObject.Properties).Count -eq 0) { throw 'Missing fabric swatches.' }
    foreach ($swatch in $swatches.PSObject.Properties) {
        if ($swatch.Name -cnotmatch '^[a-zA-Z0-9_-]+$' -or [string]$swatch.Value -notmatch '^[a-f0-9]{6}$' -or
                !$hashes.ContainsKey("Double Stitch/mod/fabric/$($swatch.Name).png")) {
            throw "Check Double Stitch fabric $($swatch.Name)"
        }
    }

    # Explicit allowlists exclude local developer files, loaders and test scripts.
    $fieldKitFiles = @('Field Kit/README.md')
    foreach ($scriptName in 'ammo','attachments','catalog','crossbow','desk','fitting','guns','handling','goggles','night','loadouts','register','shop','sidearms','sounds','resupply','startup') {
        $fieldKitFiles += "Field Kit/Armory/$scriptName.gd"
    }
    foreach ($model in 'argus','atlas','bison','cobalt','hush','jackal','kestrel','lynx','pike','rook','sable','swift','talon','warden','regent','vector','falcon','claw') {
        $fieldKitFiles += "Field Kit/Armory/icons/$model.png"
        if ($model -notin 'cobalt','talon') { $fieldKitFiles += "Field Kit/Armory/icons/magazine_fk_$model.png" }
        if ($model -notin 'cobalt','talon') { $fieldKitFiles += "Field Kit/Armory/reports/$model.wav" }
    }
    foreach ($voice in 'aks','mp','kestrel','lynx','swift') {
        $fieldKitFiles += "Field Kit/Armory/reports/$($voice)_can.wav"
    }
    $gearIcons = @('dot','prism','laser','vertical','angled','wrap','pad','cheek','well','brake','can','nvg','light')
    foreach ($gear in $gearIcons) {
        $fieldKitFiles += "Field Kit/Armory/icons/$gear.png"
    }
    foreach ($name in $fieldKitFiles) {
        $source = Join-Path $CashRepo $name
        if ((Get-Item -LiteralPath $source -Force).Length -eq 0) { throw "Empty Field Kit file $name" }
        Add-PayloadFile $source $name
    }

    $bankFiles = @('balloon.gd','balloon.tscn','bank.tscn','cables.gd','case.gd','case.tscn',
        'case_board.gd','doors.gd','level.gd','map_root.gd','pickups.gd','pickups_decoy.gd',
        'pickups_decoy.tscn','pickups_gear.gd','pickups_optic.tscn','pickups_peel.tscn',
        'pickups_sensor.gd','pickups_sensor.tscn','pickups_vest.tscn','props.gd','raid.gd',
        'raid.tscn','register.gd','register_mode.gd','systems.gd','vents.gd','zipline.gd')
    foreach ($name in $bankFiles) {
        Add-PayloadFile (Join-Path $BankRepo "mod\$name") "Sperm Bank/mod/$name"
    }

    $cash = Get-Content -LiteralPath (Join-Path $payload 'Sperm Bank/cash-run.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $cashFiles = @('register.gd','cash_run.gd','cash_run.tscn','sealed_bag.gd','sealed_bag.tscn','status.gd')
    if (@($cash.PSObject.Properties).Count -ne $cashFiles.Count) { throw 'Unexpected Cash Run index.' }
    foreach ($name in $cashFiles) {
        if ([string]$cash.$name -notmatch '^[a-f0-9]{64}$') { throw "Invalid Cash Run hash for $name" }
        Add-PayloadFile (Join-Path $CashRepo "Cash Run\mod\$name") "Cash Run/mod/$name" $cash.$name
    }

    $modeFiles = @('register.gd','round_gear.gd','setup_weapons.gd','team_spawns.gd','intruder_starts.gd','vip_spawns.gd',
        'spawn_spacing.gd','opening.gd','spread_starts.gd','arena_spawns.gd','arena_spawns.tscn',
        'undercover_spawns.gd','undercover_spawns.tscn','hostage_spawns.gd','hostage_spawns.tscn',
        'tdm_spawns.gd','tdm_spawns.tscn','freeplay_spawns.gd','freeplay_spawns.tscn',
        'rules_menu.gd','match_rules.gd','rule_spawner.gd','freeplay.gd',
        'vip_spawns.tscn','sites.gd','defusal.gd','defusal_hud.gd','defusal.tscn',
        'gun_game.gd','gun_hud.gd','gun_game.tscn')
    foreach ($source in (Get-ChildItem -File -LiteralPath (Join-Path $CashRepo 'Game Modes\mod'))) {
        if ($source.Extension -in '.tscn','.gd' -and $source.Name -cnotin $modeFiles) {
            throw "Check the Game Modes allowlist for $($source.Name). Keep tests in Game Modes/tests."
        }
    }
    foreach ($name in $modeFiles) {
        Add-PayloadFile (Join-Path $CashRepo "Game Modes\mod\$name") "Game Modes/mod/$name"
    }

    $map = Get-Content -LiteralPath (Join-Path $payload 'Sperm Bank/cache.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if (@($map.PSObject.Properties).Count -ne 106) { throw 'Expected exactly 106 map files.' }
    foreach ($entry in $map.PSObject.Properties) {
        $name = $entry.Name
        if ($name -cnotmatch '^[A-Za-z0-9_-]+\.(bin|json|png|wav)$' -or
                [string]$entry.Value -notmatch '^[a-f0-9]{64}$') { throw "Invalid map entry $name" }
        Add-PayloadFile (Join-Path $MapDir $name) "Sperm Bank/Local/$name" $entry.Value
    }
    $thumb = Join-Path $MapDir 'thumbnail.png'
    if (Test-Path -LiteralPath $thumb -PathType Leaf) {
        Add-PayloadFile $thumb 'Sperm Bank/Local/thumbnail.png'
    }

    foreach ($name in 'guide.gd','recovery.gd','workshop.gd','rail_cover.gd','monitor.gd','ladders.gd','level.gd','map.tscn','map_root.gd','register.gd','zipline.gd') {
        Add-PayloadFile (Join-Path $Intruder "mod\$name") "Intruder Maps/mod/$name"
    }
    $manifest = Get-Content -Raw -LiteralPath "$payload\Intruder Maps\maps.json" | ConvertFrom-Json
    if ($manifest.version -cne '1.0.7-cr13maps1141') { throw 'Check the lobby version in maps.json.' }
    $maps = $manifest.maps
    if (($maps.id -join ',') -cne 'mountainside,riverside,cliffside,headquarters,tutorial,cleanlevel3,tower,saloon,house,professional,trainheist,gas') {throw "Invalid map order"}
    $count = 0
    foreach ($map in $maps) {
        $dir = Join-Path $Intruder "Maps\$($map.id)"
        foreach ($name in 'scene.json','scene.bin','mission.json','ladders.json','zips.json','thumbnail.png') {
            if (!(Test-Path -LiteralPath (Join-Path $dir $name) -PathType Leaf)) {throw "Missing $name in $dir"}
        }
        if ($map.id -in 'tower','saloon','house','professional','trainheist','gas') {
            foreach ($needed in 'actions.json','interactive.json','interactive.bin') {
                if (!(Test-Path -LiteralPath (Join-Path $dir $needed) -PathType Leaf)) {throw "Missing $needed for $($map.id)"}
            }
        }
        foreach ($file in (Get-ChildItem -File -LiteralPath $dir)) {
            # Never ship the launcher backup of a damaged local map.
            if ($file.Name -cmatch '^scene\.bin\.[a-f0-9]{32}\.bak$') { continue }
            if ($file.Name -cnotmatch '^((scene|interactive)\.bin|[A-Za-z]+\.wav|thumbnail\.png|t[0-9]+\.png|(actions|interactive|mission|scene|ladders|zips)\.json)$') { throw "Unexpected map asset $file" }
            Add-PayloadFile $file.FullName "Intruder Maps/Maps/$($map.id)/$($file.Name)"
            $count++
        }
    }
    if ($count -ne 1499) { throw "Expected 1499 Intruder map assets, found $count. Check for mixed map versions." }
    # Keep the complete .bin files and verified local recovery data in both formats.
    foreach ($id in 'gas','house','saloon','tower') {
        $archive = "installer/scenes/$id.bin.gz"
        $path = Join-Path $CashRepo $archive
        Add-PayloadFile $path $archive
        $inputFile = [IO.File]::OpenRead((Join-Path $payload $archive))
        try {
            $stream = [IO.Compression.GZipStream]::new($inputFile,[IO.Compression.CompressionMode]::Decompress)
            try { $actual = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
            finally { $stream.Dispose() }
        } finally { $inputFile.Dispose() }
        if ($actual -ne $hashes["Intruder Maps/Maps/$id/scene.bin"]) {
            throw "Invalid offline repair data for $id."
        }
    }
    Push-Location -LiteralPath $stage
    try {
        Build-Program 'Play.exe'
        Add-PayloadFile (Join-Path $stage 'Play.exe') 'Play.exe'
        New-PortableBundle
        Build-Program 'Setup.exe' -Setup
    } finally { Pop-Location }

    [void][IO.Directory]::CreateDirectory($OutputDir)
    [IO.File]::Copy((Join-Path $stage 'Play.exe'), (Join-Path $CashRepo 'Play.exe'), $true)
    $outputs = [ordered]@{ 'portable.zip' = "$base.zip"; 'Setup.exe' = "$base-Setup.exe"; 'Play.exe' = 'Cash-Run-Launcher.exe' }
    [string[]]$sums = foreach ($name in $outputs.Keys) {
        $dest = Join-Path $OutputDir $outputs[$name]
        [IO.File]::Copy((Join-Path $stage $name), $dest, $true)
        (Get-PayloadHash $dest) + '  ' + $outputs[$name]
    }
    [IO.File]::WriteAllLines((Join-Path $OutputDir 'SHA256SUMS.txt'), $sums, $utf8)
    if ($SignUpdate) {
        & (Join-Path $PSScriptRoot 'Make-UpdateIndex.ps1') -OutputDir $OutputDir -Version $base.Substring('Cash-Run-Map-Pack-'.Length)
        $indexName = "$base.update"
        $sums += (Get-PayloadHash (Join-Path $OutputDir $indexName)) + '  ' + $indexName
        [IO.File]::WriteAllLines((Join-Path $OutputDir 'SHA256SUMS.txt'), $sums, $utf8)
    }
    Write-Host "Verified $($hashes.Count) portable files. Release output in $OutputDir"
    $sums
} finally {
    # Only remove the fresh private staging directory created by this run.
    $root = Get-Item -LiteralPath $stage -Force
    if ($root.Parent.FullName -eq $tempRoot -and $root.Name -eq $token -and
            $root.FullName -eq $stage -and !($root.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Remove-Item -LiteralPath $root.FullName -Recurse -Force
    }
}
