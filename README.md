# PlinkVT — v1.0.0

Independent Windows launcher for the unmodified PuTTY Plink executable. No affiliation with the PuTTY project. AI-assisted implementation. The original host-specific proof of concept successfully transmitted arrows and function keys; M01 was accepted on a Windows test host: arrow keys, function keys, remote TUI, Ctrl+C and automated forwarding tests passed. M02 installation, update no-op, uninstall/reinstall and profile round-trip tests passed on the same x64 Windows host with PuTTY 0.85. RC1 introduced conservative VT policy selection and immediate batch initialization; the interactive RC1 workflow was reported working on the same host. The released launcher and scripts are identical to RC1. The complete RC1 automated test transcript was not supplied; run the included suite on your own host.

## Install (Windows PowerShell)

Download the source ZIP for v1.0.0 from the repository Releases page (or clone the repository at tag `v1.0.0`). Extract it into a working directory, outside the installed directory, and run:

```powershell
.\Install-PlinkVT.ps1
.\Test-PlinkVT.ps1
```

The installer downloads the latest official stable executable over HTTPS, requires a valid Authenticode signature with publisher Simon Tatham, and compiles only the wrapper. It installs to `%LOCALAPPDATA%/PlinkVT`, without modifying the original PuTTY installation. It prepends that directory to the current PowerShell PATH and appends a marked activation block to the current-user all-hosts profiles of Windows PowerShell and PowerShell 7. It does not change machine or user registry PATH. New ordinary PowerShell sessions load the activation automatically; `-NoProfile`, CMD and other shells need explicit PATH activation. Existing aliases/functions may take precedence. Existing profile content is preserved; signed profiles or restrictive execution policies require manual review before installation.

Maintenance commands (from the extracted directory, or use the installed scripts by full path):

```powershell
.\Update-PlinkVT.ps1
.\Uninstall-PlinkVT.ps1
```

The updater verifies the downloaded upstream binary before replacing the current one and skips identical hashes. Close active PlinkVT sessions before updating or uninstalling. The uninstaller removes only the managed profile blocks and the dedicated installation; it leaves a newly created empty profile file if applicable. It refuses to delete modified marker blocks silently. A previous M01 preview is not removed automatically. To validate uninstall, use a fresh PowerShell tab; other already-open tabs may retain their old PATH until closed.

Check `Get-Command plink` before connecting. For supported shell invocations, place `-t` among the local options before the final host name (or among options around `-load` without a positional remote command). For example:

```powershell
plink -ssh -batch -t user@server.example
plink -load MySession -ssh -batch -t
```

Use a trusted host key and established noninteractive authentication with `-batch`. This enables VT input as soon as the raw mode is observed (200 ms polling), without the fixed eight-second delay. Without `-batch`, supported invocations retain the M01 delay and line/echo guard; this is a timing heuristic, not a reliable authentication boundary. Manual authentication and host-key prompts with the delayed mode are not validated; use `PLINKVT_DISABLE=1` for those connections. The wrapper only recognises a conservative subset of options; unknown or ambiguous forms, explicit remote commands, options after a positional host, non-SSH protocols explicitly requested, `-T`, `-N`, and redirected stdin/stdout/stderr pass through without VT changes. Saved-session configuration is not inspected. Use `PLINKVT_DISABLE=1` to bypass VT changes, or `PLINKVT_DEBUG=1` for the number of mode changes after exit. The unmodified binary is available at `upstream/plink.exe` in the installation directory.

For an isolated development build against an existing accepted installation, run `Test-ReleaseCandidate.ps1` from the extracted source directory. Use `.\.candidate\plink.exe` for the manual tests; this does not change PATH or profiles.

## Manual acceptance

Use a known host with a previously trusted host key and already-working authentication. Test the `-batch` path immediately after login and the delayed path after eight seconds. Run the remote key probe (for Windows PowerShell):

```powershell
1..8 | ForEach-Object {
    $k = [Console]::ReadKey($true)
    '{0,-15} Char={1}' -f $k.Key, ([int]$k.KeyChar)
}
```

Press Up, Down, Left, Right, Tab, Enter, Escape, F2. Run a remote full-screen application. In the remote shell, run `Start-Sleep -Seconds 30` and press Ctrl+C; verify that the SSH session remains alive. Then `exit` and verify local line editing and arrow keys. If Ctrl+C disconnects, report it as an unresolved failure; do not treat it as a pass.

## Limitations and next steps

Initial release with deliberately limited VT activation. Batch mode removes the fixed delay for explicitly supported noninteractive authentication; it does not independently establish that authentication is complete. For non-batch mode, the eight-second delay is retained and prompt compatibility is unverified. Automatic mode restoration is designed for normal process exit, not forced termination. The launcher forwards the original native command-line tail without re-parsing it for execution; PowerShell's original native argument conversion still applies before the launcher starts. No claim of dynamic resize or full terminal emulation. Windows x64/Plink 0.85 is the observed test configuration; Windows PowerShell 5.1 and ARM64/x86 have not been independently accepted. Updater replacement with an actually newer executable has not been exercised on the test host (identical-version no-op passed).

If migrating from a preview, close active sessions, uninstall the earlier managed installation from its source directory, then run the new installer. The earlier M01 preview directory, if present, is separate and may be removed manually after migration. Do not delete the original PuTTY installation.

References: https://learn.microsoft.com/en-us/windows/console/setconsolemode ; https://www.chiark.greenend.org.uk/~sgtatham/putty/latest.html ; https://www.chiark.greenend.org.uk/~sgtatham/putty/keys.html
