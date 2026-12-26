# Both first runs invoke the local headless wardrobe builder. No interactive game starts.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDir,
    [Parameter(Mandatory)][string]$GameDir,
    [switch]$AutoDetect
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$OutputDir = (Get-Item -LiteralPath $OutputDir).FullName
$GameDir = (Get-Item -LiteralPath $GameDir).FullName
$originalPack = '5B502A374C48D76CCC5DEA01EA95563EF97E12602E9D4F0D2C01AA4BF6E0A2B3'
$patchedPack = 'DE33E44DF9B9F4ABC2BEE93E3AF610359467D232711A43F84079CC83DB2D2B4E'
$sourcePck = Join-Path $GameDir 'Standard_Procedures.pck'
if ((Get-FileHash -LiteralPath $sourcePck).Hash -ne $originalPack) { throw 'Wrong source game pack.' }
$title = 'Cash Run Map Pack'
$version = '1.14.2'
$base = "Cash-Run-Map-Pack-$version"
$hashes = Get-Content -LiteralPath (Join-Path $OutputDir 'SHA256SUMS.txt')
foreach ($name in "$base-Setup.exe","$base.zip") {
    $hash = (Get-FileHash -LiteralPath (Join-Path $OutputDir $name) -Algorithm SHA256).Hash
    if ("$hash  $name" -notin $hashes) { throw "Release digest mismatch for $name" }
}
$test = Join-Path ([IO.Path]::GetTempPath()) ('SP Verify ' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $test)
Write-Host "Test copies and shortcut in $test"
$setup = Join-Path $OutputDir "$base-Setup.exe"
$gameOptions = @()
if (!$AutoDetect) { $gameOptions = @('--game-dir',$GameDir) }
& $setup --test-root $test @gameOptions --prepare-only | Out-Host
if ($LASTEXITCODE) { throw 'Setup failed' }
$installed = Join-Path $test "Local\Standard Procedures Mods\$title\$version"
$link = Join-Path $test "Desktop\$title $version.lnk"
if (!(Test-Path -LiteralPath $link) -or
    (New-Object -ComObject WScript.Shell).CreateShortcut($link).TargetPath -ne (Join-Path $installed 'Play Cash Run.cmd')) {
    throw 'Unexpected desktop shortcut'
}
$zip = Join-Path $OutputDir "$base.zip"
$extract = Join-Path $test 'Portable'
[IO.Compression.ZipFile]::ExtractToDirectory($zip, $extract)
$portable = Join-Path $extract $title
$fieldKitFiles = @('README.md')
foreach ($scriptName in 'ammo','attachments','catalog','crossbow','desk','fitting','guns','handling','goggles','night','loadouts','register','shop','sidearms','sounds','resupply','startup') {
    $fieldKitFiles += "Armory/$scriptName.gd"
}
foreach ($model in 'argus','atlas','bison','cobalt','hush','jackal','kestrel','lynx','pike','rook','sable','swift','talon','warden','regent','vector','falcon','claw') {
    $fieldKitFiles += "Armory/icons/$model.png"
    if ($model -notin 'cobalt','talon') { $fieldKitFiles += "Armory/icons/magazine_fk_$model.png" }
    if ($model -notin 'cobalt','talon') { $fieldKitFiles += "Armory/reports/$model.wav" }
}
foreach ($voice in 'aks','mp','kestrel','lynx','swift') {
    $fieldKitFiles += "Armory/reports/$($voice)_can.wav"
}
$gearIcons = @('dot','prism','laser','vertical','angled','wrap','pad','cheek','well','brake','can','nvg','light')
foreach ($gear in $gearIcons) {
    $fieldKitFiles += "Armory/icons/$gear.png"
}
$fieldKitHashes = @{}
$ruleFiles = @('Intruder Maps/mod/recovery.gd','Game Modes/mod/round_gear.gd','Game Modes/mod/setup_weapons.gd','images/Field-Kit-Ammo.png','Game Modes/mod/rules_menu.gd','Game Modes/mod/match_rules.gd',
    'Game Modes/mod/spawn_spacing.gd','Game Modes/mod/spread_starts.gd',
    'Game Modes/mod/arena_spawns.gd','Game Modes/mod/arena_spawns.tscn',
    'Game Modes/mod/rule_spawner.gd','Game Modes/mod/freeplay.gd','images/Match-Rules.png')
