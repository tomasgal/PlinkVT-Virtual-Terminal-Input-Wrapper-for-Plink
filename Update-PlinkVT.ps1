# Update only the unmodified upstream executable, not the wrapper.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PlinkVT-Common.ps1')
$root = Get-PlinkVTRoot
$native = Join-Path $root 'upstream\plink.exe'
$manifest = Join-Path $root 'install.json'
if (-not (Test-Path -LiteralPath $native -PathType Leaf) -or -not (Test-Path -LiteralPath $manifest -PathType Leaf)) { throw 'Run Install-PlinkVT.ps1 first.' }
$id = [guid]::NewGuid().ToString('N')
$download = Join-Path $root "upstream\update-$id.exe"
$backup = Join-Path $root "upstream\backup-$id.exe"
$newManifest = Join-Path $root "install-$id.json"
$oldManifest = Join-Path $root "backup-$id.json"
$failedUpdate = Join-Path $root "upstream\failed-$id.exe"
$replaced = $false
try {
    $metadata = Get-PlinkVTRelease $download
    if ((Get-FileHash -LiteralPath $native -Algorithm SHA256).Hash -eq $metadata.sha256) {
        Write-Host "Already up to date: $($metadata.version)" -ForegroundColor Green
        return
    }
    $metadata | ConvertTo-Json | Set-Content -LiteralPath $newManifest -Encoding UTF8
    # Replacement on the same volume; a running upstream process may lock the file.
    [IO.File]::Replace($download, $native, $backup)
    $replaced = $true
    [IO.File]::Replace($newManifest, $manifest, $oldManifest)
    $replaced = $false
    Write-Host "Updated: $($metadata.version)" -ForegroundColor Green
} catch {
    if ($replaced -and (Test-Path -LiteralPath $backup)) {
        [IO.File]::Replace($backup, $native, $failedUpdate)
        $replaced = $false
    }
    throw
} finally {
    foreach ($path in @($download,$newManifest,$oldManifest,$failedUpdate)) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force } }
    if (-not $replaced -and (Test-Path -LiteralPath $backup)) { Remove-Item -LiteralPath $backup -Force }
}
