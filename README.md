# Windows Debloated Canary

[![Validate](https://github.com/Mykola-08/windows-debloated-canary/actions/workflows/validate.yml/badge.svg)](https://github.com/Mykola-08/windows-debloated-canary/actions/workflows/validate.yml)

Windows Debloated Canary is a Windows 10/11 debloat and test-feature utility with a native PowerShell/WPF GUI and a manifest-driven CLI engine. It is built for people who want to preview Windows cleanup, privacy hardening, browser replacement, and developer setup changes before applying them.

The project imports data from [Raphire's Win11Debloat](https://github.com/Raphire/Win11Debloat), then wraps that data in a more auditable workflow with dry-run reports, rollback logging, feature maturity labels, protected component lists, and explicit opt-in switches for riskier features.

## What It Is

- A native Windows GUI that uses standard WPF controls, system colors, Segoe UI, normal keyboard focus behavior, and the normal Windows title bar.
- A PowerShell engine that reads JSON manifests instead of hiding behavior in hard-coded one-off commands.
- A canary testing project where features are marked as `Stable`, `Beta`, `Alpha`, or `Unreleased`.
- A dry-run-first tool: every serious run should start with a JSON preview report.

## What It Is Not

- It is not a blind "run every tweak on every PC" script.
- It is not a forced Microsoft Edge remover.
- It is not a bypass for Windows current-user default-browser protections.
- It is not a guarantee that app removals can always be reversed automatically. Some Microsoft Store and provisioned app recovery remains manual.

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

List feature maturity:

```powershell
.\Invoke-WinDeepDebloat.ps1 -ListStatus
```

List imported Win11Debloat features:

```powershell
.\Invoke-WinDeepDebloat.ps1 -ListFeatures
```

Explain a feature, app, action, browser, or tracked capability:

```powershell
.\Invoke-WinDeepDebloat.ps1 -Explain browser.replacement
.\Invoke-WinDeepDebloat.ps1 -Explain DisableEdgeAI
```

## Native GUI

The GUI in `Start-WindowsDebloatedCanary.ps1` is designed to feel like a Windows utility rather than a web app:

- standard WPF `Window`, `TabControl`, `GroupBox`, `ComboBox`, `CheckBox`, `Button`, `TextBox`, and `ListView` controls
- Windows system brushes for background, text, border, disabled, and window colors
- Segoe UI typography
- standard Windows title bar and focus behavior
- no custom dark-only theme, no fake browser shell, and no non-Windows visual language

The GUI has three tabs:

| Tab | Purpose |
| --- | --- |
| Run | Build a reproducible CLI command from profiles, categories, browser options, developer apps, and risk-gated switches. |
| Feature status | Show every tracked Stable/Beta/Alpha/Unreleased capability in this canary build. |
| Safety notes | Explain preview, rollback, Windows default-app behavior, and why some actions stay manual. |

The GUI always shows the generated command. That makes test reports easier to reproduce in issues and discussions.

## Feature Maturity

Statuses live in `config/feature-status.json` and are validated by `tests/Test-Manifest.ps1`.

| Status | Meaning |
| --- | --- |
| Stable | Covered by validation and expected to behave consistently on supported Windows 10/11 builds. |
| Beta | Implemented and available, but Windows build, edition, package state, or policy behavior can vary. Preview first. |
| Alpha | Experimental canary functionality for testers. Use dry-run reports and disposable machines. |
| Unreleased | Tracked in the project but intentionally not automated yet. |

Current tracked capabilities:

| Capability | Status | Notes |
| --- | --- | --- |
| Manifest action engine | Stable | Applies registry, service, scheduled task, optional feature, and cleanup actions from JSON. |
| Dry-run reports | Stable | Writes the action plan without changing Windows. |
| Temp and component cleanup | Stable | Uses supported temp cleanup and DISM component cleanup. |
| Native Windows GUI launcher | Beta | Command builder with Windows-native WPF controls. |
| Rollback from run report | Beta | Replays captured pre-state where possible; app/default-browser recovery may be manual. |
| Imported Win11Debloat registry features | Beta | Imported from upstream metadata and applied through the local engine. |
| Microsoft Store app removal | Beta | Honors protected app patterns; reinstall can require Store, WinGet, or package media. |
| Browser replacement | Beta | Installs selected browsers and imports new-user default associations when requested. |
| Edge background and prompt controls | Beta | Uses supported Edge policy keys. |
| Windows Sandbox and WSL enablement | Beta | Uses Windows optional features; OS edition/support still matters. |
| Developer app setup | Alpha | Installs selected dev tools through WinGet/npm; always opt-in. |
| WinGet bloat removal | Alpha | Optional uninstall pass for selected package IDs. |
| Hibernation, reserved storage, and Windows.old cleanup | Alpha | Risk-gated space recovery switches. |
| Start menu binary pin replacement | Unreleased | Tracked from Win11Debloat but not automated here. |
| Force Microsoft Edge removal | Unreleased | Tracked as manual/upstream behavior; this project prefers supported replacement and policy controls. |
| Per-feature GUI browser | Unreleased | Planned table for selecting individual imported feature IDs inside the GUI. |

## Profiles

| Profile | Intended Use |
| --- | --- |
| Balanced | Default cleanup and privacy pass with safer defaults. |
| Privacy | More aggressive privacy-oriented choices where actions are already modeled. |
| Gaming | Reduces distractions while preserving gaming-critical services and platform behavior. |
| MaxSpace | More aggressive app and storage reduction. Preview carefully. |
| Custom | Runs only explicitly selected feature IDs or custom manifests. |

`-RunDefaults` and `-RunDefaultsLite` force the `Balanced` profile. `-RunDefaultsLite` skips app removal.

## Feature Areas

| Area | What It Covers | Maturity |
| --- | --- | --- |
| Apps | AppX/provisioned package removal and optional WinGet uninstall list. | Beta/Alpha |
| Privacy | Telemetry, advertising ID, activity history, location, suggestions, and related policies. | Beta for imported actions |
| AI | Copilot, Recall, Click to Do, Paint/Notepad/Edge AI-related switches where supported by upstream metadata. | Beta |
| System | Safe Windows system policy and service adjustments. | Stable/Beta |
| WindowsUpdate | Update behavior and delivery optimization settings. | Beta |
| Appearance | Dark mode, animations, transparency, lock screen, and Spotlight-related settings. | Beta |
| StartSearch | Start, Search, recommendations, taskbar search, and Store suggestions. | Beta |
| Taskbar | Task View, chat/widgets, taskbar combine modes, and taskbar alignment. | Beta |
| FileExplorer | Explorer folders, extensions, drive letters, context menu items, and launch target. | Beta |
| Multitasking | Snap, Alt+Tab, and window behavior. | Beta |
| Browsers | Browser install/default association support plus Edge prompt/background policies. | Beta |
| Cleanup | Temp cleanup, DISM component cleanup, hibernation, reserved storage, and Windows.old cleanup. | Stable/Alpha |
| Startup | Removes known safe startup run-key entries. | Beta |
| Git | Optional developer-friendly global Git defaults. | Stable |
| DevApps | Optional developer app installer flow. | Alpha |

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

Developer apps are Alpha and always opt-in. The catalog currently includes Git, Node.js LTS, GitHub CLI, Visual Studio Code, Python, Cursor, OpenAI Codex CLI, Claude Desktop, GitHub Desktop, Google Antigravity, and Codex Desktop notes.

```powershell
.\Invoke-WinDeepDebloat.ps1 -OfferDevApps
.\Invoke-WinDeepDebloat.ps1 -OfferDevApps -DevApps git,nodejs-lts,github-cli,vscode,python,cursor,codex-cli
```

Manual catalog entries are documented but not passed to the installer by the GUI.

## Reports And Rollback

Every apply run writes a JSON report under `$env:ProgramData\WinDeepDebloat\Logs` unless `-DryRunReport` is supplied. Reports include:

- before/after inventory
- actions, skips, failures, and reboot requirements
- rollback data for registry values, services, scheduled tasks, optional features, Git config, browser policy changes, and command notes
- manual recovery notes for app removals and Windows-protected default app changes

Rollback is best-effort and intentionally honest:

```powershell
.\Invoke-WinDeepDebloat.ps1 -Rollback "$env:ProgramData\WinDeepDebloat\Logs\run-20260519-120000.json"
```

Registry, service, scheduled task, optional feature, browser policy, and Git config rollback can be automated when the original state was captured. Removed apps and provisioned packages often need Microsoft Store, WinGet, or original package media.

## Safety Defaults

The project protects core Windows components by default, including Defender, firewall, Windows Update engine, Store/App Installer/WinGet, BITS, activation, recovery, drivers, networking, audio, input, Bluetooth, biometrics, printing, and hardware utilities.

Some changes are intentionally opt-in because they can surprise people:

- hibernation removal
- reserved-storage disablement
- previous Windows install cleanup
- OneDrive or WinGet app removal
- BitLocker auto-encryption prevention
- WSL/Sandbox enablement
- MaxSpace service trimming
- browser replacement
- developer app installation

## Validation

On Windows with PowerShell 5.1+:

```powershell
.\tests\Test-Manifest.ps1
```

With PSScriptAnalyzer installed:

```powershell
Invoke-ScriptAnalyzer -Path .\Invoke-WinDeepDebloat.ps1,.\Start-WindowsDebloatedCanary.ps1 -Recurse
```

GitHub Actions runs manifest, status catalog, and PowerShell parse validation on `windows-latest`.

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

This project changes Windows settings, packages, services, scheduled tasks, optional features, browser defaults, and cleanup state depending on the options you choose. Always preview first, keep restore points enabled for apply runs, and test Alpha/Beta features on disposable machines before relying on a profile for daily systems.
