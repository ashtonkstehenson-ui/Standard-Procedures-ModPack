# For a trusted GitHub source archive of this commit or git archive HEAD.
# Run with Steam installed. All writes are under a new temporary test folder.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Archive, [switch]$DamageTests)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$test = Join-Path ([IO.Path]::GetTempPath()) ('SP Source ' + [guid]::NewGuid().ToString('N'))
$extract = Join-Path $test "New player's Downloads"
$repo = Split-Path -Parent $PSScriptRoot
$expected = Get-Content -Raw -LiteralPath "$PSScriptRoot/scenes/sha256.json" | ConvertFrom-Json
[IO.Compression.ZipFile]::ExtractToDirectory((Get-Item -LiteralPath $Archive).FullName,$extract)
$folders = @(Get-ChildItem -Directory -LiteralPath $extract)
if ($folders.Count -ne 1) { throw 'Expected one source root' }
$pack = $folders[0].FullName
$exe = Join-Path $pack 'Play.exe'
if ((Get-FileHash -LiteralPath $exe).Hash -ne (Get-FileHash -LiteralPath "$repo/Play.exe").Hash) {
    throw 'Source launcher is from another build'
}
$ids = 'gas','house','saloon','tower'
function Assert-Scenes {
    foreach ($id in $ids) {
        $path = Join-Path $pack "Intruder Maps/Maps/$id/scene.bin"
        if ((Get-FileHash -LiteralPath $path).Hash -cne $expected.$id) { throw "Wrong restored scene $id" }
    }
}
function Invoke-SourceCheck([string]$label, [int]$exitCode, [int]$restores, [string]$expectedError = '') {
    $log = Join-Path $test "$label.log"
    $err = Join-Path $test "$label.err"
    $p = Start-Process -FilePath $exe -WorkingDirectory $pack -WindowStyle Hidden -Wait -PassThru -ArgumentList '--prepare-only' -RedirectStandardOutput $log -RedirectStandardError $err
    if ($p.ExitCode -ne $exitCode -or @(Select-String -LiteralPath $log -Pattern '^Restoring ').Count -ne $restores -or
            ($expectedError -and !(Select-String -LiteralPath $err -SimpleMatch $expectedError))) {
        throw "Unexpected $label result. See $log and $err. $(Get-Content -LiteralPath $err)"
    }
    if ($exitCode -eq 0) { Assert-Scenes }
    Write-Host "PASS $label exit $exitCode restored $restores"
}
Write-Host "Source test folder $test"
foreach ($id in $ids) {
    if ((Test-Path -LiteralPath "$pack/Intruder Maps/Maps/$id/scene.bin") -or
        !(Test-Path -LiteralPath "$pack/installer/scenes/$id.bin.gz")) { throw "Expected only the compressed $id scene" }
}
$envBackup = @{}
try {
    foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP') {
        $envBackup[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
        $folder = Join-Path $test $key
        [void][IO.Directory]::CreateDirectory($folder)
        [Environment]::SetEnvironmentVariable($key,$folder,'Process')
    }
    Invoke-SourceCheck FirstLaunch 0 4
    $map = Join-Path $pack 'Intruder Maps/Maps/gas'
    $gas = Join-Path $map 'scene.bin'
    $originalTime = (Get-Item -LiteralPath $gas).LastWriteTimeUtc
    Invoke-SourceCheck Reuse 0 0
    if ((Get-Item -LiteralPath $gas).LastWriteTimeUtc -ne $originalTime) { throw 'A valid scene was rewritten' }
    if ($DamageTests) {
        # Simulate an interrupted extraction, then a damaged recovery file.
        [IO.File]::WriteAllText($gas,'incomplete local scene')
        $damaged = (Get-FileHash -LiteralPath $gas).Hash
        $gz = Join-Path $pack 'installer/scenes/gas.bin.gz'
        $backup = Join-Path $test 'saved.bin.gz'
        [IO.File]::Copy($gz,$backup)
        try {
            [IO.File]::AppendAllText($gz,'broken')
            Invoke-SourceCheck BadRecovery 1 0 'installer/scenes/gas.bin.gz'
            if ((Get-FileHash -LiteralPath $gas).Hash -ne $damaged) { throw 'Changed file lost before successful repair' }
        } finally { [IO.File]::Copy($backup,$gz,$true) }
        Invoke-SourceCheck RepairChanged 0 1
        $saved = @(Get-ChildItem -LiteralPath $map -Filter 'scene.bin.*.bak')
        if ($saved.Count -ne 1 -or (Get-FileHash -LiteralPath $saved[0].FullName).Hash -ne $damaged) { throw 'Original was not preserved' }
        if (Get-ChildItem -LiteralPath $map -Filter '.restore-*.tmp') { throw 'Leaked staging file' }
    }
    Write-Host "PASS Play.exe from extracted archive $pack"
} finally {
    foreach ($key in $envBackup.Keys) { [Environment]::SetEnvironmentVariable($key,$envBackup[$key],'Process') }
}
