# Windows PowerShell 5.1 or PowerShell 7 on Windows. No signing key belongs in the repo.
# Run -InitializeKey once, before building the first update-enabled launcher.
# Sign releases under the same Windows user on the original signing computer.
[CmdletBinding(DefaultParameterSetName='Sign')]
param(
    [Parameter(Mandatory,ParameterSetName='Initialize')][switch]$InitializeKey,
    [Parameter(Mandatory,ParameterSetName='Sign')][string]$OutputDir,
    [Parameter(Mandatory,ParameterSetName='Sign')]
    [ValidatePattern('^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$')][string]$Version
)
$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false,$true)
$publicFile = Join-Path $PSScriptRoot 'UpdateKey.xml'
$container = 'StandardProceduresModPack.Update.v1'

function Open-UpdateKey {
    # PROV_RSA_AES, named current-user key. Normal builds may never create a key.
    $options = [Security.Cryptography.CspParameters]::new(24)
    $options.KeyContainerName = $container
    $options.KeyNumber = [int][Security.Cryptography.KeyNumber]::Signature
    $options.Flags = [Security.Cryptography.CspProviderFlags]::NoPrompt
    if ($InitializeKey) {
        if (Test-Path -LiteralPath $publicFile) {
            throw 'UpdateKey.xml already exists. Never replace the trust anchor of installed launchers.'
        }
        $options.Flags = $options.Flags -bor [Security.Cryptography.CspProviderFlags]::UseNonExportableKey
    } else {
        if (!(Test-Path -LiteralPath $publicFile -PathType Leaf)) { throw 'Missing public UpdateKey.xml.' }
        $options.Flags = $options.Flags -bor [Security.Cryptography.CspProviderFlags]::UseExistingKey
    }
    try {
        $key = [Security.Cryptography.RSACryptoServiceProvider]::new(3072,$options)
    } catch {
        throw "Cannot open update signing key $container. Sign on the original computer as the release owner. $($_.Exception.Message)"
    }
    try {
        if ($key.KeySize -lt 3072 -or $key.PublicOnly -or $key.CspKeyContainerInfo.MachineKeyStore -or
                $key.CspKeyContainerInfo.Exportable) { throw 'Expected a nonexportable 3072-bit or larger current-user signing key.' }
        $publicXml = $key.ToXmlString($false)
        if ($InitializeKey) {
            $key.PersistKeyInCsp = $true
            $file = [IO.File]::Open($publicFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            try {
                $bytes = $utf8.GetBytes($publicXml)
                $file.Write($bytes,0,$bytes.Length)
            } finally { $file.Dispose() }
        } elseif ([IO.File]::ReadAllText($publicFile).Trim() -cne $publicXml) {
            throw 'This Windows account does not own the key matching UpdateKey.xml.'
        }
        return $key
    } catch {
        $key.Dispose()
        throw
    }
}

if ($InitializeKey) {
    $key = Open-UpdateKey
    $key.Dispose()
    Write-Host "Initialized $container in the current Windows user key store. Publish only UpdateKey.xml."
    return
}

Add-Type -AssemblyName System.IO.Compression

function Get-IndexBody([IO.FileStream]$stream, [string]$knownHash) {
    # Build.ps1 emits a seekable, single-volume, comment-free classic ZIP. Validate
    # both directories explicitly so every published HTTP range is unambiguous.
    $hash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($knownHash -and $knownHash -ne $hash) { throw 'ZIP differs from SHA256SUMS.txt.' }
    $reader = [IO.BinaryReader]::new($stream,$utf8,$true)
    $zip = $null
    try {
        $stream.Position = $stream.Length - 22
        if ($reader.ReadUInt32() -ne 0x06054b50 -or $reader.ReadUInt32() -ne 0) { throw 'Unsupported ZIP footer.' }
        $count = $reader.ReadUInt16()
        if (!$count -or $count -eq 65535 -or $reader.ReadUInt16() -ne $count) { throw 'Expected a single-volume classic ZIP.' }
        $directoryBytes = [long]$reader.ReadUInt32()
        $directory = [long]$reader.ReadUInt32()
        if ($reader.ReadUInt16() -ne 0 -or $directory+$directoryBytes+22 -ne $stream.Length) { throw 'Invalid central directory.' }
        $stream.Position = 0
        $zip = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Read,$true)
        if ($zip.Entries.Count -ne $count) { throw 'Entry count mismatch.' }

        $prefix = 'Cash Run Map Pack/'
        $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $body = [Text.StringBuilder]::new()
        [void]$body.Append("SPUPDATE1$tab$Version$tab$($stream.Length)$tab$hash$lf")
        $central = $directory
        $nextLocal = 0L
        foreach ($entry in $zip.Entries) {
            if (!$entry.FullName.StartsWith($prefix,[StringComparison]::Ordinal)) { throw 'Wrong root directory.' }
            $path = $entry.FullName.Substring($prefix.Length)
            if (!$seen.Add($path) -or $path.Contains('..') -or $path -match '^(Game|SPDoubleStitch)(/|$)') {
                throw "Unexpected or duplicate update path $path"
            }
            foreach ($part in $path.Split('/')) {
                if ($part -cnotmatch '^[A-Za-z0-9_+-][A-Za-z0-9_ +.-]*\z' -or $part -match '[. ]\z' -or
                        $part -match '^(CON|AUX|PRN|NUL|COM[1-9]|LPT[1-9])(\.|$)') { throw "Unsafe update path $path" }
            }
            $stream.Position = $central
            if ($reader.ReadUInt32() -ne 0x02014b50) { throw "Invalid central entry for $path" }
            $stream.Position += 4
            $flags = $reader.ReadUInt16()
            $method = $reader.ReadUInt16()
            $stream.Position += 4
            $crc = $reader.ReadUInt32()
            $packed = [long]$reader.ReadUInt32()
            $size = [long]$reader.ReadUInt32()
            $nameBytes = $reader.ReadUInt16()
            $extra = $reader.ReadUInt16()
            $comment = $reader.ReadUInt16()
            $disk = $reader.ReadUInt16()
            $stream.Position += 6
            $local = [long]$reader.ReadUInt32()
            if ($flags -notin 0,2048 -or $method -notin 0,8 -or $disk -ne 0 -or $local -ne $nextLocal -or
                    $size -ne $entry.Length -or $packed -ne $entry.CompressedLength -or
                    ($method -eq 0 -and $size -ne $packed) -or $size -le 0 -or $packed -le 0 -or
                    $utf8.GetString($reader.ReadBytes($nameBytes)) -cne $entry.FullName) {
                throw "Unsupported or inconsistent central record for $path"
            }
            $central = $stream.Position + $extra + $comment

            $stream.Position = $local
            if ($reader.ReadUInt32() -ne 0x04034b50) { throw "Invalid local entry for $path" }
            $stream.Position += 2
            if ($reader.ReadUInt16() -ne $flags -or $reader.ReadUInt16() -ne $method) { throw "Method mismatch for $path" }
            $stream.Position += 4
            if ($reader.ReadUInt32() -ne $crc -or $reader.ReadUInt32() -ne $packed -or
                    $reader.ReadUInt32() -ne $size -or $reader.ReadUInt16() -ne $nameBytes) { throw "Length or CRC mismatch for $path" }
            $localExtra = $reader.ReadUInt16()
            if ($utf8.GetString($reader.ReadBytes($nameBytes)) -cne $entry.FullName) { throw "Name mismatch for $path" }
            $offset = $stream.Position + $localExtra
            $nextLocal = $offset + $packed
            if ($nextLocal -gt $directory) { throw "Range outside archive data for $path" }

            $payload = $entry.Open()
            try { $digest = (Get-FileHash -InputStream $payload -Algorithm SHA256).Hash.ToUpperInvariant() }
            finally { $payload.Dispose() }
            [void]$body.Append("$digest$tab$size$tab$packed$tab$offset$tab$method$tab$path$lf")
        }
        if ($nextLocal -ne $directory -or $central -ne $stream.Length-22) { throw 'Directory boundary mismatch.' }
        foreach ($required in 'Play.exe','Play Cash Run.cmd','Intruder Maps/maps.json') {
            if (!$seen.Contains($required)) { throw "Missing $required from update." }
        }
        return $body.ToString()
    } finally {
        if ($null -ne $zip) { $zip.Dispose() }
        $reader.Dispose()
    }
}

