## What this PR does

<!-- One paragraph: what changes and why. -->

## Type of change

- [ ] Bug fix
- [ ] New Alpha/Beta feature or action
- [ ] Feature maturity promotion (Alpha → Beta, Beta → Stable)
- [ ] Fix Issues tab — new Windows fix card
- [ ] Documentation or README update
- [ ] CI / validation improvement
- [ ] Other (describe below)

## Manifest and status changes

- [ ] Added / modified entries in `config/actions.json` or `config/actions.win11debloat.json`
- [ ] Added / modified entry in `config/feature-status.json`
- [ ] No manifest changes

<!-- If you added a feature, paste the feature-status.json entry here: -->

```json

```

## Testing

**Windows version(s) tested:**
- [ ] Windows 10 (build: ___)
- [ ] Windows 11 (build: ___)
- [ ] Not tested on real Windows (explain why below)

**Dry-run preview checked:**
- [ ] Yes — `.\Invoke-WinDeepDebloat.ps1 -RunDefaults -DryRunReport $env:TEMP\preview.json` ran without errors
- [ ] N/A (no engine changes)

**Validation passed:**
- [ ] `.\tests\Test-Manifest.ps1` passes locally

<!-- Paste a short excerpt from the dry-run JSON showing your action, or attach the file: -->

```json

```

## Rollback notes

<!-- Does this change capture enough before-state for rollback? If not, explain what manual recovery looks like. -->

## Checklist

- [ ] Branch is named descriptively (`feature/...`, `fix/...`, `alpha/...`)
- [ ] Commit messages use imperative present tense
- [ ] No new protected components removed or safety defaults loosened without explanation
- [ ] PR is marked **Draft** until ready for review
