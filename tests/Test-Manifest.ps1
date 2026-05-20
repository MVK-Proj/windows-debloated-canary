#requires -version 5.1
[CmdletBinding()]
param(
    [string]$Root = (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path))
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$manifestPath = Join-Path $Root 'config/actions.json'
$importedManifestPath = Join-Path $Root 'config/actions.win11debloat.json'
$importedAppsPath = Join-Path $Root 'config/apps.win11debloat.json'
$importedFeaturesPath = Join-Path $Root 'config/features.win11debloat.json'
$importedDefaultsPath = Join-Path $Root 'config/defaults.win11debloat.json'
$browsersPath = Join-Path $Root 'config/browsers.json'
$protectedPath = Join-Path $Root 'config/protected-components.json'
$devAppsPath = Join-Path $Root 'config/dev-apps.json'
$featureStatusPath = Join-Path $Root 'config/feature-status.json'
$scriptPath = Join-Path $Root 'Invoke-WinDeepDebloat.ps1'
$guiScriptPath = Join-Path $Root 'Start-WindowsDebloatedCanary.ps1'

foreach ($path in @($manifestPath, $importedManifestPath, $importedAppsPath, $importedFeaturesPath, $importedDefaultsPath, $browsersPath, $protectedPath, $devAppsPath, $featureStatusPath, $scriptPath, $guiScriptPath)) {
    if (-not (Test-Path $path)) {
        throw "Missing required file: $path"
    }
}

$manifest = Get-Content -Path $manifestPath -Raw | ConvertFrom-Json
$importedManifest = Get-Content -Path $importedManifestPath -Raw | ConvertFrom-Json
$importedApps = Get-Content -Path $importedAppsPath -Raw | ConvertFrom-Json
$importedFeatures = Get-Content -Path $importedFeaturesPath -Raw | ConvertFrom-Json
$importedDefaults = Get-Content -Path $importedDefaultsPath -Raw | ConvertFrom-Json
$browsers = Get-Content -Path $browsersPath -Raw | ConvertFrom-Json
$protected = Get-Content -Path $protectedPath -Raw | ConvertFrom-Json
$devApps = Get-Content -Path $devAppsPath -Raw | ConvertFrom-Json
$featureStatus = Get-Content -Path $featureStatusPath -Raw | ConvertFrom-Json

if ($manifest.schemaVersion -ne 1 -or $importedManifest.schemaVersion -ne 1 -or $featureStatus.schemaVersion -ne 1) {
    throw 'Unsupported manifest schemaVersion.'
}

$ids = @{}
$required = @('id', 'category', 'description', 'risk', 'defaultProfiles', 'type', 'requiresAdmin', 'osSupport', 'rebootRequired')
$validProfiles = @('Balanced', 'Privacy', 'Gaming', 'MaxSpace', 'Custom')
$validOs = @('Windows10', 'Windows11')
$validStatuses = @('Stable', 'Beta', 'Alpha', 'Unreleased')

