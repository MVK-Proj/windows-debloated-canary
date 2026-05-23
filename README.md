<div align="center">

# Windows Debloated Canary

**A polished Windows 10/11 debloat tool with a native WPF GUI, manifest-driven engine, dry-run previews, and rollback logging.**

[![Validate](https://github.com/Mykola-08/windows-debloated-canary/actions/workflows/validate.yml/badge.svg)](https://github.com/Mykola-08/windows-debloated-canary/actions/workflows/validate.yml)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-0078D4?logo=windows&logoColor=white)](https://github.com/Mykola-08/windows-debloated-canary)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)](https://github.com/Mykola-08/windows-debloated-canary)
[![License](https://img.shields.io/badge/license-MIT-16a34a)](LICENSE)
[![Version](https://img.shields.io/badge/version-v0.1.1-d97706)](RELEASE_NOTES.md)
[![Status](https://img.shields.io/badge/build-canary-dc2626)](RELEASE_NOTES.md)

</div>

---

## One-line Install

Open an **elevated PowerShell** window and run:

```powershell
irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1 | iex
```

The installer checks your Windows build and PowerShell version, downloads the latest release (via `git clone` or ZIP fallback), verifies the scripts, and offers to launch the GUI.

> **Always run a dry-run preview before applying any changes.** The GUI's *Preview dry run* button does this for you.

---

## What It Does

Windows Debloated Canary is a **safe, auditable, reversible** Windows cleanup tool. It does not run hidden one-liners — it reads **JSON manifests**, writes a **JSON report** of every action, and can **roll back** most changes from that report.

| Capability | What You Get |
|---|---|
| **Native WPF GUI** | Polished Windows 10/11 look with accent-colored buttons, status badges, and a dark command preview. |
| **Dry-run first** | See every planned action as a JSON report before a single setting changes. |
| **Manifest engine** | Registry, service, scheduled task, optional feature, and cleanup actions all come from auditable JSON files. |
| **Rollback logs** | Every apply run records before-state so most changes can be reversed with one command. |
| **Feature maturity** | Every capability is labeled Stable, Beta, Alpha, or Unreleased — no surprises. |
| **Protected components** | Defender, firewall, Windows Update, WinGet, drivers, audio, networking and more are always off-limits. |

### What It Is Not

- Not a blind "nuke everything" script
- Not a forced Edge remover
- Not a bypass for Windows current-user default-browser protections
- Not a guarantee that all app removals can be reversed automatically

---

## Quick Start

### GUI (recommended)

```powershell
# From an elevated PowerShell:
Set-ExecutionPolicy -Scope Process Bypass -Force
.\Start-WindowsDebloatedCanary.ps1
```

Or just double-click **`Start-WindowsDebloatedCanary.bat`**.

The GUI lets you pick a profile, select options, preview the generated command, and apply with one click. Every option shows a **Stable / Beta / Alpha** badge so you always know the maturity level.

### CLI

```powershell
# Preview — writes a JSON plan, makes zero changes:
.\Invoke-WinDeepDebloat.ps1 -RunDefaults -DryRunReport .\preview.json

# Apply balanced defaults with a restore point:
.\Invoke-WinDeepDebloat.ps1 -RunDefaults -RestorePoint

# List all feature maturity labels:
.\Invoke-WinDeepDebloat.ps1 -ListStatus

# Explain a feature or category:
.\Invoke-WinDeepDebloat.ps1 -Explain browser.replacement
.\Invoke-WinDeepDebloat.ps1 -Explain DisableEdgeAI

# Roll back from a previous run report:
.\Invoke-WinDeepDebloat.ps1 -Rollback "$env:ProgramData\WinDeepDebloat\Logs\run-20260519-120000.json"
```

---

## Install Script Options

```powershell
# Install to a custom path:
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -Path "C:\Tools\WDC"

# Install and launch the GUI immediately:
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -LaunchGui

# Silent install with no prompts:
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -NoPrompts -LaunchGui

# Install from a specific branch:
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -Branch dev
```

---

## The GUI

The GUI in `Start-WindowsDebloatedCanary.ps1` is designed to feel like a real Windows utility:

- **Accent-styled primary button** — Windows blue (`#0078D4`) with hover/press states
- **Rounded-corner buttons** — consistent with Windows 11 design language
- **Color-coded status badges** — green Stable, amber Beta, red Alpha, gray Unreleased — on every option
- **Dark terminal command box** — shows the exact `powershell.exe` command the GUI will run, always visible
- **Live status dot** — footer indicator turns green/amber/red as operations complete
- **System colors throughout** — follows the host light or dark Windows theme automatically
- **Standard WPF controls** — `TabControl`, `GroupBox`, `CheckBox`, `ComboBox`, `ListView` with native keyboard and focus behavior

### GUI Tabs

| Tab | Purpose |
|---|---|
| **Run** | Build a reproducible CLI command. Choose a profile, browser, categories, risk-gated options, and developer apps. The command updates live. |
| **Feature Status** | Every tracked capability with a colored badge, area, feature name, and summary. Sortable. |
| **Safety Notes** | Rollback expectations, browser behavior, protected components, and what to do before applying. |

---

## Profiles

| Profile | Use Case |
|---|---|
| **Balanced** | Default cleanup and privacy pass with safer defaults. Good starting point for most machines. |
| **Privacy** | More aggressive privacy-oriented settings where actions are already modeled. |
| **Gaming** | Reduces distractions while preserving gaming-critical services. |
| **MaxSpace** | More aggressive app and storage reduction. Preview carefully. |
| **Custom** | Runs only the feature IDs or custom manifests you explicitly select. |

`-RunDefaults` and `-RunDefaultsLite` always use the Balanced profile. `-RunDefaultsLite` skips app removal.

---

## Feature Areas

| Area | What It Covers | Maturity |
|---|---|---|
| Apps | AppX/provisioned package removal and optional WinGet uninstall list. | Beta / Alpha |
| Privacy | Telemetry, advertising ID, activity history, location, suggestions, policies. | Beta |
| AI | Copilot, Recall, Click to Do, Paint/Notepad/Edge AI switches. | Beta |
| System | Safe Windows system policy and service adjustments. | Stable / Beta |
| WindowsUpdate | Update behavior and delivery optimization settings. | Beta |
| Appearance | Dark mode, animations, transparency, lock screen, Spotlight. | Beta |
| StartSearch | Start, Search, recommendations, taskbar search, Store suggestions. | Beta |
| Taskbar | Task View, chat/widgets, combine modes, alignment. | Beta |
| FileExplorer | Folders, extensions, drive letters, context menu, launch target. | Beta |
| Multitasking | Snap, Alt+Tab, window behavior. | Beta |
| Browsers | Browser install/default associations, Edge prompt/background policies. | Beta |
| Cleanup | Temp cleanup, DISM component cleanup, hibernation, reserved storage, Windows.old. | Stable / Alpha |
| Startup | Removes known safe startup run-key entries. | Beta |
| Git | Optional developer-friendly global Git defaults. | Stable |
| DevApps | Optional developer app installer flow via WinGet/npm. | Alpha |

---

## Feature Maturity

Every option in the GUI and CLI carries one of four labels. The labels are stored in `config/feature-status.json` and validated by CI.

| Label | Meaning |
|---|---|
| **Stable** | Covered by validation and expected to behave consistently on supported Windows 10/11 builds. |
| **Beta** | Implemented and available, but Windows build, edition, or package state can vary. Preview first. |
| **Alpha** | Experimental canary functionality. Use dry-run reports and disposable machines. |
| **Unreleased** | Tracked in the project but not automated yet. |

---

## Browser Replacement

Nothing installs until you approve it. The supported catalog includes Chrome, Brave, Firefox, Vivaldi, Opera, Arc, Edge, and none.

```powershell
# Interactive browser offer:
.\Invoke-WinDeepDebloat.ps1 -OfferBrowserReplacement

# Non-interactive with all browser options:
.\Invoke-WinDeepDebloat.ps1 -PreferredBrowser brave -SetDefaultBrowser -DisableEdgeBackground -DisableEdgePrompts

# List available browsers:
.\Invoke-WinDeepDebloat.ps1 -ListBrowsers
```

Windows protects current-user default browser changes with hash validation. This tool:

- Installs the selected browser through WinGet when approved
- Imports default app associations for new users with `-SetDefaultBrowser`
- Opens **Settings > Apps > Default apps** for current-user confirmation when needed
- Optionally disables Edge background mode, startup boost, first-run prompts, and desktop shortcuts
- Does **not** force-remove Edge by default

---

## Developer App Setup

Developer apps are Alpha and always opt-in. They never run during ordinary debloat unless you select them in the GUI or CLI.

```powershell
# Interactive offer:
.\Invoke-WinDeepDebloat.ps1 -OfferDevApps

# Select specific apps:
.\Invoke-WinDeepDebloat.ps1 -OfferDevApps -DevApps git,nodejs-lts,github-cli,vscode,python,cursor,codex-cli
```

Current catalog: **Git**, **Node.js LTS**, **GitHub CLI**, **Visual Studio Code**, **Python**, **Cursor**, **OpenAI Codex CLI**, **Claude Desktop**, **GitHub Desktop**, **Google Antigravity**, Codex Desktop (manual).

---

## Reports and Rollback

Every apply run writes a JSON report to `$env:ProgramData\WinDeepDebloat\Logs`. Reports include:

- Before/after inventory
- Every action, skip, failure, and reboot requirement
- Rollback data for registry, services, scheduled tasks, optional features, browser policy, Git config
- Manual recovery notes for app removals and protected browser defaults

```powershell
# Roll back from a run report:
.\Invoke-WinDeepDebloat.ps1 -Rollback "$env:ProgramData\WinDeepDebloat\Logs\run-20260519-120000.json"
```

> Registry, service, scheduled task, optional feature, browser policy, and Git config changes can be rolled back automatically when the original state was captured. Removed apps often need the Microsoft Store, WinGet, or original package media to reinstall.

---

## Safety Defaults

The following are **always protected** from modification:

Defender · Firewall · Windows Update engine · Store / App Installer / WinGet · BITS · Activation · Recovery · Drivers · Networking · Audio · Input devices · Bluetooth · Biometrics · Printing · Hardware utilities

The following are **intentionally opt-in** because they can surprise people:

- Hibernation removal
- Reserved-storage disablement
- Previous Windows install cleanup
- OneDrive or WinGet app removal
- BitLocker auto-encryption prevention
- WSL / Windows Sandbox enablement
- MaxSpace service trimming
- Browser replacement
- Developer app installation

---

## Validation

On Windows with PowerShell 5.1+:

```powershell
.\tests\Test-Manifest.ps1
```

With PSScriptAnalyzer:

```powershell
Invoke-ScriptAnalyzer -Path .\Invoke-WinDeepDebloat.ps1,.\Start-WindowsDebloatedCanary.ps1
```

GitHub Actions runs manifest, status catalog, and PowerShell parse validation on `windows-latest` for every push and pull request.

---

## Repository Layout

```
windows-debloated-canary/
├── Start-WindowsDebloatedCanary.ps1   # Polished WPF GUI launcher
├── Start-WindowsDebloatedCanary.bat   # Double-click entry point
├── Invoke-WinDeepDebloat.ps1          # Manifest-driven debloat engine
├── Install.ps1                        # One-liner installer
├── config/
│   ├── actions.json                   # Native action manifest
│   ├── actions.win11debloat.json      # Imported Win11Debloat actions
│   ├── apps.win11debloat.json         # Imported app list
│   ├── features.win11debloat.json     # Imported feature metadata
│   ├── browsers.json                  # Browser catalog
│   ├── dev-apps.json                  # Developer app catalog
│   ├── feature-status.json            # Maturity labels (validated by CI)
│   └── protected-components.json      # Always-protected component list
├── tests/
│   └── Test-Manifest.ps1              # Manifest and status validation
└── tools/
    └── Import-Win11DebloatData.ps1    # Regenerate imported manifests
```

---

## Upstream Attribution

This project imports app metadata, feature metadata, registry behavior, and default settings from **[Raphire's Win11Debloat](https://github.com/Raphire/Win11Debloat)** (MIT license). Win11Debloat is an excellent project that provides the underlying Windows cleanup intelligence.

- [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat)
- [Win11Debloat Wiki](https://github.com/Raphire/Win11Debloat/wiki/)
- [Default Settings](https://github.com/Raphire/Win11Debloat/wiki/Default-Settings)
- [Automation Guide](https://github.com/Raphire/Win11Debloat/wiki/Automation)

To regenerate imported manifests from the local upstream snapshot:

```powershell
.\tools\Import-Win11DebloatData.ps1
```

---

## Canary Warning

> This project changes Windows settings, packages, services, scheduled tasks, optional features, browser defaults, and cleanup state depending on the options you choose.
>
> **Always preview first.** Keep restore points enabled for apply runs. Test Alpha and Beta features on disposable machines before relying on any profile for a daily system.

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the full guide: how to add a test feature, the Alpha → Beta → Stable lifecycle, PR requirements, and how to report bugs.

| | |
|---|---|
| **Test feedback** | Open a [Canary test feedback](https://github.com/Mykola-08/windows-debloated-canary/issues/new?template=canary_test_feedback.yml) issue after testing an Alpha or Beta feature. |
| **Bug reports** | Open a [Bug report](https://github.com/Mykola-08/windows-debloated-canary/issues/new?template=bug_report.yml) issue. Include the dry-run JSON if available. |
| **Feature requests** | Open a [Feature request](https://github.com/Mykola-08/windows-debloated-canary/issues/new?template=feature_request.yml) issue. |
| **Security issues** | Report privately via [GitHub Security Advisories](https://github.com/Mykola-08/windows-debloated-canary/security/advisories/new). |

---

<div align="center">

MIT License · Built on [Win11Debloat](https://github.com/Raphire/Win11Debloat) · Windows 10 / 11

</div>
