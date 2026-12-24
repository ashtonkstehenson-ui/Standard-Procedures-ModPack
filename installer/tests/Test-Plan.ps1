# Offline only. Extracts a disposable copy but never starts the game or installs the pack.
# The inputs are a signed Cash-Run-Map-Pack-X.Y.Z.update and matching portable ZIP.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDir,
    [ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+$')][string]$Version
)
$ErrorActionPreference = 'Stop'
$folder = (Get-Item -LiteralPath $OutputDir).FullName
$installer = Split-Path -Parent $PSScriptRoot
if (!$Version) {
    $indexes = @(Get-ChildItem -LiteralPath $folder -File -Filter 'Cash-Run-Map-Pack-*.update')
    if ($indexes.Count -ne 1 -or $indexes[0].Name -cnotmatch '^Cash-Run-Map-Pack-([0-9]+\.[0-9]+\.[0-9]+)\.update$') {
        throw 'Supply -Version or use a folder containing one signed update.'
    }
    $Version = $matches[1]
}
$stem = Join-Path $folder "Cash-Run-Map-Pack-$Version"
foreach ($file in "$stem.zip","$stem.update") {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing $file" }
}
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$token = 'PlanTest-' + [guid]::NewGuid().ToString('N')
$stage = Join-Path $folder $token
$runner = Join-Path $stage 'TestPlan.exe'
$null = New-Item -ItemType Directory -Path $stage
try {
    # Compile the real updater classes. The test entry point never calls Check,
    # Apply, Forward, network methods or the two launchers' Main entry point.
    $options = @('/nologo','/noconfig','/target:exe','/platform:x64','/codepage:65001',
                 '/main:TestPlan','/resource:UpdateKey.xml,update-key',"/out:$runner")
    foreach ($lib in 'System','System.Core','System.Web.Extensions','System.Windows.Forms','System.Drawing',
                     'System.IO.Compression','System.IO.Compression.FileSystem','Microsoft.CSharp') {
        $options += '/reference:' + (Join-Path $framework "$lib.dll")
    }
    Push-Location -LiteralPath $installer
    try {
        & (Join-Path $framework 'csc.exe') @options Program.cs PackUpdate.cs UpdateFeed.cs Window.cs Theme.cs tests\TestPlan.cs
        if ($LASTEXITCODE) { throw "Could not compile update tests ($LASTEXITCODE)." }
    } finally { Pop-Location }
    & $runner $stem $Version $stage
    if ($LASTEXITCODE) { throw "Offline update tests failed ($LASTEXITCODE)." }
} finally {
    $dir = Get-Item -LiteralPath $stage -Force
    if ($dir.FullName -cne $stage -or $dir.Parent.FullName -cne $folder -or $dir.Name -cne $token -or
            ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Unexpected test folder.' }
    Remove-Item -LiteralPath $dir.FullName -Recurse -Force
}
