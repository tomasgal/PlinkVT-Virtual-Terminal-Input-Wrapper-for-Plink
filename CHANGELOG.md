# Changelog

## v1.0.0 — 2026-12-13

Initial independent release.

- Native Windows launcher delegates unchanged arguments, standard streams and exit codes to the official PuTTY Plink binary.
- Conservative opt-in VT input for recognised interactive `-t` invocations; immediate raw-mode polling with `-batch`, delayed heuristic without it.
- Per-user install, upstream update and uninstall; Authenticode validation; managed PowerShell profile blocks.
- Automated forwarding, policy and profile tests; manual keyboard and Ctrl+C acceptance procedure.

Validation: M01 interactive keyboard and Ctrl+C, M02 installation lifecycle and regression suite passed on Windows x64 with Plink 0.85. RC1 batch interactive workflow was reported working. Complete RC1 test transcript, manual password prompts, other architectures and actual newer-version replacement remain unverified. No modified PuTTY binary is distributed.
