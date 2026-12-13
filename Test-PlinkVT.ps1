[CmdletBinding()]
param([string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'PlinkVT'))
$ErrorActionPreference = 'Stop'
$wrapper = Join-Path $InstallDir 'plink.exe'
$upstream = Join-Path $InstallDir 'upstream\plink.exe'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
function Invoke-Captured([string]$Exe, [string]$Arguments, [string]$InputText) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe; $psi.Arguments = $Arguments; $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($psi)
    try {
        $outTask = $p.StandardOutput.ReadToEndAsync(); $errTask = $p.StandardError.ReadToEndAsync()
        $p.StandardInput.Write($InputText); $p.StandardInput.Close()
        if (-not $p.WaitForExit(15000)) { $p.Kill(); throw 'Test timed out.' }
        [pscustomobject]@{ Exit=$p.ExitCode; Out=$outTask.GetAwaiter().GetResult(); Err=$errTask.GetAwaiter().GetResult() }
    } finally { $p.Dispose() }
}
function Assert-Equal($a, $b, [string]$Label) {
    if ($a.Exit -ne $b.Exit -or $a.Out -cne $b.Out -or $a.Err -cne $b.Err) { throw "FAIL: $Label" }
    Write-Host "PASS: $Label" -ForegroundColor Green
}
Assert-Equal (Invoke-Captured $upstream '-V' '') (Invoke-Captured $wrapper '-V' '') 'Real Plink -V output and exit code'
$test = Join-Path ([IO.Path]::GetTempPath()) ('PlinkVT-test-' + [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path (Join-Path $test 'upstream') -Force | Out-Null
    Copy-Item -LiteralPath $wrapper -Destination (Join-Path $test 'plink.exe')
    $fixture = Join-Path $test 'upstream\plink.exe'
    & $compiler /nologo /target:exe "/out:$fixture" (Join-Path $PSScriptRoot 'tests\Fixture.cs')
    if ($LASTEXITCODE -ne 0) { throw 'Fixture compile failed.' }
    $policy = Join-Path $test 'PolicyTests.exe'
    & $compiler /nologo /target:exe /main:PolicyTests "/out:$policy" (Join-Path $PSScriptRoot 'PlinkVT.cs') (Join-Path $PSScriptRoot 'tests\PolicyTests.cs')
    if ($LASTEXITCODE -ne 0) { throw 'Policy tests compile failed.' }
    & $policy
    if ($LASTEXITCODE -ne 0) { throw 'Policy tests failed.' }
    $testWrapper = Join-Path $test 'plink.exe'
    foreach ($arguments in @('-batch plain', '-t -ssh "host name" "" "quote\"inside" "C:\some path\\"')) {
        $direct = Invoke-Captured $fixture $arguments "pipe input`nsecond line"
        $wrapped = Invoke-Captured $testWrapper $arguments "pipe input`nsecond line"
        if ($direct.Exit -ne 23 -or $direct.Err -notmatch 'fixture-stderr' -or $direct.Out -notmatch 'stdin=') { throw 'Fixture invalid.' }
        Assert-Equal $direct $wrapped 'Raw argument tail, stdin, stdout, stderr and nonzero exit'
    }
} finally { if (Test-Path -LiteralPath $test) { Remove-Item -LiteralPath $test -Recurse -Force } }
Write-Host 'Automated preview tests passed. Interactive acceptance remains required.' -ForegroundColor Green

# Verify managed profile edits on isolated fixtures, never on a real profile.
. (Join-Path $PSScriptRoot 'PlinkVT-Common.ps1')
$test = Join-Path ([IO.Path]::GetTempPath()) ('PlinkVT-profile-test-' + [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path $test | Out-Null
    $path = Join-Path $test 'profile.ps1'
    foreach ($encoding in @([Text.Encoding]::UTF8, [Text.Encoding]::Unicode, [Text.Encoding]::GetEncoding(28591))) {
        $fixture = [byte[]]($encoding.GetPreamble() + $encoding.GetBytes('# Profile ' + [char]0xe9 + "`nWrite-Output 'example'"))
        [IO.File]::WriteAllBytes($path, $fixture)
        $before = [Convert]::ToBase64String($fixture)
        Write-PlinkVTProfileEdit (Get-PlinkVTProfileEdit $path)
        if ($null -ne (Get-PlinkVTProfileEdit $path)) { throw 'Duplicate profile block.' }
        Write-PlinkVTProfileEdit (Get-PlinkVTProfileEdit $path -Remove)
        if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($path)) -cne $before) { throw 'Profile byte round-trip failed.' }
    }
    Remove-Item -LiteralPath $path
    Write-PlinkVTProfileEdit (Get-PlinkVTProfileEdit $path)
    Write-PlinkVTProfileEdit (Get-PlinkVTProfileEdit $path -Remove)
    if ((Get-Item -LiteralPath $path).Length -ne 0) { throw 'New profile removal failed.' }
    Write-Host 'PASS: Profile byte round-trip, idempotent marker, new profile' -ForegroundColor Green
} finally { if (Test-Path -LiteralPath $test) { Remove-Item -LiteralPath $test -Recurse -Force } }
