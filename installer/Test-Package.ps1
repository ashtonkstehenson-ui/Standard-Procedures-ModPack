# Exercise the installer and portable launcher without starting the game.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDir,
    [Parameter(Mandatory)][string]$GameDir
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$OutputDir = (Get-Item -LiteralPath $OutputDir).FullName
$GameDir = (Get-Item -LiteralPath $GameDir).FullName
$title = 'Cash Run Map Pack'
$version = '1.4.2'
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
& $setup --test-root $test --game-dir $GameDir --prepare-only | Out-Host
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
foreach ($pack in $installed,$portable) {
    foreach ($file in 'team_spawns.gd','intruder_starts.gd','vip_spawns.gd','vip_spawns.tscn') {
        if (!(Test-Path -LiteralPath (Join-Path $pack "Game Modes\mod\$file") -PathType Leaf)) {
            throw "Missing $file in $pack"
        }
    }
    $manifest = Get-Content -LiteralPath (Join-Path $pack 'Intruder Maps\maps.json') -Raw | ConvertFrom-Json
    if ($manifest.version -cne '1.0.6-cr7maps142') { throw "Incorrect lobby version in $pack" }
    $maps = Join-Path $pack 'Intruder Maps\Maps'
    if (@(Get-ChildItem -File -Recurse -LiteralPath $maps).Count -ne 363) { throw "Incorrect map asset count in $pack" }
    $vents = @{mountainside=14; riverside=8; cliffside=4; headquarters=6; tutorial=1; cleanlevel3=0}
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
        'config/name="Standard Procedures - Cash Run Map Pack"',
        '[input_devices]',
        'compatibility/windows/disable_raw_event_bulk_processing=true',
        '[autoload]',
        ('BankRaid="*' + $root + '/Sperm Bank/mod/register.gd"'),
        ('CashRun="*' + $root + '/Cash Run/mod/register.gd"'),
        ('MapPack="*' + $root + '/Intruder Maps/mod/register.gd"'),
        ('GameModes="*' + $root + '/Game Modes/mod/register.gd"')
    ) -join [Environment]::NewLine
    foreach ($pass in 1,2) {
        # Setup already prepared its copy once. Check it before running Play.exe.
        if ($pack -eq $portable -or $pass -eq 2) {
            & (Join-Path $pack 'Play Cash Run.cmd') --prepare-only --game-dir $GameDir
            if ($LASTEXITCODE) { throw "Preparation $pass failed in $pack" }
        }
        if ([IO.File]::ReadAllText($config) -cne ($expected + [Environment]::NewLine)) {
            throw "Unexpected profile, mouse workaround or autoload order after preparation $pass in $pack"
        }
    }
    foreach ($name in 'Standard_Procedures.exe','Standard_Procedures.pck','steam_api64.dll',
            'libdd3d.windows.template_release.x86_64.dll','libgodotsteam.windows.template_release.x86_64.dll') {
        $source = (Get-FileHash -LiteralPath (Join-Path $GameDir $name)).Hash
        $copy = (Get-FileHash -LiteralPath (Join-Path $pack "Game\$name")).Hash
        if ($source -ne $copy) { throw "Game copy differs at $name" }
    }
}

# Change only the disposable portable copy. Restore it for offline tests.
$siteFile = Join-Path $portable 'Game Modes\mod\sites.gd'
$original = [IO.File]::ReadAllBytes($siteFile)
try {
    [IO.File]::AppendAllText($siteFile, '# verification test')
    $log = Join-Path $test 'rejection.txt'
    $argsList = '--prepare-only --game-dir "' + $GameDir + '"'
    $process = Start-Process -FilePath (Join-Path $portable 'Play.exe') -ArgumentList $argsList -RedirectStandardError $log -Wait -PassThru -WindowStyle Hidden
    if ($process.ExitCode -ne 1 -or !(Select-String -LiteralPath $log -SimpleMatch 'Missing or changed Game Modes/mod/sites.gd.')) {
        throw "Unexpected result for a changed site list. Check $log"
    }
} finally {
    [IO.File]::WriteAllBytes($siteFile,$original)
}
Write-Host 'Passed setup, shortcut, both launchers, isolated copies, mouse setting on repeat preparation, autoload order and changed-file rejection.'
