# Contributing to Windows Debloated Canary

Thank you for your interest in contributing. This project is a **canary** — an active testing ground for Windows debloat features before they are promoted to a stable release. That shapes how contributions work.

---

## Table of Contents

- [Understanding the canary model](#understanding-the-canary-model)
- [Feature maturity labels](#feature-maturity-labels)
- [Ways to contribute](#ways-to-contribute)
- [Adding a test feature](#adding-a-test-feature)
- [Development setup](#development-setup)
- [Running tests locally](#running-tests-locally)
- [Pull request process](#pull-request-process)
- [Reporting bugs](#reporting-bugs)
- [Code style](#code-style)

---

## Understanding the canary model

Windows Debloated Canary deliberately ships **Alpha** and **Beta** features alongside **Stable** ones. Every capability carries a maturity label so testers know what to expect. The goal is:

1. Test new debloat ideas safely on disposable machines.
2. Gather real-world feedback before promoting to stable.
3. Keep all changes auditable, reversible, and manifest-driven.

**Alpha features are expected to have rough edges.** If you find one, that is a feature, not a failure — open an issue and help us harden it.

---

## Feature maturity labels

| Label | Meaning |
|---|---|
| **Stable** | Validated on supported Windows 10/11 builds. CI-covered. |
| **Beta** | Working, but behavior may vary by Windows build or edition. Preview before applying. |
| **Alpha** | Experimental. Use dry-run reports and disposable machines. |
| **Unreleased** | Tracked in the project but not yet automated. |

Labels live in `config/feature-status.json` and are validated by CI on every push.

---

## Ways to contribute

- **Test a canary feature** — run it on a fresh VM and report back via a canary feedback issue.
- **Improve an Alpha or Beta feature** — harden edge cases, add rollback data, improve error messages.
- **Add a new debloat action** — add an entry to `config/actions.json` or a new manifest.
- **Add a Fix Issues card** — add a one-click Windows fix to the `$script:FixItems` array in `Start-WindowsDebloatedCanary.ps1`.
- **Improve documentation** — README, Safety Notes tab, CLI help text.
- **Fix a bug** — see open issues labeled `bug`.
- **Report a bug** — open a bug report issue.

---

## Adding a test feature

New features should start at **Alpha**. The lifecycle is:

```
Alpha  →  (testing + feedback)  →  Beta  →  (validation + CI)  →  Stable
```

### 1. Add the action to a manifest

Native actions go in `config/actions.json`. Each action needs these required fields:

```json
{
  "id": "unique.action.id",
  "category": "Privacy",
  "description": "Human-readable description of what this does",
  "risk": "Low",
  "defaultProfiles": ["Balanced"],
  "type": "RegistryDword",
  "requiresAdmin": true,
  "osSupport": ["Windows10", "Windows11"],
  "rebootRequired": false,
  "path": "HKLM:\\Software\\...",
  "name": "ValueName",
  "value": 0
}
```

Valid action types: `RegistryDword`, `RegistryString`, `RegistryDwordSet`, `RegistryStringSet`, `RegistryOperations`, `ServiceStartup`, `ServiceStartupSet`, `ScheduledTaskDisableSet`, `OptionalFeatureEnable`, `OptionalFeatureDisable`, `OptionalFeatureEnableSet`, `OptionalFeatureDisableSet`.

### 2. Register the feature in the status catalog

Add an entry to `config/feature-status.json`:

```json
{
  "id": "your.feature.id",
  "name": "Human-readable feature name",
  "status": "Alpha",
  "area": "Privacy",
  "summary": "One sentence: what this feature does and any important caveats."
}
```

Start at `Alpha`. CI validates that all required status fields are present and all status values are valid.

### 3. Run validation locally

```powershell
.\tests\Test-Manifest.ps1
```

This must pass before opening a PR.

### 4. Test with dry-run first

```powershell
.\Invoke-WinDeepDebloat.ps1 -RunDefaults -DryRunReport "$env:TEMP\test-preview.json"
```

Review the JSON report and confirm your action appears correctly. Then test on a disposable VM before submitting.

---

## Development setup

Requirements:
- Windows 10 build 19041+ or Windows 11 (for full testing)
- PowerShell 5.1 or later
- Git

Optional (for CI parity):
- PSScriptAnalyzer: `Install-Module PSScriptAnalyzer -Scope CurrentUser`

Clone the repo:

```powershell
git clone https://github.com/Mykola-08/windows-debloated-canary.git
cd windows-debloated-canary
```

---

## Running tests locally

```powershell
# Manifest and script validation (requires PowerShell 5.1+)
.\tests\Test-Manifest.ps1

# PowerShell lint (requires PSScriptAnalyzer)
Invoke-ScriptAnalyzer -Path .\Invoke-WinDeepDebloat.ps1,.\Start-WindowsDebloatedCanary.ps1

# Dry-run preview — writes a JSON plan, makes zero changes
.\Invoke-WinDeepDebloat.ps1 -RunDefaults -DryRunReport "$env:TEMP\wdc-preview.json"
```

CI runs `Test-Manifest.ps1` on `windows-latest` for every push and pull request.

---

## Pull request process

1. **Fork** the repository and create a branch from `main`.
2. **Name your branch** descriptively: `feature/disable-copilot-recall`, `fix/category-checkbox-bug`, `alpha/new-cleanup-action`.
3. **Run `.\tests\Test-Manifest.ps1`** and ensure it passes.
4. **Test with dry-run** on at least one Windows version.
5. **Open the PR** using the pull request template.
6. **Mark it as Draft** until you are ready for review.
7. **CI must pass** before merge. The validate workflow runs on every push to a PR.
8. **One approval required** for merge to `main`.

### What makes a good PR

- Includes a dry-run JSON snippet showing the new action in action.
- Notes which Windows versions were tested.
- Adds or updates the `config/feature-status.json` entry.
- Does not expand scope beyond what the PR title describes.
- Does not remove existing rollback data or protected-component entries without a clear reason.

---

## Reporting bugs

Use the **Bug report** issue template. Include:

- Windows version and build number (`winver`)
- PowerShell version (`$PSVersionTable.PSVersion`)
- The exact command you ran or the GUI option you selected
- The dry-run JSON report if available (from `$env:TEMP\wdc-preview.json` or your `LogPath`)
- What you expected vs. what happened

---

## Code style

- **PowerShell**: Follow the existing indentation (4 spaces). Use `Set-StrictMode -Version Latest` and `$ErrorActionPreference = 'Stop'` at script scope. Prefer named parameters over positional.
- **JSON manifests**: 2-space indent. Arrays of one item still use array syntax.
- **Commit messages**: Imperative present tense. `Add rollback support for ScheduledTask actions`, not `Added rollback support`.
- **No silent failures**: If an action can fail, log it with `Add-ActionLog`. Do not swallow errors that affect rollback data.
- **Canary-safe defaults**: New switches default to `$false`. New profiles default to `Custom`. Opt-in, not opt-out.

---

By contributing you agree that your changes will be released under the [MIT License](LICENSE) that covers this project.
