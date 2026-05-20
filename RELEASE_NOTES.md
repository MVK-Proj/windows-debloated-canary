# Release Notes

## v0.1.1 - Native Windows GUI and Feature Status

- Reworked the GUI to use standard Windows WPF controls, system colors, Segoe UI, the normal Windows title bar, tabs, group boxes, and native button/input behavior.
- Added `config/feature-status.json` with Stable, Beta, Alpha, and Unreleased maturity labels.
- Added a GUI Feature Status tab and maturity labels for core, browser, risk-gated, category, and developer app options.
- Added `-ListStatus` and richer `-Explain` output in the CLI.
- Expanded the README with native GUI expectations, feature maturity definitions, profile behavior, feature areas, safety defaults, and rollback expectations.
- Extended validation to check the status catalog and GUI script parse coverage.

## v0.1.0 - Windows Debloated Canary

Initial public canary release.

- Added a native PowerShell/WPF GUI launcher for building preview and apply runs.
- Kept the manifest-driven debloat engine with dry-run reports, rollback logs, and imported Win11Debloat metadata.
- Added browser replacement options with Chrome as the default recommendation.
- Added opt-in developer app setup for Git, Node.js LTS, GitHub CLI, VS Code, Python, Cursor, Codex CLI, and related tools.
- Added GitHub Actions validation for manifests and PowerShell parsing.
- Documented safety defaults, rollback behavior, upstream attribution, and tester-focused workflows.

This is a canary: review dry-run reports before applying changes to a real Windows install.
