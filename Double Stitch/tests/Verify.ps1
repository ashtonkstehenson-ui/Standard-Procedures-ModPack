[CmdletBinding()]
param(
    [Parameter(Position=0)] [ValidatePattern('^[a-zA-Z0-9_]+$')] [string] $Test = 'catalog',
    [ValidatePattern('^[a-zA-Z0-9_ .-]*$')] [string] $Extra = '',
    [switch] $Render,
    [switch] $Vanilla,
    [ValidatePattern('^[1-9][0-9]{2,4}x[1-9][0-9]{2,4}$')] [string] $Resolution = '1600x900',
    [ValidateRange(1,120000)] [int] $Frames = 6000,
    [ValidateRange(10,3600)] [int] $TimeoutSeconds = 140,
    [string] $GameDir
)
# Source tree only. No test autoload is ever added to the player's cache.
$ErrorActionPreference = 'Stop'
Import-Module "$PSHOME\Modules\Microsoft.PowerShell.Utility"
$root = Split-Path -Parent $PSScriptRoot
$testFile = Join-Path $PSScriptRoot "$Test.gd"
$profileName = 'SP Double Stitch Lab'
if ($Test -eq 'linked') { $profileName += ' Linked' }
if ($Test -in 'hits','projectile') { $profileName += ' Hits' }
$profileDir = Join-Path ([Environment]::GetFolderPath('ApplicationData')) "Godot\app_userdata\$profileName"
$cache = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'SPDoubleStitch\Game-27664263'
$projectLab = Join-Path $root 'Lab'
$lab = Join-Path $projectLab 'Verify-27664263'
$marker = '; Double Stitch offline verifier 1'
$utf8 = [Text.UTF8Encoding]::new($false)
$Extra = $Extra.Trim()
$visual = $Render -or $Test -in 'fit','look','preview'
if ($Test -in 'fit','preview') {
    if (!$PSBoundParameters.ContainsKey('TimeoutSeconds')) { $TimeoutSeconds = 360 }
    if (!$PSBoundParameters.ContainsKey('Frames')) { $Frames = 18000 }
}
if ($Test -in 'round','grid' -and ($visual -or $Extra -notmatch '^[12]( |$)')) {
    throw "Run $Test headless with -Extra 1 or -Extra 2 after catalog."
}
if ($Test -in 'round','grid' -and ![IO.File]::Exists((Join-Path $profileDir 'preferences.save'))) {
    throw 'Run catalog first to create an outfit in the dedicated test profile.'
}
if ($Test -in 'linked','hits','projectile','grid' -and $Vanilla) {
    throw "$Test requires the Double Stitch autoload."
}
if ($Test -eq 'linked') {
    if ($Extra -cnotin '','reload') { throw 'Run linked first and linked -Extra reload second.' }
    if ($Extra -eq 'reload' -and ![IO.File]::Exists((Join-Path $profileDir 'preferences.save'))) {
        throw 'Run linked without -Extra first to save the independent trouser colors.'
    }
}
if ($Test -eq 'hits' -and $Extra -notmatch '^[12]$') {
    throw 'Run hits with -Extra 1 or -Extra 2.'
}
if ($Test -eq 'projectile' -and ($visual -or $Extra -notmatch '^[12]( +[0-9]+)?$')) {
    throw 'Run projectile headless with -Extra 1 or -Extra 2 and an optional zero-based tall accessory index.'
}
if ($Test -eq 'fit' -and $Extra) {
    $tokens = $Extra -split ' +'
    if ($Extra -cnotmatch '(^| )[01]( |$)' -or ($tokens -cnotmatch '^(0|1|head|body|spin|incognito)$') -or
        ('head' -in $tokens -and 'body' -in $tokens) -or
        ('spin' -in $tokens -and ('0' -notin $tokens -or 'incognito' -in $tokens))) {
        throw 'Fit accepts 0 or 1 with optional head or body, plus incognito for either team or spin for team 0.'
    }
}
if ($root -match '\\steamapps\\common\\' -or [IO.File]::Exists((Join-Path $root 'Standard_Procedures.pck'))) {
    throw 'Extract this source package outside the Steam game before running tests.'
}

function Assert-VerifierPath([string] $Path, [switch] $Directory) {
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.PSIsContainer -ne $Directory.IsPresent -or $item.LinkType -or
        ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Unsafe path or unexpected object at $Path"
    }
}

function Initialize-VerifierDirectory([string] $Path) {
    if (!(Test-Path -LiteralPath $Path)) { $null = [IO.Directory]::CreateDirectory($Path) }
    Assert-VerifierPath $Path -Directory
}

