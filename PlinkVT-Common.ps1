# Shared installation helpers. Dot-source from management scripts only.
function Get-PlinkVTRoot { Join-Path $env:LOCALAPPDATA 'PlinkVT' }
function Get-PlinkVTProfilePaths {
    $docs = [Environment]::GetFolderPath('MyDocuments')
    @($PROFILE.CurrentUserAllHosts; (Join-Path $docs 'WindowsPowerShell\profile.ps1'); (Join-Path $docs 'PowerShell\profile.ps1')) | Select-Object -Unique
}
function Get-PlinkVTProfileBlock {
    @('', '# BEGIN PlinkVT managed block', '& {', '    $plinkVTPath = Join-Path $env:LOCALAPPDATA ''PlinkVT''', '    if (Test-Path -LiteralPath (Join-Path $plinkVTPath ''plink.exe'') -PathType Leaf) {', '        $env:Path = $plinkVTPath + '';'' + (($env:Path -split '';'' | Where-Object { $_.TrimEnd(''\'') -ne $plinkVTPath.TrimEnd(''\'') }) -join '';'')', '    }', '}', '# END PlinkVT managed block', '') -join "`r`n"
}
function Read-PlinkVTProfile([string]$Path) {
    $exists = Test-Path -LiteralPath $Path -PathType Leaf
    [byte[]]$bytes = @()
    if ($exists) { $bytes = [IO.File]::ReadAllBytes($Path) }
    # Latin-1 maps bytes one-to-one for BOM-less/UTF-8 files; managed block is ASCII.
    # UTF-16/32 BOMs need their corresponding encoding. Keep BOM as a character.
    $encoding = [Text.Encoding]::GetEncoding(28591)
    if ($bytes.Length -ge 4 -and $bytes[0] -eq 255 -and $bytes[1] -eq 254 -and $bytes[2] -eq 0 -and $bytes[3] -eq 0) { $encoding = [Text.Encoding]::UTF32 }
    elseif ($bytes.Length -ge 4 -and $bytes[0] -eq 0 -and $bytes[1] -eq 0 -and $bytes[2] -eq 254 -and $bytes[3] -eq 255) { $encoding = New-Object Text.UTF32Encoding($true,$false,$true) }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 255 -and $bytes[1] -eq 254) { $encoding = [Text.Encoding]::Unicode }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 254 -and $bytes[1] -eq 255) { $encoding = [Text.Encoding]::BigEndianUnicode }
    [pscustomobject]@{ Path=$Path; Exists=$exists; Bytes=[byte[]]$bytes; Encoding=$encoding; Text=$encoding.GetString([byte[]]$bytes) }
}
function Get-PlinkVTProfileEdit([string]$Path, [switch]$Remove) {
    $p = Read-PlinkVTProfile $Path
    $block = Get-PlinkVTProfileBlock
    $lf = $block.Replace("`r`n", "`n")
    $present = if ($p.Text.Contains($block)) { $block } elseif ($p.Text.Contains($lf)) { $lf } else { $null }
    if ($p.Text.Contains('# BEGIN PlinkVT managed block') -or $p.Text.Contains('# END PlinkVT managed block')) {
        if (-not $present) { throw "Modified PlinkVT marker block in $Path. Review it manually." }
        if (-not $Remove) { return $null }
        $new = $p.Text.Replace($present, '')
    } elseif ($Remove) { return $null }
    else { $new = $p.Text + $block }
    [pscustomobject]@{ Path=$Path; Exists=$p.Exists; Original=$p.Bytes; NewBytes=$p.Encoding.GetBytes($new) }
}
function Write-PlinkVTProfileEdit($Edit) {
    $parent = Split-Path -Parent $Edit.Path
    New-Item -ItemType Directory -Path $parent -Force | Out-Null
    [IO.File]::WriteAllBytes($Edit.Path, [byte[]]$Edit.NewBytes)
}
function Restore-PlinkVTProfileEdit($Edit) {
    if ($Edit.Exists) { [IO.File]::WriteAllBytes($Edit.Path, [byte[]]$Edit.Original) }
    elseif (Test-Path -LiteralPath $Edit.Path) { Remove-Item -LiteralPath $Edit.Path -Force }
}
function Enable-PlinkVTPath([string]$Root) {
    $env:Path = "$Root;" + (($env:Path -split ';' | Where-Object { $_.TrimEnd('\') -ne $Root.TrimEnd('\') }) -join ';')
}
function Disable-PlinkVTPath([string]$Root) {
    $env:Path = ($env:Path -split ';' | Where-Object { $_.TrimEnd('\') -ne $Root.TrimEnd('\') }) -join ';'
}
function Get-PlinkVTRelease([string]$Destination) {
    $arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    $platform = switch ($arch) { 'AMD64' {'w64'} 'ARM64' {'wa64'} 'x86' {'w32'} default { throw "Unsupported Windows architecture: $arch" } }
    $uri = "https://the.earth.li/~sgtatham/putty/latest/$platform/plink.exe"
    Write-Host "Downloading official Plink: $uri"
    Invoke-WebRequest -UseBasicParsing -Uri $uri -OutFile $Destination
    $signature = Get-AuthenticodeSignature -FilePath $Destination
    if ($signature.Status -ne 'Valid' -or -not $signature.SignerCertificate) { throw "Plink Authenticode verification failed: $($signature.Status)" }
    $publisher = $signature.SignerCertificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
    if ($publisher -ne 'Simon Tatham') { throw "Unexpected Plink publisher: $publisher. Verify with the official PuTTY project before proceeding." }
    $hash = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash
    $version = & $Destination -V 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw 'Upstream version check failed.' }
    [ordered]@{ source=$uri; publisher=$publisher; sha256=$hash; version=$version.Trim(); installed=(Get-Date).ToString('o') }
}