$tab = [char]9
$lf = [char]10
$base = "Cash-Run-Map-Pack-$Version"
$folder = (Get-Item -LiteralPath $OutputDir -Force).FullName
$archive = Join-Path $folder "$base.zip"
$index = Join-Path $folder "$base.update"
$checksums = Join-Path $folder 'SHA256SUMS.txt'
$expected = ''
if (Test-Path -LiteralPath $checksums -PathType Leaf) {
    $matchesForZip = @(Get-Content -LiteralPath $checksums | Where-Object { $_.EndsWith("  $base.zip",[StringComparison]::Ordinal) })
    if ($matchesForZip.Count -ne 1 -or $matchesForZip[0] -notmatch '^([0-9a-f]{64})  ') { throw 'Missing or invalid ZIP checksum.' }
    $expected = $matches[1]
}

$key = Open-UpdateKey
try {
    $zipFile = [IO.File]::OpenRead($archive)
    try {
        $text = Get-IndexBody $zipFile $expected
        $body = $utf8.GetBytes($text)
        $sha256 = [Security.Cryptography.HashAlgorithmName]::SHA256
        $pkcs1 = [Security.Cryptography.RSASignaturePadding]::Pkcs1
        $signature = $key.SignData($body,$sha256,$pkcs1)
        $verify = [Security.Cryptography.RSA]::Create()
        try {
            $verify.FromXmlString([IO.File]::ReadAllText($publicFile))
            if (!$verify.VerifyData($body,$signature,$sha256,$pkcs1)) { throw 'Update signature verification failed.' }
        } finally { $verify.Dispose() }
        $tempFile = Join-Path $folder ([IO.Path]::GetRandomFileName())
        try {
            [IO.File]::WriteAllText($tempFile,([Convert]::ToBase64String($signature) + $lf + $text),$utf8)
            if ([IO.File]::Exists($index)) { [IO.File]::Replace($tempFile,$index,[System.Management.Automation.Language.NullString]::Value) }
            else { [IO.File]::Move($tempFile,$index) }
        } finally {
            if ([IO.File]::Exists($tempFile)) { [IO.File]::Delete($tempFile) }
        }
    } finally { $zipFile.Dispose() }
} finally { $key.Dispose() }
Write-Host "Signed and verified $index"
