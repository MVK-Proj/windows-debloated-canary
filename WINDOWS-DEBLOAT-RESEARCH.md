# Windows Deep Debloat Research Notes

These notes explain the implementation choices in `Invoke-WinDeepDebloat.ps1`.

## Design Principles

- Use supported Windows interfaces first: registry policy keys, AppX cmdlets, DISM optional feature commands, scheduled task cmdlets, service cmdlets, WinGet, and native cleanup tools.
- Inventory before and after every run so the user can see what changed.
- Treat removals differently from toggles. Registry/service/task/Git changes can usually be rolled back directly; AppX and provisioned package removals often require Microsoft Store, WinGet, or the original package source.
- Keep a protected list for components that should not be disabled by default: Defender, firewall, Windows Update, Store/App Installer/WinGet, BITS, activation, recovery, driver installation, networking, audio, input, Bluetooth, biometrics, printing, and vendor hardware controls.

## High-Confidence Targets

The default app list focuses on consumer and promotional packages: Clipchamp, Bing content apps, Solitaire, Feedback Hub, Office Hub, Phone Link, Teams consumer, Xbox/WebExperience packages, media/news/weather apps, social apps, streaming apps, game promos, and common OEM trialware package names.

The default privacy and suggested-content controls reduce:

- diagnostic data and telemetry opt-in prompts
- advertising ID and targeted content
- activity history publishing/uploading
- consumer features and Content Delivery Manager suggestions
- Spotlight tips on lock screen/desktop surfaces
- Bing/web search, Cortana, Search Highlights, Store suggestions, and Start recommendations
- Edge and Brave promotional, shopping, sidebar, news, crypto, wallet, VPN, rewards, and AI surfaces

## AI Features

The manifest includes toggles for Copilot, Recall/AI data analysis policy surfaces, Click to Do policy surfaces, WSAIFabricSvc startup behavior, Edge AI controls, and best-effort Notepad/Paint AI local settings. These areas change quickly across Windows 11 builds, so they are intentionally implemented as idempotent settings that skip harmlessly when unsupported.

## RAM And Space

Balanced avoids disabling core performance services because the effect is machine-dependent. `MaxSpace` can set Windows Search and SysMain to Manual, remove heavier AppX packages, disable optional legacy features, and combine cleanup switches such as hibernation and reserved storage disablement.

The cleanup path uses temp cleanup and DISM component cleanup by default, with previous Windows install cleanup only behind `-CleanupPreviousWindowsInstall`.

## Default User And Sysprep

`-Sysprep` loads `C:\Users\Default\NTUSER.DAT` under a temporary `HKU` hive and maps `HKCU:` actions there. This makes new accounts inherit user-scoped Explorer, Start/Search, taskbar, browser, and privacy defaults.

`-TargetUser` maps `HKCU:` actions to an already-loaded user hive by SID. It does not load arbitrary user hives because doing that safely requires profile path and lock handling.

## Git Defaults

`-ApplyGitConfig` sets practical Windows Git defaults without overwriting existing values unless `-ForceGitConfig` is present:

- `core.autocrlf=false`
- `core.safecrlf=warn`
- `core.longpaths=true`
- `credential.helper=manager`
- `fetch.prune=true`
- `pull.rebase=false`
- `init.defaultBranch=main`
- `rerere.enabled=true`
- `maintenance.auto=true`
- concise status/log aliases

## Known Limits

- Start menu pin removal/replacement is intentionally conservative because Windows 11 stores pins in build-specific formats. The tool disables recommendations and app suggestions, and it removes provisioned app sources so unwanted pins are less likely to return.
- Some AI and browser policy names are build/app-version sensitive. The tool records skipped or no-op actions instead of failing the whole run.
- Rollback cannot magically restore removed provisioned packages without a package source.
