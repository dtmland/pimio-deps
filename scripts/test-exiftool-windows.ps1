$ErrorActionPreference = 'Stop'
$manifest = Get-Content 'manifests/exiftool-windows-x64.json' -Raw | ConvertFrom-Json
$archive = Join-Path (Resolve-Path 'dist') $manifest.archive
$checksum = Get-Content "$archive.sha256" -Raw
if ($checksum -notmatch '\A([0-9a-f]{64})  ([^\r\n]+)\r?\n\z' -or $Matches[2] -cne $manifest.archive) {
    throw 'Invalid checksum file'
}
$expected = $Matches[1]
$actual = (Get-FileHash -Algorithm SHA256 $archive).Hash.ToLowerInvariant()
if ($actual -cne $expected) { throw 'Archive SHA256 mismatch' }

$destination = Join-Path (Get-Location) 'smoke-unpacked'
if (Test-Path $destination) { throw 'Smoke destination already exists' }
Expand-Archive -LiteralPath $archive -DestinationPath $destination
$exe = Join-Path $destination 'exiftool.exe'
$files = Join-Path $destination 'exiftool_files'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Missing launcher' }
$perl = @(Get-ChildItem -LiteralPath $files -Filter perl.exe -File -Recurse)
if ($perl.Count -ne 1) { throw "Expected one bundled Perl executable, found $($perl.Count)" }
$bytes = [IO.File]::ReadAllBytes($perl[0].FullName)
if ($bytes.Length -lt 64 -or [BitConverter]::ToUInt16($bytes, 0) -ne 0x5a4d) { throw 'Invalid Perl PE' }
$offset = [BitConverter]::ToInt32($bytes, 0x3c)
if ($offset -lt 0 -or $offset + 6 -gt $bytes.Length -or
    [BitConverter]::ToUInt32($bytes, $offset) -ne 0x00004550 -or
    [BitConverter]::ToUInt16($bytes, $offset + 4) -ne 0x8664) {
    throw 'Bundled Perl is not x64'
}

$env:PATH = "$env:SystemRoot\System32;$env:SystemRoot"
Get-ChildItem Env: | Where-Object { $_.Name -match '^(PERL|EXIFTOOL)' } |
    ForEach-Object { Remove-Item "Env:$($_.Name)" }
$version = (& $exe -ver | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $version -cne $manifest.version) {
    throw "Unexpected ExifTool version: $version"
}
$image = Join-Path (Get-Location) 'smoke.png'
[IO.File]::WriteAllBytes($image, [Convert]::FromBase64String(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC'))
$json = & $exe -j -FileType -ImageWidth -ImageHeight $image
if ($LASTEXITCODE -ne 0) { throw 'Metadata read failed' }
$metadata = @($json | ConvertFrom-Json)[0]
if ($metadata.FileType -cne 'PNG' -or $metadata.ImageWidth -ne 1 -or $metadata.ImageHeight -ne 1) {
    throw "Unexpected image metadata: $json"
}
"sha256=$actual" | Out-File -FilePath $env:GITHUB_OUTPUT -Encoding utf8 -Append
Write-Host "Portable ExifTool $version read 1x1 PNG metadata without external Perl."
