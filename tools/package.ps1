[CmdletBinding()]
param([string]$ProfileFile)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$settings = Get-Content -LiteralPath (Join-Path $root 'package.json') -Raw | ConvertFrom-Json
$archive = Join-Path $root ("dist\FairWitness-{0}.zip" -f $settings.version)
$script = Join-Path $root 'dist\scripts\FairWitness.luau'
$files = [ordered]@{
    'scripts/FairWitness.luau' = $script
    'README.md' = Join-Path $root 'README.md'
    'PLAYTEST.md' = Join-Path $root 'PLAYTEST.md'
}
& node (Join-Path $PSScriptRoot 'test.mjs')
if ($LASTEXITCODE -ne 0) { throw 'Luau tests failed' }
& node (Join-Path $PSScriptRoot 'verify.mjs') $ProfileFile
if ($LASTEXITCODE -ne 0) { throw 'Native review failed' }
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stream = [System.IO.MemoryStream]::new()
try {
    $package = [System.IO.Compression.ZipArchive]::new($stream,[System.IO.Compression.ZipArchiveMode]::Create,$true)
    try {
        foreach ($file in $files.GetEnumerator()) {
            $entry = $package.CreateEntry($file.Key,[System.IO.Compression.CompressionLevel]::Optimal)
            $entry.LastWriteTime = [DateTimeOffset]::new(2026,12,23,0,0,0,[TimeSpan]::Zero)
            $writer = $entry.Open()
            try {
                $bytes = [System.IO.File]::ReadAllBytes($file.Value)
                $writer.Write($bytes,0,$bytes.Length)
            } finally { $writer.Dispose() }
        }
    } finally { $package.Dispose() }
    $stream.Position = 0
    $check = [System.IO.Compression.ZipArchive]::new($stream,[System.IO.Compression.ZipArchiveMode]::Read,$true)
    try {
        if ($check.Entries.Count -ne $files.Count) { throw 'Unexpected ZIP contents' }
        foreach ($file in $files.GetEnumerator()) {
            $reader = $check.GetEntry($file.Key).Open()
            try {
                $actual = (Get-FileHash -InputStream $reader -Algorithm SHA256).Hash
                $expected = (Get-FileHash -LiteralPath $file.Value -Algorithm SHA256).Hash
                if ($actual -ne $expected) { throw "ZIP mismatch for $($file.Key)" }
            } finally { $reader.Dispose() }
        }
    } finally { $check.Dispose() }
    [System.IO.File]::WriteAllBytes($archive,$stream.ToArray())
} finally { $stream.Dispose() }
Write-Output "Verified $archive"
Get-FileHash -LiteralPath $archive -Algorithm SHA256 | Format-List Hash