foreach ($action in @($manifest.actions) + @($importedManifest.actions)) {
    foreach ($name in $required) {
        if (-not ($action.PSObject.Properties.Name -contains $name)) {
            throw "Action is missing '$name': $($action | ConvertTo-Json -Compress)"
        }
    }

    if ($ids.ContainsKey($action.id)) {
        throw "Duplicate action id: $($action.id)"
    }
    $ids[$action.id] = $true

    foreach ($profile in @($action.defaultProfiles)) {
        if ($validProfiles -notcontains $profile) {
            throw "Invalid profile '$profile' in $($action.id)"
        }
    }

    foreach ($os in @($action.osSupport)) {
        if ($validOs -notcontains $os) {
            throw "Invalid osSupport '$os' in $($action.id)"
        }
    }

    switch -Regex ($action.type) {
        '^Registry(Dword|String)$' {
            foreach ($field in @('path', 'name', 'value')) {
                if (-not ($action.PSObject.Properties.Name -contains $field)) {
                    throw "$($action.id) missing $field"
                }
            }
        }
        '^Registry(Dword|String)Set$' {
            if (-not ($action.PSObject.Properties.Name -contains 'path') -or -not ($action.PSObject.Properties.Name -contains 'values')) {
                throw "$($action.id) missing path/values"
            }
        }
        '^RegistryOperations$' {
            if (-not ($action.PSObject.Properties.Name -contains 'operations')) {
                throw "$($action.id) missing operations"
            }
            if ($action.PSObject.Properties.Name -contains 'sourceRegFile') {
                $sourceRegFile = Join-Path $Root "Win11Debloat-master/Regfiles/$($action.sourceRegFile)"
                if (-not (Test-Path $sourceRegFile)) {
                    throw "$($action.id) source regfile missing: $sourceRegFile"
                }
            }
            foreach ($operation in @($action.operations)) {
                if (-not ($operation.PSObject.Properties.Name -contains 'operation') -or -not ($operation.PSObject.Properties.Name -contains 'keyPath')) {
                    throw "$($action.id) has malformed registry operation"
                }
                if ($operation.operation -eq 'SetValue' -and @('DWord', 'QWord', 'String', 'Binary') -notcontains $operation.valueType) {
                    throw "$($action.id) has unsupported registry value type '$($operation.valueType)'"
                }
            }
        }
        '^ServiceStartup$' {
            foreach ($field in @('name', 'startupType')) {
                if (-not ($action.PSObject.Properties.Name -contains $field)) {
                    throw "$($action.id) missing $field"
                }
            }
        }
        '^ServiceStartupSet$' {
            foreach ($field in @('services', 'startupType')) {
                if (-not ($action.PSObject.Properties.Name -contains $field)) {
                    throw "$($action.id) missing $field"
                }
            }
        }
        '^ScheduledTaskDisableSet$' {
            if (-not ($action.PSObject.Properties.Name -contains 'tasks')) {
                throw "$($action.id) missing tasks"
            }
        }
        '^OptionalFeature(Enable|Disable)$' {
            if (-not ($action.PSObject.Properties.Name -contains 'name')) {
                throw "$($action.id) missing name"
            }
        }
        '^OptionalFeature(Enable|Disable)Set$' {
            if (-not ($action.PSObject.Properties.Name -contains 'features')) {
                throw "$($action.id) missing features"
            }
        }
        default {
            throw "Unsupported action type '$($action.type)' in $($action.id)"
        }
    }
}

if (-not @($protected.appxPatterns).Count -or -not @($protected.services).Count) {
    throw 'Protected component lists must not be empty.'
}

$importedFeatureIds = @{}
foreach ($feature in @($importedFeatures.features)) {
    $importedFeatureIds[$feature.featureId] = $true
}
foreach ($setting in @($importedDefaults.settings)) {
    if ($setting.Value -and -not $importedFeatureIds.ContainsKey($setting.Name)) {
        throw "Default setting has no imported feature metadata: $($setting.Name)"
    }
}
$actionFeatureIds = @{}
foreach ($action in @($importedManifest.actions)) {
    if ($action.PSObject.Properties.Name -contains 'featureId') { $actionFeatureIds[$action.featureId] = $true }
}
$nonRegistryDefaults = @('CreateRestorePoint', 'DisableStoreSearchSuggestions')
foreach ($setting in @($importedDefaults.settings | Where-Object { $_.Value })) {
    if (-not $actionFeatureIds.ContainsKey($setting.Name) -and $nonRegistryDefaults -notcontains $setting.Name) {
        throw "Default setting has no imported action or explicit special handler: $($setting.Name)"
    }
}
foreach ($app in @($importedApps.apps | Where-Object { $_.selectedByDefault })) {
    if ([string]::IsNullOrWhiteSpace($app.appId)) {
        throw "Imported default app missing appId: $($app | ConvertTo-Json -Compress)"
    }
}

