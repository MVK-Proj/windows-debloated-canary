# Windows Debloated Canary

[![Validate](https://github.com/Mykola-08/windows-debloated-canary/actions/workflows/validate.yml/badge.svg)](https://github.com/Mykola-08/windows-debloated-canary/actions/workflows/validate.yml)

Windows Debloated Canary is a tester-friendly Windows 10/11 debloat, privacy, cleanup, browser replacement, and developer setup tool. It pairs a native PowerShell/WPF GUI with a manifest-driven CLI engine, so you can preview changes, test new feature sets, save reports, and roll back reversible changes where Windows allows it.

The project is based on and imports data from [Raphire's Win11Debloat](https://github.com/Raphire/Win11Debloat), then wraps that data in a more auditable canary workflow with dry-run output, rollback logging, explicit feature selection, safety defaults, browser replacement prompts, and optional developer app setup.

## Highlights

- Native Windows GUI: launch `Start-WindowsDebloatedCanary.bat` or `Start-WindowsDebloatedCanary.ps1`.
- Dry-run-first workflow: preview actions into JSON before touching the machine.
- Manifest engine: actions live in JSON catalogs instead of being hidden in one-off commands.
- Rollback logging: registry, service, scheduled task, browser policy, and Git config state is captured where possible.
- Imported Win11Debloat coverage: apps, feature metadata, default settings, registry behavior, undo data, and Sysprep audit data.
- Safer defaults: Defender, firewall, Windows Update engine, Store/App Installer/WinGet, BITS, activation, recovery, drivers, networking, audio, input, Bluetooth, biometrics, printing, and hardware utilities are protected.
- Optional extras: browser replacement, developer app installs, WSL/Sandbox enablement, hibernation and storage cleanup, and MaxSpace-style service trimming stay opt-in.

## Quick Start

Open an elevated PowerShell session on Windows:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\Start-WindowsDebloatedCanary.ps1
```

Or double-click:

```text
Start-WindowsDebloatedCanary.bat
```

Preview the balanced defaults without applying changes:

```powershell
.\Invoke-WinDeepDebloat.ps1 -RunDefaults -DryRunReport .\preview.json
```

Apply the balanced defaults with a restore point:

```powershell
.\Invoke-WinDeepDebloat.ps1 -RunDefaults -RestorePoint
```

List imported Win11Debloat features:

```powershell
.\Invoke-WinDeepDebloat.ps1 -ListFeatures
```

Run specific imported feature IDs:

```powershell
.\Invoke-WinDeepDebloat.ps1 -Features DisableTelemetry,DisableCopilot,HideTaskview
```

Explain a feature, app, action, or browser entry:

```powershell
.\Invoke-WinDeepDebloat.ps1 -Explain DisableEdgeAI
```

## GUI Workflow

The GUI is intentionally a command builder for testers:

1. Pick a profile: `Balanced`, `Privacy`, `Gaming`, `MaxSpace`, or `Custom`.
2. Choose core switches, risk-gated options, categories, browser preference, and developer apps.
3. Click **Preview dry run** to generate a JSON report under `%TEMP%`.
4. Review the generated command and report.
5. Click **Apply elevated** when you are ready to run the same selection as administrator.

The GUI does not hide the command it will run. That makes test reports easier to reproduce and share in issues.

## Browser Replacement

Chrome is the default recommendation, but nothing installs until you approve it. Supported catalog entries include Chrome, Brave, Firefox, Vivaldi, Opera, Arc, Edge, and none.

```powershell
.\Invoke-WinDeepDebloat.ps1 -OfferBrowserReplacement
.\Invoke-WinDeepDebloat.ps1 -PreferredBrowser brave -SetDefaultBrowser -DisableEdgeBackground -DisableEdgePrompts
.\Invoke-WinDeepDebloat.ps1 -ListBrowsers
```

Windows protects current-user default browser changes with hash validation. Windows Debloated Canary uses supported behavior:

- installs the selected browser through WinGet when approved
- imports default app associations for new users when `-SetDefaultBrowser` is used
- opens `Settings > Apps > Default apps` for current-user confirmation when needed
- can disable Edge background mode, startup boost, first-run/default-browser prompts, and remove desktop shortcuts
- does not force-remove Edge by default

## Developer App Setup

Developer apps are separate and opt-in. The catalog currently includes Git, Node.js LTS, GitHub CLI, Visual Studio Code, Python, Cursor, OpenAI Codex CLI, Claude Desktop, GitHub Desktop, Google Antigravity, and Codex Desktop notes.

```powershell
.\Invoke-WinDeepDebloat.ps1 -OfferDevApps
.\Invoke-WinDeepDebloat.ps1 -OfferDevApps -DevApps git,nodejs-lts,github-cli,vscode,python,cursor,codex-cli
```

Ordinary debloat runs never install developer tools unless you choose them.

## Feature Coverage

| Area | Status |
| --- | --- |
| Win11Debloat app catalog | Imported into `config/apps.win11debloat.json` |
| Win11Debloat default settings | Imported into `config/defaults.win11debloat.json` and mapped to `Balanced` |
| Win11Debloat feature metadata/UI groups | Imported into `config/features.win11debloat.json` |
| Win11Debloat registry-backed features | Imported into `config/actions.win11debloat.json` and applied by the registry-operation engine |
| Undo regfiles | Imported and kept for audit; rollback also captures pre-state at runtime |
| Sysprep regfiles | Imported for audit; runtime applies normal HKCU operations through the selected/default user hive |
| Start menu pin replacement | Documented from Win11Debloat; direct binary replacement is intentionally not automated yet |
| Force Edge removal | Kept explicit/manual; browser replacement prefers supported defaults and Edge prompt/background controls |
| GUI | Native WPF launcher that builds reproducible CLI commands |
| Developer apps | Separate opt-in flow; never part of ordinary debloat defaults |

## Reports And Rollback

Every apply run writes a JSON report under `$env:ProgramData\WinDeepDebloat\Logs` unless `-DryRunReport` is supplied. Reports include:

- before/after inventory
- actions, skips, failures, and reboot requirements
- rollback data for registry values, services, scheduled tasks, optional features, Git config, browser policy changes, and command notes
- manual recovery notes for app removals and Windows-protected default app changes

Rollback is best-effort and intentionally honest. Removed Microsoft Store apps are usually reinstalled through Store or WinGet, while provisioned package removal may need the original package source.

```powershell
.\Invoke-WinDeepDebloat.ps1 -Rollback "$env:ProgramData\WinDeepDebloat\Logs\run-20260519-120000.json"
```

## Validation

On Windows with PowerShell 5.1+:

```powershell
.\tests\Test-Manifest.ps1
```

With PSScriptAnalyzer installed:

```powershell
Invoke-ScriptAnalyzer -Path .\Invoke-WinDeepDebloat.ps1,.\Start-WindowsDebloatedCanary.ps1 -Recurse
```

GitHub Actions runs the manifest/script validation on `windows-latest`.

## Upstream Attribution

Win11Debloat is licensed under the MIT license. Imported app metadata, feature metadata, registry-file behavior, undo-file behavior, and default settings are attributed to Raphire's Win11Debloat project.

- [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat)
- [Win11Debloat wiki](https://github.com/Raphire/Win11Debloat/wiki/)
- [Default Settings](https://github.com/Raphire/Win11Debloat/wiki/Default-Settings)
- [Automation](https://github.com/Raphire/Win11Debloat/wiki/Automation)

Regenerate imported manifests from the local upstream snapshot with:

```powershell
.\tools\Import-Win11DebloatData.ps1
```

## Canary Warning

This project changes Windows settings, packages, services, scheduled tasks, optional features, browser defaults, and cleanup state depending on the options you choose. Always preview first, keep restore points enabled for apply runs, and test on disposable machines before relying on a profile for daily systems.