function Initialize-VerifierLab {
    Assert-VerifierPath $testFile
    $launcher = Join-Path $root 'Launch.ps1'
    Assert-VerifierPath $launcher
    $options = @('-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',$launcher,'-PrepareOnly')
    if ($GameDir) { $options += @('-GameDir', $GameDir) }
    & powershell.exe @options
    if ($LASTEXITCODE -ne 0) { throw "Launch.ps1 -PrepareOnly failed with code $LASTEXITCODE." }
    Assert-VerifierPath $cache -Directory
    Initialize-VerifierDirectory $projectLab
    $cfg = Join-Path $lab 'override.cfg'
    if (Test-Path -LiteralPath $lab) {
        Assert-VerifierPath $lab -Directory
        Assert-VerifierPath $cfg
        if ((Get-Content -LiteralPath $cfg -TotalCount 1) -ne $marker) {
            throw "Unexpected test folder at $lab"
        }
    } else {
        Initialize-VerifierDirectory $lab
        [IO.File]::WriteAllLines($cfg, [string[]]@($marker), $utf8)
    }
    foreach ($path in 'fit','capture','logs') {
        Initialize-VerifierDirectory (Join-Path $lab $path)
    }
    $copies = @{
        'Standard_Procedures.exe' = 'test.exe'
        'Standard_Procedures.pck' = 'test.pck'
        'libdd3d.windows.template_release.x86_64.dll' = 'libdd3d.windows.template_release.x86_64.dll'
        'libgodotsteam.windows.template_release.x86_64.dll' = 'libgodotsteam.windows.template_release.x86_64.dll'
        'steam_api64.dll' = 'steam_api64.dll'
    }
    # A prior test can leave logs and captures. Do not follow links or load
    # additional libraries from unrelated directories.
    foreach ($entry in Get-ChildItem -LiteralPath $lab -Force) {
        if ($entry.PSIsContainer -and $entry.Name -in 'fit','capture','logs') { continue }
        Assert-VerifierPath $entry.FullName
        if ($entry.Name -notin $copies.Values -and $entry.Name -ne 'override.cfg' -and $entry.Extension -notin '.png','.jpg','.log') {
            throw "Unexpected file in the test directory. $($entry.FullName)"
        }
    }
    foreach ($path in 'fit','capture') {
        foreach ($entry in Get-ChildItem -LiteralPath (Join-Path $lab $path) -Force) {
            Assert-VerifierPath $entry.FullName
        }
    }
    foreach ($name in $copies.Keys) {
        $from = Join-Path $cache $name
        $to = Join-Path $lab $copies[$name]
        Assert-VerifierPath $from
        if (!(Test-Path -LiteralPath $to)) { [IO.File]::Copy($from, $to, $false) }
        Assert-VerifierPath $to
        if ((Get-FileHash -LiteralPath $from).Hash -ne (Get-FileHash -LiteralPath $to).Hash) {
            throw "Unexpected lab file $to. Move the lab aside and retry."
        }
    }
    $config = @($marker,'[application]','run/flush_stdout_on_print=true',('config/name="' + $profileName + '"'),'[autoload]')
    if (!$Vanilla) {
        $config += 'DoubleStitch="*' + $root.Replace('\','/') + '/mod/wardrobe.gd"'
        $config += 'StitchPreviews="*' + $root.Replace('\','/') + '/tools/standalone.gd"'
    }
    $config += 'DSCheck="*' + $testFile.Replace('\','/') + '"'
    [IO.File]::WriteAllLines($cfg,[string[]]$config,$utf8)
}

function Test-VerifierLog([string] $LogPath) {
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    $lines | Where-Object { $_ -match '^(\[Double Stitch\]|TEST |PROJECTILE |READ |PROFILE |SCRIPT ERROR)' } | Write-Host
    $known = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line -match '^(SCRIPT ERROR|TEST (?:(?:ROUND|LINKED|HITS) )?FAIL\b|PROJECTILE FAIL\b)') { throw $line }
        if ($line -notmatch '^ERROR:') { continue }
        # The dummy rendering backend emits these diagnostics in stock tests too.
        # Match both message and source so other material errors remain fatal.
        if (!$visual -and $i + 1 -lt $lines.Count) {
            $next = $lines[$i + 1]
            if (($line -eq 'ERROR: Parameter "material" is null.' -and $next -match 'servers/rendering/dummy/storage/material_storage.cpp') -or
                ($line -like 'ERROR: Condition "!actions.custom_samplers*' -and $next -match 'servers/rendering/shader_compiler.cpp')) {
                $known++
                continue
            }
        }
        throw $line
    }
    if ($known) { Write-Warning "Observed $known known headless renderer diagnostics. Full messages remain in the log." }
    $ok = switch ($Test) {
        'catalog' { '^TEST TOTAL items=180 additions=127 outfits=\d+ dye_channels=\d+ failures=0$' }
        'grid' { '^TEST GRID PASS$' }
        'round' { '^TEST ROUND PASS team=' + $Extra.Substring(0,1) + '\b' }
        'linked' { if ($Extra) { '^TEST LINKED reload errors=0$' } else { '^TEST LINKED save errors=0$' } }
        'hits' { if ($Extra -eq '1') { '^TEST HITS PASS team=1 accessories=14\b' } else { '^TEST HITS PASS team=2 accessories=31\b' } }
        'projectile' { '^PROJECTILE PASS team=' + $Extra.Substring(0,1) + '\b' }
        'fit' { '^TEST FIT PASS$' }
        'look' { '^TEST done$' }
        'preview' { '^TEST clip 768$' }
        default { '^TEST .*\b(PASS|COMPLETE)\b' }
    }
    if (!($lines -match $ok)) { throw "Missing completion marker for $Test. Check the frame limit and full log." }
}

$lock = [Threading.Mutex]::new($false, 'Local\SPDoubleStitchVerifier27664263')
$acquired = $false
try {
    try { $acquired = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired = $true }
    if (!$acquired) { throw 'Another Double Stitch verification is running.' }
    Initialize-VerifierLab
    $run = "$Test-$([guid]::NewGuid().ToString('N'))"
    $log = Join-Path $lab "logs\$run.log"
    $display = if ($visual) { "--windowed --resolution $Resolution --position 40,40 --disable-vsync" } else { '--headless' }
    $arguments = "$display --audio-driver Dummy --fixed-fps 60 --quit-after $Frames --log-file logs/$run.log -- $Extra"
    Write-Host "Test profile $profileDir"
    Write-Host "Log $log"
    $start = [DateTime]::UtcNow
    $child = Start-Process -FilePath (Join-Path $lab 'test.exe') -WorkingDirectory $lab -WindowStyle Hidden -PassThru `
        -ArgumentList $arguments -RedirectStandardError "$lab\logs\$run.stderr.log" -RedirectStandardOutput "$lab\logs\$run.stdout.log"
    # Windows PowerShell 5.1 can discard the process handle after waiting.
    # Keep it open until ExitCode has been read.
    $null = $child.Handle
    if (!$child.WaitForExit($TimeoutSeconds * 1000)) {
        $child.Kill()
        $child.WaitForExit()
        throw "Timed out after $TimeoutSeconds seconds. See $log"
    }
    $child.WaitForExit()
    Write-Host "Game process exit $($child.ExitCode)"
    Test-VerifierLog $log
    if ($child.ExitCode -ne 0) { throw "Test completed but the game process exited with $($child.ExitCode)." }
    if ($Test -eq 'catalog') {
        foreach ($name in 'catalog.txt','preferences.save') {
            $saved = Get-Item -LiteralPath (Join-Path $profileDir $name)
            if (!$saved.Length -or $saved.LastWriteTimeUtc -lt $start) { throw "No fresh test profile output for $name." }
        }
    }
    if ($Test -in 'fit','preview','look') {
        $folder = switch ($Test) { 'fit' { Join-Path $lab 'fit' } 'preview' { Join-Path $lab 'capture' } default { $lab } }
        $fresh = @(Get-ChildItem -LiteralPath $folder -File | Where-Object {
            $_.Extension -in '.png','.jpg' -and $_.Length -gt 0 -and $_.LastWriteTimeUtc -ge $start
        })
        $expected = switch ($Test) {
            'look' { 64 }  # One view per original release top plus two UI shots
            'preview' { 768 }  # Eight 48-frame shots per faction
            'fit' {
                $tokens = $Extra -split ' +'
                $total = 0
                foreach ($team in '0','1') {
                    if ($Extra -and $team -notin $tokens) { continue }
                    if ('spin' -in $tokens -and $team -eq '1') { continue }
                    # Four body angles and a weapon pose per outfit. Headwear
                    # close-ups have four angles each, including stock pieces.
                    $single = 'spin' -in $tokens -or 'incognito' -in $tokens
                    $bodies = if ($single) { 1 } elseif ($team -eq '0') { 59 } else { 43 }
                    $hats = if ($single) { 1 } elseif ($team -eq '0') { 14 } else { 31 }
                    if ('head' -notin $tokens) { $total += $bodies * 5 }
                    if ('body' -notin $tokens) { $total += $hats * 4 }
                }
                $total
            }
        }
        if (!$fresh.Count -or $fresh.Count -ne $expected) {
            throw "Unexpected capture count in $folder. Expected $expected and got $($fresh.Count)."
        }
        Write-Host "Captured $($fresh.Count) images in $folder"
    }
    Write-Host "Verified $Test $Extra"
} finally {
    if ($acquired) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
