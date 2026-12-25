# Security

**Status: controls below are implemented unless a line says otherwise.**

The toolkit runs third-party driver packages' installation with administrator rights, so its own files and inputs are attack surface.

| Threat | Control |
|---|---|
| Another process edits the scripts, then they run elevated | Release installs under `%ProgramFiles%`; the window and every elevated plan warn (they do not refuse) if the code folder is writable by ordinary users. The development folder is |
| Planted tool or module | Full paths to System32 tools; import the module by full path from the install folder; `-NoProfile` |
| Tampered backup | SHA-256 manifest. Hashes detect corruption only; Windows signature enforcement and admin-only storage resist tampering |
| Unsigned or altered package | Show signature status; Windows enforces signing; never bypass it or add certificates |
| Command injection through paths or names | Argument arrays, `-LiteralPath`, no `Invoke-Expression`; published names must match `^oem\d+\.inf$` |
| Path traversal from a manifest | Resolve every path and require it to stay inside the backup folder |
| Malicious XAML or config | XAML loaded only from the install folder; JSON validated against the expected fields |
| Settings weaken protection | Protection rules come only from the program folder; untrusted machine settings are ignored when elevated |
| CSV formula injection (device names come from hardware) | Prefix cells starting with `= + - @` |
| Serial numbers in instance IDs | Optional redaction in reports; reports are never uploaded |
| Unsafe links | HTTPS only, host must be in the catalog |

## Privilege rules

Read-only work runs as a standard user. Every system change checks elevation inside the engine, not only in the front end. The toolkit never changes execution policy, signature enforcement, Secure Boot or Memory Integrity.

## Confirmation

GUI: a dialog naming the packages and commands; CAUTION items need an extra acknowledgement. CLI: `-PlanId` from a preview plus `-Acknowledge` naming every non-SAFE item, or `-Yes` when every item is SAFE.

## Release

Code signing is recommended before distribution; no certificate exists yet.

## Protections for elevated runs

- The machine data folder is used only if Windows or an administrator owns it and nobody else can change it. Otherwise it is renamed to `WinDriverToolkit.untrusted-<id>` and created again with admin-only rights, before anything is written.
- A plan records every file of a driver package. Links and junctions are refused. Before `pnputil /add-driver`, the files are locked against changes and compared with the preview.
- A backup folder name in a manifest must be a plain folder name.
- Restoring a backup that ordinary users could have edited needs a confirmation for each package. It is not refused, so a backup kept on another disk can still be restored.
- "Signed" means Windows (`SetupVerifyInfFile`) accepts the catalog for that INF. Windows checks the other files when it installs.

Known limit: a program folder that ordinary users can change only raises a warning. Install under Program Files before running as administrator.
- An elevated run takes only appearance and report-privacy settings from the user's own file, and gets the ProgramData folder from Windows. Other environment variables in the backup folder setting are refused.
- The plan ID includes each item's risk, and confirmations are checked again against the freshly built plan.
- An administrator install goes only into a folder directly under Program Files, and refuses an existing folder there that ordinary users can change.
