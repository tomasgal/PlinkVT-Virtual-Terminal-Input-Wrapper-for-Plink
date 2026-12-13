# Per-user installation, no system PATH or original PuTTY changes.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows is required.' }
. (Join-Path $PSScriptRoot 'PlinkVT-Common.ps1')
$root = Get-PlinkVTRoot
if (Test-Path -LiteralPath $root) { throw "Already installed: $root. Use Update-PlinkVT.ps1 for upstream updates." }
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) { throw '.NET Framework C# compiler not found.' }
$profiles = @(Get-PlinkVTProfilePaths)
$edits = @(foreach ($path in $profiles) { Get-PlinkVTProfileEdit $path })
$applied = @()
$stage = "$root.stage-$([guid]::NewGuid().ToString('N'))"
$installed = $false
try {
    New-Item -ItemType Directory -Path (Join-Path $stage 'upstream') -Force | Out-Null
    $metadata = Get-PlinkVTRelease (Join-Path $stage 'upstream\plink.exe')
    $output = Join-Path $stage 'plink.exe'
    & $compiler /nologo /target:exe /platform:anycpu "/out:$output" (Join-Path $PSScriptRoot 'PlinkVT.cs')
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $output)) { throw 'Wrapper compilation failed.' }
    foreach ($name in @('PlinkVT.cs','PlinkVT-Common.ps1','Update-PlinkVT.ps1','Uninstall-PlinkVT.ps1','Activate-PlinkVT.ps1','Test-PlinkVT.ps1','README.md','LICENSE','tests')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $stage -Recurse
    }
    $metadata | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $stage 'install.json') -Encoding UTF8
    ConvertTo-Json -InputObject $profiles | Set-Content -LiteralPath (Join-Path $stage 'profiles.json') -Encoding UTF8
    Move-Item -LiteralPath $stage -Destination $root
    $installed = $true
    foreach ($edit in $edits) { $applied += $edit; Write-PlinkVTProfileEdit $edit }
} catch {
    foreach ($edit in $applied) { Restore-PlinkVTProfileEdit $edit }
    if ($installed) { Remove-Item -LiteralPath $root -Recurse -Force }
    throw
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
Enable-PlinkVTPath $root
Write-Host "PlinkVT installed: $root" -ForegroundColor Green
Write-Host $metadata.version
Write-Host "SHA256: $($metadata.sha256)"
Write-Host 'PowerShell profiles activated. Existing PuTTY installation unchanged.'
Get-Command plink | Select-Object Name, CommandType, Source
