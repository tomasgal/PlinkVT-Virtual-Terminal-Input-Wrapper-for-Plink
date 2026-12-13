# Build an isolated candidate using the already verified M02 upstream binary.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:LOCALAPPDATA 'PlinkVT'
$source = Join-Path $root 'upstream\plink.exe'
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw 'Accepted M02 installation is required.' }
$manifest = Get-Content -LiteralPath (Join-Path $root 'install.json') -Raw | ConvertFrom-Json
if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $manifest.sha256) { throw 'Installed upstream hash differs from its manifest.' }
$candidate = Join-Path $PSScriptRoot '.candidate'
if (Test-Path -LiteralPath $candidate) { throw 'Candidate directory already exists. Close candidate sessions and remove .candidate before rebuilding.' }
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
New-Item -ItemType Directory -Path (Join-Path $candidate 'upstream') -Force | Out-Null
Copy-Item -LiteralPath $source -Destination (Join-Path $candidate 'upstream\plink.exe')
& $compiler /nologo /target:exe /platform:anycpu "/out:$candidate\plink.exe" (Join-Path $PSScriptRoot 'PlinkVT.cs')
if ($LASTEXITCODE -ne 0) { throw 'Candidate compile failed.' }
& (Join-Path $PSScriptRoot 'Test-PlinkVT.ps1') -InstallDir $candidate
Write-Host "Isolated candidate ready: $candidate\plink.exe" -ForegroundColor Green
Write-Host 'The existing installation and profiles were not modified.'
