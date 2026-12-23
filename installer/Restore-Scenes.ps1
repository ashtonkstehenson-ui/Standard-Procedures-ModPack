# These four uncompressed scene files exceed GitHub's per-file limit.
# The installer and portable package always contain the original complete files.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$maps = Join-Path $PSScriptRoot '..\Intruder Maps\Maps'
$scenes = Join-Path $PSScriptRoot 'scenes'
$hashes = Get-Content -LiteralPath (Join-Path $scenes 'sha256.json') -Raw | ConvertFrom-Json
foreach ($id in 'gas','house','saloon','tower') {
    $dir = Join-Path $maps $id
    $target = Join-Path $dir 'scene.bin'
    $hash = $hashes.$id
    if ($hash -notmatch '^[a-fA-F0-9]{64}$') { throw "Missing scene checksum for $id" }
    if (Test-Path -LiteralPath $target) {
        if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $hash) {
            throw "Unexpected contents in $target. Back up local edits before restoring."
        }
        continue
    }
    $temp = Join-Path $dir ([IO.Path]::GetRandomFileName())
    $file = [IO.File]::OpenRead((Join-Path $scenes "$id.bin.gz"))
    try {
        $gzip = [IO.Compression.GZipStream]::new($file,[IO.Compression.CompressionMode]::Decompress)
        try {
            $output = [IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write)
            try { $gzip.CopyTo($output) } finally { $output.Dispose() }
        } finally { $gzip.Dispose() }
        if ((Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash -ne $hash) {
            throw "Scene checksum mismatch for $id"
        }
        [IO.File]::Move($temp,$target)
        Write-Host "Restored and verified $id"
    } finally {
        $file.Dispose()
        if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
    }
}
