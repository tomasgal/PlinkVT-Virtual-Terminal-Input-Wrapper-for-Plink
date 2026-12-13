[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PlinkVT-Common.ps1')
$root = Get-PlinkVTRoot
$state = Join-Path $root 'profiles.json'
if (-not (Test-Path -LiteralPath $state -PathType Leaf)) { throw 'No PlinkVT managed installation found.' }
$profiles = @(Get-Content -LiteralPath $state -Raw | ConvertFrom-Json)
$edits = @(foreach ($path in $profiles) { Get-PlinkVTProfileEdit $path -Remove })
$applied = @()
# Rename the dedicated installation before deleting it. If files are locked,
# abort without editing profiles. Never touch the original PuTTY installation.
$aside = "$root.remove-$([guid]::NewGuid().ToString('N'))"
if ((Get-Location).Path.TrimEnd('\') -eq $root -or (Get-Location).Path.StartsWith($root + '\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Change directory outside the installation before uninstalling.' }
Move-Item -LiteralPath $root -Destination $aside
try {
    foreach ($edit in $edits) { $applied += $edit; Write-PlinkVTProfileEdit $edit }
} catch {
    foreach ($edit in $applied) { Restore-PlinkVTProfileEdit $edit }
    Move-Item -LiteralPath $aside -Destination $root
    throw
}
Disable-PlinkVTPath $root
Remove-Item -LiteralPath $aside -Recurse -Force
Write-Host 'PlinkVT uninstalled. Original PuTTY installation unchanged.' -ForegroundColor Green