$ruleHashes = @{}
foreach ($pack in $installed,$portable) {
    $locations = Join-Path $pack 'File locations.cmd'
    if (![IO.File]::Exists($locations) -or [IO.File]::ReadAllText($locations) -notmatch 'Play\.exe"?\s+--files\b') {
        throw "Missing or incorrect File locations.cmd in $pack"
    }
    foreach ($file in 'team_spawns.gd','intruder_starts.gd','vip_spawns.gd',
        'spawn_spacing.gd','spread_starts.gd','arena_spawns.gd','arena_spawns.tscn',
        'undercover_spawns.gd','undercover_spawns.tscn','hostage_spawns.gd','hostage_spawns.tscn',
        'tdm_spawns.gd','tdm_spawns.tscn','freeplay_spawns.gd','freeplay_spawns.tscn','vip_spawns.tscn') {
        if (!(Test-Path -LiteralPath (Join-Path $pack "Game Modes\mod\$file") -PathType Leaf)) {
            throw "Missing $file in $pack"
        }
    }
    foreach ($name in $ruleFiles) {
        $item = Get-Item -LiteralPath (Join-Path $pack $name)
        if ($item.PSIsContainer -or $item.Length -eq 0) { throw "Missing or empty match rules file $name in $pack" }
        $digest = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
        if ($pack -eq $installed) { $ruleHashes.Add($name, $digest) }
        elseif ($digest -ne $ruleHashes[$name]) { throw "Match rules package mismatch at $name" }
    }
    $fieldKit = Join-Path $pack 'Field Kit'
    $entries = @(Get-ChildItem -LiteralPath $fieldKit -File -Recurse -Force)
    if ($entries.Count -ne $fieldKitFiles.Count) { throw "Expected exactly $($fieldKitFiles.Count) Field Kit files in $pack" }
    foreach ($entry in $entries) {
        $name = $entry.FullName.Substring($fieldKit.Length+1).Replace('\','/')
        if ($name -cnotin $fieldKitFiles -or $entry.Length -eq 0) { throw "Unexpected or empty Field Kit file $name" }
        $digest = (Get-FileHash -LiteralPath $entry.FullName -Algorithm SHA256).Hash
        if ($pack -eq $installed) { $fieldKitHashes.Add($name, $digest) }
        elseif ($digest -ne $fieldKitHashes[$name]) { throw "Field Kit package mismatch at $name" }
    }
    $wardrobe = Join-Path $pack 'Double Stitch'
    foreach ($name in 'README.md','tools/prepare.gd','mod/wardrobe.gd','mod/collection.gd','mod/picker.gd',
            'mod/novelty.gd','mod/mascots.gd','mod/millinery.gd','mod/incognito.gd','mod/headgear.gd','mod/spinner.gd',
            'mod/lollipop.gd','mod/lollipop.tscn','mod/candy_icon.gd','mod/sweets.gd','mod/fabric/colors.json') {
        if (!(Test-Path -LiteralPath (Join-Path $wardrobe $name) -PathType Leaf)) { throw "Missing $name in $wardrobe" }
    }
    $swatches = Get-Content -LiteralPath (Join-Path $wardrobe 'mod/fabric/colors.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($swatch in $swatches.PSObject.Properties) {
        if (!(Test-Path -LiteralPath (Join-Path $wardrobe "mod/fabric/$($swatch.Name).png") -PathType Leaf)) {
            throw "Missing fabric $($swatch.Name) in $wardrobe"
        }
    }
    foreach ($entry in (Get-ChildItem -LiteralPath $wardrobe -File -Recurse -Force)) {
        $relative = $entry.FullName.Substring($wardrobe.Length+1).Replace('\','/')
        if ($relative -notin 'README.md','tools/prepare.gd' -and !$relative.StartsWith('mod/')) {
            throw "Unexpected standalone file $relative"
        }
    }
    $manifest = Get-Content -LiteralPath (Join-Path $pack 'Intruder Maps\maps.json') -Raw | ConvertFrom-Json
    if ($manifest.version -cne '1.0.8-cr13maps1142') { throw "Incorrect lobby version in $pack" }
    $maps = Join-Path $pack 'Intruder Maps\Maps'
    if (@(Get-ChildItem -File -Recurse -LiteralPath $maps).Count -ne 1499) { throw "Incorrect map asset count in $pack" }
    $vents = @{mountainside=14; riverside=8; cliffside=4; headquarters=6; tutorial=1; cleanlevel3=0; tower=10; house=3; gas=12; professional=6; trainheist=0; saloon=4}
    foreach ($id in $vents.Keys) {
        $scene = Get-Content -LiteralPath (Join-Path $maps "$id\scene.json") -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($scene.vent_ducts.Count -ne $vents[$id]) { throw "Incorrect vent routes for $id in $pack" }
    }
    $config = Join-Path $pack 'Game\override.cfg'
    $root = $pack.Replace('\','/')
    $expected = @(
        "; $title $version",
        '[application]',
        'run/flush_stdout_on_print=true',
        'config/name="Standard Procedures - Cash Run Map Pack 1.13 Workshop"',
        '[input_devices]',
        'compatibility/windows/disable_raw_event_bulk_processing=true',
        '[autoload]',
        ('BankRaid="*' + $root + '/Sperm Bank/mod/register.gd"'),
        ('CashRun="*' + $root + '/Cash Run/mod/register.gd"'),
        ('MapPack="*' + $root + '/Intruder Maps/mod/register.gd"'),
        ('GameModes="*' + $root + '/Game Modes/mod/register.gd"'),
        ('DoubleStitch="*' + $root + '/Double Stitch/mod/wardrobe.gd"'),
        ('FieldKit="*' + $root + '/Field Kit/Armory/register.gd"')
    ) -join [Environment]::NewLine
    foreach ($pass in 1,2) {
        # Setup already prepared its copy once. Check it before running Play.exe.
        if ($pack -eq $portable -or $pass -eq 2) {
            & (Join-Path $pack 'Play Cash Run.cmd') --prepare-only @gameOptions
            if ($LASTEXITCODE) { throw "Preparation $pass failed in $pack" }
        }
        if ([IO.File]::ReadAllText($config) -cne ($expected + [Environment]::NewLine)) {
            throw "Unexpected profile, mouse workaround or autoload order after preparation $pass in $pack"
        }
        $copyPck = Join-Path $pack 'Game\Standard_Procedures.pck'
        if ((Get-FileHash -LiteralPath $copyPck).Hash -ne $patchedPack) { throw "Wrong prepared pack in $pack" }
        $stamp = (Get-Item -LiteralPath $copyPck).LastWriteTimeUtc
        if ($pass -eq 1) { $firstStamp = $stamp }
        elseif ($stamp -ne $firstStamp) { throw "Repeated preparation rebuilt $copyPck" }
        if ((Test-Path -LiteralPath (Join-Path $pack 'SPDoubleStitch')) -or
                @(Get-ChildItem -LiteralPath (Join-Path $pack 'Game') -Force).Count -ne 6) {
            throw "Unexpected staging files in $pack"
        }
    }
    foreach ($name in 'Standard_Procedures.exe','steam_api64.dll',
            'libdd3d.windows.template_release.x86_64.dll','libgodotsteam.windows.template_release.x86_64.dll') {
        $source = (Get-FileHash -LiteralPath (Join-Path $GameDir $name)).Hash
        $copy = (Get-FileHash -LiteralPath (Join-Path $pack "Game\$name")).Hash
        if ($source -ne $copy) { throw "Game copy differs at $name" }
    }
}

# Append to the disposable portable copy only. Restore each file even on failure.
function Test-PackageRejection([string]$Relative, [string]$Expected) {
    $target = Join-Path $portable $Relative
    $length = (Get-Item -LiteralPath $target).Length
    $digest = (Get-FileHash -LiteralPath $target).Hash
    $log = Join-Path $test ('rejection-' + [IO.Path]::GetFileName($Relative) + '.txt')
    try {
        [IO.File]::AppendAllText($target, '# verification test')
        $argsList = '--prepare-only --game-dir "' + $GameDir + '"'
        $process = Start-Process -FilePath (Join-Path $portable 'Play.exe') -ArgumentList $argsList -RedirectStandardError $log -Wait -PassThru -WindowStyle Hidden
        if ($process.ExitCode -ne 1 -or !(Select-String -LiteralPath $log -SimpleMatch $Expected)) {
            throw "Expected rejection for $Relative. Check $log"
        }
    } finally {
        $stream = [IO.File]::Open($target,[IO.FileMode]::Open,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try { $stream.SetLength($length) } finally { $stream.Dispose() }
        if ((Get-FileHash -LiteralPath $target).Hash -ne $digest) { throw "Failed to restore $Relative" }
    }
}
$rejectionFiles = @('Game Modes/mod/sites.gd','Double Stitch/tools/prepare.gd','Double Stitch/mod/wardrobe.gd','Double Stitch/mod/incognito.gd',
    'Field Kit/Armory/register.gd','Field Kit/Armory/icons/rook.png','Field Kit/Armory/handling.gd','Field Kit/Armory/night.gd','Field Kit/Armory/goggles.gd','Field Kit/Armory/icons/regent.png',
    'Field Kit/Armory/ammo.gd','Field Kit/Armory/sounds.gd','Field Kit/Armory/reports/rook.wav','Field Kit/Armory/resupply.gd','Field Kit/Armory/startup.gd','Field Kit/Armory/crossbow.gd',
    'Field Kit/Armory/icons/claw.png','Field Kit/Armory/icons/magazine_fk_claw.png')
foreach ($gear in $gearIcons) { $rejectionFiles += "Field Kit/Armory/icons/$gear.png" }
foreach ($name in ($rejectionFiles + $ruleFiles)) {
    Test-PackageRejection $name "Missing or changed $name."
}
Test-PackageRejection 'Game/Standard_Procedures.pck' 'Missing or changed private copy of Standard_Procedures.pck.'
if ((Get-FileHash -LiteralPath $sourcePck).Hash -ne $originalPack) { throw 'Source game pack changed.' }
Write-Host 'Passed both launchers, shortcut, private wardrobe build and reuse, Field Kit manifest, match rules, Freeplay, mouse setting, autoload order and changed-file rejection.'
