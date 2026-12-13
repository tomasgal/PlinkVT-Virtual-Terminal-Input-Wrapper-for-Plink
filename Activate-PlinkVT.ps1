# Optional activation in an already-open PowerShell tab.
param([string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'PlinkVT'))
$InstallDir = [IO.Path]::GetFullPath($InstallDir)
if (-not (Test-Path -LiteralPath (Join-Path $InstallDir 'plink.exe') -PathType Leaf)) { throw 'Run Install-PlinkVT.ps1 first.' }
. (Join-Path $PSScriptRoot 'PlinkVT-Common.ps1')
Enable-PlinkVTPath $InstallDir
$resolved = Get-Command plink -ErrorAction Stop
if ($resolved.CommandType -ne 'Application' -or $resolved.Source -ne (Join-Path $InstallDir 'plink.exe')) {
    Write-Warning 'An alias/function or another executable takes precedence. Use the full path for this test.'
}
Get-Command plink | Select-Object Name, CommandType, Source