$devAppIds = @{}
foreach ($app in $devApps.apps) {
    foreach ($name in @('id', 'name', 'description', 'defaultSelected', 'installType')) {
        if (-not ($app.PSObject.Properties.Name -contains $name)) {
            throw "Dev app is missing '$name': $($app | ConvertTo-Json -Compress)"
        }
    }
    if ($devAppIds.ContainsKey($app.id)) {
        throw "Duplicate dev app id: $($app.id)"
    }
    $devAppIds[$app.id] = $true
    if ($app.installType -eq 'winget' -and -not ($app.PSObject.Properties.Name -contains 'wingetId')) {
        throw "Dev app '$($app.id)' missing wingetId"
    }
    if ($app.installType -eq 'npm' -and -not ($app.PSObject.Properties.Name -contains 'npmPackage')) {
        throw "Dev app '$($app.id)' missing npmPackage"
    }
}

$browserIds = @{}
foreach ($browser in $browsers.browsers) {
    foreach ($name in @('id', 'name', 'description', 'installType')) {
        if (-not ($browser.PSObject.Properties.Name -contains $name)) {
            throw "Browser is missing '$name': $($browser | ConvertTo-Json -Compress)"
        }
    }
    if ($browserIds.ContainsKey($browser.id)) {
        throw "Duplicate browser id: $($browser.id)"
    }
    $browserIds[$browser.id] = $true
}
if (-not $browserIds.ContainsKey($browsers.defaultBrowser)) {
    throw "Default browser '$($browsers.defaultBrowser)' is not in browsers catalog."
}

foreach ($statusName in $validStatuses) {
    if (-not ($featureStatus.statuses.PSObject.Properties.Name -contains $statusName)) {
        throw "feature-status.json is missing status definition '$statusName'."
    }
}
foreach ($name in @('nativeActions', 'importedWin11DebloatActions', 'importedWin11DebloatFeatures', 'importedApps', 'browsers', 'developerApps')) {
    if (-not ($featureStatus.defaults.PSObject.Properties.Name -contains $name)) {
        throw "feature-status.json defaults missing '$name'."
    }
    if ($validStatuses -notcontains $featureStatus.defaults.$name) {
        throw "feature-status.json default '$name' has invalid status '$($featureStatus.defaults.$name)'."
    }
}
$statusIds = @{}
foreach ($feature in @($featureStatus.features)) {
    foreach ($name in @('id', 'name', 'status', 'area', 'summary')) {
        if (-not ($feature.PSObject.Properties.Name -contains $name)) {
            throw "Status feature is missing '$name': $($feature | ConvertTo-Json -Compress)"
        }
    }
    if ($statusIds.ContainsKey($feature.id)) {
        throw "Duplicate status feature id: $($feature.id)"
    }
    $statusIds[$feature.id] = $true
    if ($validStatuses -notcontains $feature.status) {
        throw "Status feature '$($feature.id)' has invalid status '$($feature.status)'."
    }
}
foreach ($requiredStatus in @('gui.launcher', 'engine.manifest-actions', 'engine.dry-run', 'engine.rollback', 'win11debloat.imported-actions', 'apps.appx-removal', 'browser.replacement', 'devapps.install', 'start-menu.binary-pins', 'edge.force-removal')) {
    if (-not $statusIds.ContainsKey($requiredStatus)) {
        throw "Required status feature missing: $requiredStatus"
    }
}

foreach ($path in @($scriptPath, $guiScriptPath)) {
    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) {
        $messages = $parseErrors | ForEach-Object { "$($_.Extent.StartLineNumber): $($_.Message)" }
        throw "PowerShell parse errors in $path`n$($messages -join "`n")"
    }
}

Write-Host "Manifest and script validation passed. Native actions: $(@($manifest.actions).Count), imported actions: $(@($importedManifest.actions).Count), imported apps: $(@($importedApps.apps).Count)"
