#requires -version 5.1
<#
.SYNOPSIS
Windows 10/11 debloat, privacy hardening, cleanup, and developer setup CLI.

.DESCRIPTION
WinDeepDebloat is intentionally manifest-driven and reversible where Windows
allows it. It inventories first, applies selected profile actions, records
before values in a JSON run log, and can rollback registry, service, scheduled
task, browser policy, and Git configuration changes from that log.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [ValidateSet('Balanced', 'Privacy', 'Gaming', 'MaxSpace', 'Custom')]
    [string]$Profile = 'Balanced',

    [switch]$RunDefaults,
    [switch]$RunDefaultsLite,

    [ValidateSet('All', 'Apps', 'Privacy', 'AI', 'System', 'WindowsUpdate', 'Appearance', 'StartSearch', 'Taskbar', 'FileExplorer', 'Multitasking', 'OptionalFeatures', 'Browsers', 'Cleanup', 'Startup', 'Git', 'DevApps')]
    [string[]]$Categories = @('All'),

    [string[]]$Features = @(),
    [switch]$ListFeatures,
    [switch]$ListApps,
    [switch]$ListBrowsers,
    [switch]$ListStatus,
    [string]$Explain,
    [string]$ExportConfig,
    [string]$ImportConfig,

    [switch]$DisableTelemetry,
    [switch]$DisableCopilot,
    [switch]$HideTaskview,
    [switch]$DisableEdgeAI,
    [switch]$DisableNotepadAI,
    [switch]$DisablePaintAI,
    [switch]$DisableDeliveryOptimization,

    [string]$DryRunReport,
    [string]$Rollback,
    [switch]$Sysprep,
    [string]$TargetUser,
    [switch]$RestorePoint,

    [switch]$ApplyGitConfig,
    [switch]$ForceGitConfig,
    [switch]$OfferDevApps,
    [switch]$InstallDevApps,
    [string[]]$DevApps = @(),
    [switch]$OfferBrowserReplacement,
    [string]$PreferredBrowser = 'chrome',
    [switch]$SetDefaultBrowser,
    [switch]$RemoveEdgeShortcut,
    [switch]$DisableEdgeBackground,
    [switch]$DisableEdgePrompts,
    [switch]$EnableSandbox,
    [switch]$EnableWSL,
    [switch]$RemoveWingetBloat,
    [switch]$DisableHibernation,
    [switch]$DisableReservedStorage,
    [switch]$CleanupPreviousWindowsInstall,

    [string]$CustomManifest,
    [string]$AppListPath,
    [string]$LogPath = "$env:ProgramData\WinDeepDebloat\Logs"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:IsDryRun = [bool]$DryRunReport
$script:LoadedHiveName = $null
$script:BypassApprovals = @{}
$script:ProtectedGroups = @()
$script:Report = [ordered]@{
    Tool = 'WinDeepDebloat'
    Version = '0.1.0'
    StartedAt = (Get-Date).ToString('o')
    Computer = $env:COMPUTERNAME
    User = "$env:USERDOMAIN\$env:USERNAME"
    Profile = $Profile
    RunDefaults = [bool]$RunDefaults
    RunDefaultsLite = [bool]$RunDefaultsLite
    Categories = $Categories
    Features = $Features
    Sysprep = [bool]$Sysprep
    TargetUser = $TargetUser
    OfferDevApps = [bool]$OfferDevApps
    InstallDevApps = [bool]$InstallDevApps
    DevApps = $DevApps
    OfferBrowserReplacement = [bool]$OfferBrowserReplacement
    PreferredBrowser = $PreferredBrowser
    DryRun = $script:IsDryRun
    Actions = New-Object System.Collections.Generic.List[object]
    Rollback = New-Object System.Collections.Generic.List[object]
    Inventory = [ordered]@{}
    Errors = New-Object System.Collections.Generic.List[object]
    RebootRequired = $false
}

function Add-ActionLog {
    param(
        [string]$Id,
        [string]$Category,
        [string]$Type,
        [string]$Status,
        [string]$Detail = ''
    )

    $script:Report.Actions.Add([ordered]@{
        Time = (Get-Date).ToString('o')
        Id = $Id
        Category = $Category
        Type = $Type
        Status = $Status
        Detail = $Detail
    }) | Out-Null
}

function Add-ErrorLog {
    param([string]$Id, [string]$Message)
    $script:Report.Errors.Add([ordered]@{
        Time = (Get-Date).ToString('o')
        Id = $Id
        Message = $Message
    }) | Out-Null
}

function Add-Rollback {
    param([hashtable]$Entry)
    $script:Report.Rollback.Add($Entry) | Out-Null
}

function Test-IsWindows {
    if ($env:OS -eq 'Windows_NT') { return $true }
    if ($PSVersionTable.ContainsKey('Platform')) { return $PSVersionTable.Platform -eq 'Win32NT' }
    return $true
}

function Test-IsAdmin {
    if (-not (Test-IsWindows)) { return $false }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-OsTag {
    if (-not (Test-IsWindows)) { return 'Other' }
    try {
        $build = [int](Get-CimInstance -ClassName Win32_OperatingSystem).BuildNumber
        if ($build -ge 22000) { return 'Windows11' }
        return 'Windows10'
    } catch {
        return 'Windows10'
    }
}

function Get-OsBuildNumber {
    if (-not (Test-IsWindows)) { return 0 }
    try { return [int](Get-CimInstance -ClassName Win32_OperatingSystem).BuildNumber } catch { return 0 }
}

function Convert-ToArray {
    param($Value)
    if ($null -eq $Value) { return @() }
    if ($Value -is [array]) { return @($Value) }
    return @($Value)
}

function Import-JsonFile {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        throw "Required file not found: $Path"
    }
    return Get-Content -Path $Path -Raw | ConvertFrom-Json
}

function Get-FeatureStatusConfig {
    $path = Join-Path $script:Root 'config/feature-status.json'
    if (-not (Test-Path $path)) {
        return [pscustomobject]@{
            statuses = [pscustomobject]@{}
            defaults = [pscustomobject]@{
                nativeActions = 'Stable'
                importedWin11DebloatActions = 'Beta'
                importedWin11DebloatFeatures = 'Beta'
                importedApps = 'Beta'
                browsers = 'Beta'
                developerApps = 'Alpha'
            }
            features = @()
        }
    }
    return Import-JsonFile -Path $path
}

function Get-FeatureStatus {
    param(
        [string]$Id,
        [string]$Fallback = 'Beta'
    )
    $config = Get-FeatureStatusConfig
    $match = @(Convert-ToArray $config.features | Where-Object { $_.id -eq $Id } | Select-Object -First 1)
    if ($match.Count -gt 0) { return [string]$match[0].status }
    return $Fallback
}

function Import-RunConfig {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    $config = Import-JsonFile -Path $Path
    foreach ($property in @('Profile', 'Categories', 'Features', 'DevApps', 'PreferredBrowser')) {
        if ($config.PSObject.Properties.Name -contains $property) {
            Set-Variable -Name $property -Scope Script -Value $config.$property
        }
    }
    foreach ($property in @('RunDefaults', 'RunDefaultsLite', 'RestorePoint', 'ApplyGitConfig', 'ForceGitConfig', 'OfferDevApps', 'InstallDevApps', 'OfferBrowserReplacement', 'SetDefaultBrowser', 'RemoveEdgeShortcut', 'DisableEdgeBackground', 'DisableEdgePrompts', 'EnableSandbox', 'EnableWSL', 'RemoveWingetBloat', 'DisableHibernation', 'DisableReservedStorage', 'CleanupPreviousWindowsInstall')) {
        if ($config.PSObject.Properties.Name -contains $property) {
            Set-Variable -Name $property -Scope Script -Value ([bool]$config.$property)
        }
    }
    Add-ActionLog 'config.import' 'Config' 'ImportConfig' 'Done' $Path
}

function Export-RunConfig {
    param([string]$Path)
    $payload = [ordered]@{
        schemaVersion = 1
        exportedAt = (Get-Date).ToString('o')
        profile = $Profile
        categories = $Categories
        features = $Features
        runDefaults = [bool]$RunDefaults
        runDefaultsLite = [bool]$RunDefaultsLite
        restorePoint = [bool]$RestorePoint
        applyGitConfig = [bool]$ApplyGitConfig
        forceGitConfig = [bool]$ForceGitConfig
        offerDevApps = [bool]$OfferDevApps
        installDevApps = [bool]$InstallDevApps
        devApps = $DevApps
        offerBrowserReplacement = [bool]$OfferBrowserReplacement
        preferredBrowser = $PreferredBrowser
        setDefaultBrowser = [bool]$SetDefaultBrowser
        removeEdgeShortcut = [bool]$RemoveEdgeShortcut
        disableEdgeBackground = [bool]$DisableEdgeBackground
        disableEdgePrompts = [bool]$DisableEdgePrompts
        enableSandbox = [bool]$EnableSandbox
        enableWSL = [bool]$EnableWSL
        removeWingetBloat = [bool]$RemoveWingetBloat
        disableHibernation = [bool]$DisableHibernation
        disableReservedStorage = [bool]$DisableReservedStorage
        cleanupPreviousWindowsInstall = [bool]$CleanupPreviousWindowsInstall
    }
    Ensure-Directory -Path (Split-Path -Parent $Path)
    $payload | ConvertTo-Json -Depth 8 | Set-Content -Path $Path -Encoding UTF8
    Write-Host "Config exported to $Path"
}

function Get-AllActionManifests {
    param([string]$NativeManifestPath)
    $manifests = New-Object System.Collections.Generic.List[object]
    $nativeManifest = Import-JsonFile -Path $NativeManifestPath
    $importedPath = Join-Path $script:Root 'config/actions.win11debloat.json'
    if (Test-Path $importedPath) {
        if (-not $CustomManifest) {
            $nativeManifest.actions = @($nativeManifest.actions | Where-Object {
                ([string]$_.type) -notmatch '^Registry'
            })
        }
        $manifests.Add($nativeManifest) | Out-Null
        $manifests.Add((Import-JsonFile -Path $importedPath)) | Out-Null
    } else {
        $manifests.Add($nativeManifest) | Out-Null
    }
    return @($manifests)
}

function Get-AllActions {
    param([object[]]$Manifests)
    $actions = New-Object System.Collections.Generic.List[object]
    foreach ($manifest in $Manifests) {
        foreach ($action in (Convert-ToArray $manifest.actions)) {
            $actions.Add($action) | Out-Null
        }
    }
    return @($actions)
}

function Get-ImportedFeatures {
    $path = Join-Path $script:Root 'config/features.win11debloat.json'
    if (-not (Test-Path $path)) { return @() }
    return @(Convert-ToArray (Import-JsonFile -Path $path).features)
}

function Show-FeatureList {
    $features = Get-ImportedFeatures
    $status = Get-FeatureStatusConfig
    $features | Sort-Object mappedCategory, featureId | ForEach-Object {
        $default = if ($_.defaultSelected) { 'default' } else { 'opt-in' }
        $maturity = [string]$status.defaults.importedWin11DebloatFeatures
        Write-Host ("{0,-34} {1,-10} {2,-16} {3}" -f $_.featureId, $maturity, $default, $_.label)
    }
}

function Show-AppList {
    $path = Join-Path $script:Root 'config/apps.win11debloat.json'
    $apps = @(Convert-ToArray (Import-JsonFile -Path $path).apps)
    $status = Get-FeatureStatusConfig
    $apps | Sort-Object recommendation, friendlyName | ForEach-Object {
        $default = if ($_.selectedByDefault) { 'default' } else { 'opt-in' }
        Write-Host ("{0,-44} {1,-10} {2,-8} {3,-8} {4}" -f $_.appId, $status.defaults.importedApps, $_.recommendation, $default, $_.friendlyName)
    }
}

function Show-BrowserList {
    $config = Get-BrowserCatalog
    $status = Get-FeatureStatusConfig
    @(Convert-ToArray $config.browsers) | ForEach-Object {
        $default = if ($_.id -eq $config.defaultBrowser) { 'default' } else { 'opt-in' }
        Write-Host ("{0,-12} {1,-10} {2,-8} {3}" -f $_.id, $status.defaults.browsers, $default, $_.description)
    }
}

function Show-StatusList {
    $config = Get-FeatureStatusConfig
    @(Convert-ToArray $config.features) | Sort-Object status, area, name | ForEach-Object {
        Write-Host ("{0,-12} {1,-18} {2,-38} {3}" -f $_.status, $_.area, $_.name, $_.summary)
    }
}

function Show-Explanation {
    param([string]$Id, [object[]]$Actions)
    $statusConfig = Get-FeatureStatusConfig
    $feature = Get-ImportedFeatures | Where-Object { $_.featureId -eq $Id -or $_.label -like $Id } | Select-Object -First 1
    $action = $Actions | Where-Object { $_.id -eq $Id -or $_.featureId -eq $Id } | Select-Object -First 1
    $appPath = Join-Path $script:Root 'config/apps.win11debloat.json'
    $app = if (Test-Path $appPath) { @(Convert-ToArray (Import-JsonFile -Path $appPath).apps) | Where-Object { $_.appId -eq $Id -or $_.friendlyName -like $Id } | Select-Object -First 1 } else { $null }
    $browser = @(Convert-ToArray (Get-BrowserCatalog).browsers) | Where-Object { $_.id -eq $Id -or $_.name -like $Id } | Select-Object -First 1
    $statusEntry = @(Convert-ToArray $statusConfig.features | Where-Object { $_.id -eq $Id -or $_.name -like $Id } | Select-Object -First 1)

    if ($feature) {
        Write-Host "Feature: $($feature.featureId)"
        Write-Host "Status: $($statusConfig.defaults.importedWin11DebloatFeatures)"
        Write-Host "Label: $($feature.label)"
        Write-Host "Category: $($feature.category)"
        Write-Host "Default: $($feature.defaultSelected)"
        Write-Host "Registry file: $($feature.registryKey)"
        Write-Host "Undo file: $($feature.registryUndoKey)"
        if ($feature.tooltip) { Write-Host "Details: $($feature.tooltip)" }
    }
    if ($action) {
        Write-Host "Action: $($action.id)"
        $actionSource = if ($action.PSObject.Properties.Name -contains 'source') { [string]$action.source } else { 'Native' }
        $actionStatus = if ($actionSource -eq 'Win11Debloat') { $statusConfig.defaults.importedWin11DebloatActions } else { $statusConfig.defaults.nativeActions }
        Write-Host "Status: $actionStatus"
        Write-Host "Type: $($action.type)"
        Write-Host "Operations: $(@(Convert-ToArray $action.operations).Count)"
        Write-Host "Rollback operations: $(@(Convert-ToArray $action.undoOperations).Count)"
    }
    if ($app) {
        Write-Host "App: $($app.friendlyName)"
        Write-Host "Status: $($statusConfig.defaults.importedApps)"
        Write-Host "AppId: $($app.appId)"
        Write-Host "Recommendation: $($app.recommendation)"
        Write-Host "Default removal: $($app.selectedByDefault)"
        Write-Host "Description: $($app.description)"
    }
    if ($browser) {
        Write-Host "Browser: $($browser.name)"
        Write-Host "Status: $($statusConfig.defaults.browsers)"
        Write-Host "Install: $($browser.installType) $($browser.wingetId)"
        Write-Host "Default ProgId: $($browser.protocolProgId)"
        Write-Host "Description: $($browser.description)"
    }
    if ($statusEntry.Count -gt 0) {
        Write-Host "Tracked capability: $($statusEntry[0].name)"
        Write-Host "Status: $($statusEntry[0].status)"
        Write-Host "Area: $($statusEntry[0].area)"
        Write-Host "Summary: $($statusEntry[0].summary)"
    }
    if (-not $feature -and -not $action -and -not $app -and -not $browser -and $statusEntry.Count -eq 0) {
        Write-Host "No feature, action, app, or browser matched '$Id'."
    }
}

function Ensure-Directory {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    if (-not (Test-Path $Path)) {
        New-Item -Path $Path -ItemType Directory -Force | Out-Null
    }
}

function Ensure-RegistryKey {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }
}

function Get-RegistryValueState {
    param([string]$Path, [string]$Name)
    if (-not (Test-Path $Path)) {
        return @{ Exists = $false; Value = $null; Kind = $null }
    }

    $item = Get-Item -Path $Path -ErrorAction Stop
    $valueNames = @($item.GetValueNames())
    if ($valueNames -notcontains $Name) {
        return @{ Exists = $false; Value = $null; Kind = $null }
    }

    return @{
        Exists = $true
        Value = $item.GetValue($Name)
        Kind = $item.GetValueKind($Name).ToString()
    }
}

function Set-RegistryValue {
    param(
        [string]$Path,
        [string]$Name,
        [object]$Value,
        [ValidateSet('DWord', 'QWord', 'String', 'ExpandString', 'MultiString', 'Binary')]
        [string]$Kind,
        [string]$ActionId,
        [string]$Category
    )

    $old = Get-RegistryValueState -Path $Path -Name $Name
    if ($script:IsDryRun) {
        Add-ActionLog $ActionId $Category 'Registry' 'WouldRun' "$Path\$Name = $Value"
        return
    }

    if ($PSCmdlet.ShouldProcess("$Path\$Name", "Set registry $Kind to $Value")) {
        Ensure-RegistryKey -Path $Path
        $registryValue = $Value
        if ($Kind -eq 'Binary') {
            $registryValue = [byte[]]@(Convert-ToArray $Value | ForEach-Object { [byte]$_ })
        }
        if ($Kind -eq 'MultiString') {
            $registryValue = [string[]]@(Convert-ToArray $Value)
        }
        if ($Name -eq '') {
            Set-Item -Path $Path -Value $registryValue
        } else {
            New-ItemProperty -Path $Path -Name $Name -Value $registryValue -PropertyType $Kind -Force | Out-Null
        }
        Add-Rollback @{
            Type = 'Registry'
            Path = $Path
            Name = $Name
            Existed = [bool]$old.Exists
            Value = $old.Value
            Kind = $old.Kind
        }
        Add-ActionLog $ActionId $Category 'Registry' 'Done' "$Path\$Name = $Value"
    } else {
        Add-ActionLog $ActionId $Category 'Registry' 'Skipped' "$Path\$Name"
    }
}

function Convert-ImportedRegistryPath {
    param([string]$Path)
    $converted = $Path
    $converted = $converted -replace '^HKEY_CURRENT_USER\\', 'HKCU:\'
    $converted = $converted -replace '^HKEY_LOCAL_MACHINE\\', 'HKLM:\'
    $converted = $converted -replace '^HKEY_CLASSES_ROOT\\', 'Registry::HKEY_CLASSES_ROOT\'
    $converted = $converted -replace '^HKEY_USERS\\', 'Registry::HKEY_USERS\'
    $converted = $converted -replace '^HKCU\\', 'HKCU:\'
    $converted = $converted -replace '^HKLM\\', 'HKLM:\'
    return $converted
}

function Remove-RegistryKeySafe {
    param([string]$Path, [string]$ActionId, [string]$Category)
    if ($script:IsDryRun) {
        Add-ActionLog $ActionId $Category 'RegistryDeleteKey' 'WouldRun' $Path
        return
    }
    if (-not (Test-Path $Path)) {
        Add-ActionLog $ActionId $Category 'RegistryDeleteKey' 'NotFound' $Path
        return
    }
    if ($PSCmdlet.ShouldProcess($Path, 'Remove registry key')) {
        Add-Rollback @{ Type = 'RegistryKeyNote'; Path = $Path; Note = 'Key deletion rollback requires the run log pre-state or the upstream undo action when available.' }
        Remove-Item -Path $Path -Recurse -Force -ErrorAction SilentlyContinue
        Add-ActionLog $ActionId $Category 'RegistryDeleteKey' 'Done' $Path
    }
}

function Invoke-RegistryOperationsAction {
    param($Action)

    $operations = @(Convert-ToArray $Action.operations)

    foreach ($operation in $operations) {
        $rawPath = [string]$operation.keyPath
        $path = Resolve-UserRegistryPath -Path (Convert-ImportedRegistryPath -Path $rawPath)
        switch ([string]$operation.operation) {
            'SetValue' {
                $kind = [string]$operation.valueType
                if ($kind -like 'Hex*') {
                    Add-ActionLog $Action.id $Action.category 'Registry' 'Unsupported' "$rawPath\$($operation.valueName) uses $kind"
                    continue
                }
                Set-RegistryValue -Path $path -Name ([string]$operation.valueName) -Value $operation.valueData -Kind $kind -ActionId $Action.id -Category $Action.category
            }
            'DeleteValue' {
                Remove-RegistryValueSafe -Path $path -Name ([string]$operation.valueName) -ActionId $Action.id -Category $Action.category
            }
            'DeleteKey' {
                Remove-RegistryKeySafe -Path $path -ActionId $Action.id -Category $Action.category
            }
        }
    }
}

function Remove-RegistryValueSafe {
    param([string]$Path, [string]$Name, [string]$ActionId, [string]$Category)

    $old = Get-RegistryValueState -Path $Path -Name $Name
    if ($script:IsDryRun) {
        Add-ActionLog $ActionId $Category 'RegistryDelete' 'WouldRun' "$Path\$Name"
        return
    }
    if (-not $old.Exists) {
        Add-ActionLog $ActionId $Category 'RegistryDelete' 'NotFound' "$Path\$Name"
        return
    }
    if ($PSCmdlet.ShouldProcess("$Path\$Name", 'Remove registry value')) {
        Remove-ItemProperty -Path $Path -Name $Name -Force -ErrorAction SilentlyContinue
        Add-Rollback @{
            Type = 'Registry'
            Path = $Path
            Name = $Name
            Existed = $true
            Value = $old.Value
            Kind = $old.Kind
        }
        Add-ActionLog $ActionId $Category 'RegistryDelete' 'Done' "$Path\$Name"
    }
}

function Resolve-UserRegistryPath {
    param([string]$Path)

    if ($Path -notlike 'HKCU:\*') {
        return $Path
    }

    if (-not $Sysprep -and [string]::IsNullOrWhiteSpace($TargetUser)) {
        return $Path
    }

    $suffix = $Path.Substring(6)
    if ($Sysprep) {
        return "Registry::HKEY_USERS\$script:LoadedHiveName\$suffix"
    }

    try {
        $sid = ([System.Security.Principal.NTAccount]$TargetUser).Translate([System.Security.Principal.SecurityIdentifier]).Value
        if (Test-Path "Registry::HKEY_USERS\$sid") {
            return "Registry::HKEY_USERS\$sid\$suffix"
        }
    } catch {
        throw "Could not resolve TargetUser '$TargetUser' to a SID. Use DOMAIN\User or a local username that exists."
    }

    throw "TargetUser '$TargetUser' hive is not loaded. Sign in as that user or use -Sysprep for the Default profile."
}

function Mount-DefaultUserHive {
    if (-not $Sysprep) { return }
    if (-not (Test-IsWindows)) { throw '-Sysprep is only supported on Windows.' }
    if (-not (Test-IsAdmin)) { throw '-Sysprep requires an elevated PowerShell session.' }

    $script:LoadedHiveName = "WinDeepDebloatDefault-$PID"
    $hivePath = Join-Path $env:SystemDrive 'Users\Default\NTUSER.DAT'
    if ($script:IsDryRun) {
        Add-ActionLog 'safety.sysprep-hive' 'Safety' 'HiveLoad' 'WouldRun' $hivePath
        return
    }
    & reg.exe load "HKU\$script:LoadedHiveName" $hivePath | Out-Null
    Add-ActionLog 'safety.sysprep-hive' 'Safety' 'HiveLoad' 'Done' $hivePath
}

function Dismount-DefaultUserHive {
    if (-not $Sysprep -or [string]::IsNullOrWhiteSpace($script:LoadedHiveName) -or $script:IsDryRun) { return }
    try {
        [gc]::Collect()
        & reg.exe unload "HKU\$script:LoadedHiveName" | Out-Null
        Add-ActionLog 'safety.sysprep-hive' 'Safety' 'HiveUnload' 'Done' $script:LoadedHiveName
    } catch {
        Add-ErrorLog 'safety.sysprep-hive' $_.Exception.Message
    }
}

function Invoke-RegistryAction {
    param($Action)

    $path = Resolve-UserRegistryPath -Path ([string]$Action.path)
    switch ([string]$Action.type) {
        'RegistryDword' {
            Set-RegistryValue -Path $path -Name ([string]$Action.name) -Value ([int]$Action.value) -Kind DWord -ActionId $Action.id -Category $Action.category
        }
        'RegistryString' {
            Set-RegistryValue -Path $path -Name ([string]$Action.name) -Value ([string]$Action.value) -Kind String -ActionId $Action.id -Category $Action.category
        }
        'RegistryDwordSet' {
            $Action.values.PSObject.Properties | ForEach-Object {
                Set-RegistryValue -Path $path -Name $_.Name -Value ([int]$_.Value) -Kind DWord -ActionId $Action.id -Category $Action.category
            }
        }
        'RegistryStringSet' {
            $Action.values.PSObject.Properties | ForEach-Object {
                Set-RegistryValue -Path $path -Name $_.Name -Value ([string]$_.Value) -Kind String -ActionId $Action.id -Category $Action.category
            }
        }
        'RegistryDelete' {
            Remove-RegistryValueSafe -Path $path -Name ([string]$Action.name) -ActionId $Action.id -Category $Action.category
        }
    }
}

function Get-ServiceStartMode {
    param([string]$Name)
    try {
        $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$Name'" -ErrorAction Stop
        switch ($svc.StartMode) {
            'Auto' { return 'Automatic' }
            'Manual' { return 'Manual' }
            'Disabled' { return 'Disabled' }
            default { return $svc.StartMode }
        }
    } catch {
        return $null
    }
}

function Set-ServiceStartupSafe {
    param(
        [string]$Name,
        [string]$StartupType,
        [bool]$Stop,
        [string]$ActionId,
        [string]$Category,
        [string[]]$ProtectedServices
    )

    if ($ProtectedServices -contains $Name) {
        $group = Get-ServiceProtectedGroup -ServiceName $Name
        if ($group -and [bool]$group.bypassable) {
            $bypass = Invoke-ProtectedBypassPrompt -GroupId ([string]$group.id) -GroupLabel ([string]$group.label) -Consequences ([string]$group.consequences)
            if (-not $bypass) {
                Add-ActionLog $ActionId $Category 'Service' 'ProtectedSkip' $Name
                return
            }
        } else {
            Add-ActionLog $ActionId $Category 'Service' 'ProtectedSkip' $Name
            return
        }
    }

    $service = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if (-not $service) {
        Add-ActionLog $ActionId $Category 'Service' 'NotFound' $Name
        return
    }

    $oldStart = Get-ServiceStartMode -Name $Name
    if ($script:IsDryRun) {
        Add-ActionLog $ActionId $Category 'Service' 'WouldRun' "$Name -> $StartupType"
        return
    }

    if ($PSCmdlet.ShouldProcess($Name, "Set service startup to $StartupType")) {
        if ($Stop -and $service.Status -ne 'Stopped') {
            Stop-Service -Name $Name -Force -ErrorAction SilentlyContinue
        }
        Set-Service -Name $Name -StartupType $StartupType
        Add-Rollback @{ Type = 'Service'; Name = $Name; StartupType = $oldStart }
        Add-ActionLog $ActionId $Category 'Service' 'Done' "$Name -> $StartupType"
    }
}

function Invoke-ServiceAction {
    param($Action, [string[]]$ProtectedServices)
    if ($Action.type -eq 'ServiceStartupSet') {
        foreach ($serviceName in (Convert-ToArray $Action.services)) {
            Set-ServiceStartupSafe -Name ([string]$serviceName) -StartupType ([string]$Action.startupType) -Stop ([bool]$Action.stop) -ActionId $Action.id -Category $Action.category -ProtectedServices $ProtectedServices
        }
        return
    }

    Set-ServiceStartupSafe -Name ([string]$Action.name) -StartupType ([string]$Action.startupType) -Stop ([bool]$Action.stop) -ActionId $Action.id -Category $Action.category -ProtectedServices $ProtectedServices
}

function Disable-ScheduledTaskSafe {
    param([string]$Path, [string]$Name, [string]$ActionId, [string]$Category)
    $task = Get-ScheduledTask -TaskPath $Path -TaskName $Name -ErrorAction SilentlyContinue
    if (-not $task) {
        Add-ActionLog $ActionId $Category 'ScheduledTask' 'NotFound' "$Path$Name"
        return
    }

    if ($script:IsDryRun) {
        Add-ActionLog $ActionId $Category 'ScheduledTask' 'WouldRun' "$Path$Name"
        return
    }

    if ($PSCmdlet.ShouldProcess("$Path$Name", 'Disable scheduled task')) {
        $wasEnabled = $task.State -ne 'Disabled'
        Disable-ScheduledTask -TaskPath $Path -TaskName $Name | Out-Null
        Add-Rollback @{ Type = 'ScheduledTask'; Path = $Path; Name = $Name; WasEnabled = $wasEnabled }
        Add-ActionLog $ActionId $Category 'ScheduledTask' 'Done' "$Path$Name"
    }
}

function Invoke-TaskAction {
    param($Action)
    foreach ($task in (Convert-ToArray $Action.tasks)) {
        Disable-ScheduledTaskSafe -Path ([string]$task.path) -Name ([string]$task.name) -ActionId $Action.id -Category $Action.category
    }
}

function Set-OptionalFeature {
    param([string]$Name, [bool]$Enable, [string]$ActionId, [string]$Category)
    $feature = Get-WindowsOptionalFeature -Online -FeatureName $Name -ErrorAction SilentlyContinue
    if (-not $feature) {
        Add-ActionLog $ActionId $Category 'OptionalFeature' 'NotFound' $Name
        return
    }

    if ($script:IsDryRun) {
        Add-ActionLog $ActionId $Category 'OptionalFeature' 'WouldRun' "$Name enable=$Enable"
        return
    }

    if ($PSCmdlet.ShouldProcess($Name, "Set optional feature enabled=$Enable")) {
        Add-Rollback @{ Type = 'OptionalFeature'; Name = $Name; State = $feature.State.ToString() }
        if ($Enable) {
            Enable-WindowsOptionalFeature -Online -FeatureName $Name -NoRestart -All | Out-Null
        } else {
            Disable-WindowsOptionalFeature -Online -FeatureName $Name -NoRestart | Out-Null
        }
        Add-ActionLog $ActionId $Category 'OptionalFeature' 'Done' "$Name enable=$Enable"
    }
}

function Invoke-OptionalFeatureAction {
    param($Action)
    switch ([string]$Action.type) {
        'OptionalFeatureEnable' { Set-OptionalFeature -Name ([string]$Action.name) -Enable $true -ActionId $Action.id -Category $Action.category }
        'OptionalFeatureDisable' { Set-OptionalFeature -Name ([string]$Action.name) -Enable $false -ActionId $Action.id -Category $Action.category }
        'OptionalFeatureEnableSet' {
            foreach ($featureName in (Convert-ToArray $Action.features)) {
                Set-OptionalFeature -Name ([string]$featureName) -Enable $true -ActionId $Action.id -Category $Action.category
            }
        }
        'OptionalFeatureDisableSet' {
            foreach ($featureName in (Convert-ToArray $Action.features)) {
                Set-OptionalFeature -Name ([string]$featureName) -Enable $false -ActionId $Action.id -Category $Action.category
            }
        }
    }
}

function Read-ListFile {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return @() }
    return @(Get-Content -Path $Path | Where-Object {
        -not [string]::IsNullOrWhiteSpace($_) -and -not $_.TrimStart().StartsWith('#')
    } | ForEach-Object { $_.Trim() })
}

function Test-ProtectedAppPattern {
    param([string]$Pattern, [string[]]$ProtectedPatterns)
    foreach ($protected in $ProtectedPatterns) {
        if ($Pattern -like $protected -or $protected -like $Pattern) { return $true }
    }
    return $false
}

function Remove-AppxPatternSafe {
    param([string]$Pattern, [string[]]$ProtectedPatterns)
    if (Test-ProtectedAppPattern -Pattern $Pattern -ProtectedPatterns $ProtectedPatterns) {
        $group = Get-AppxProtectedGroup -Pattern $Pattern
        if ($group -and [bool]$group.bypassable) {
            $bypass = Invoke-ProtectedBypassPrompt -GroupId ([string]$group.id) -GroupLabel ([string]$group.label) -Consequences ([string]$group.consequences)
            if (-not $bypass) {
                Add-ActionLog 'apps.remove-appx' 'Apps' 'AppxRemove' 'ProtectedSkip' $Pattern
                return
            }
        } else {
            Add-ActionLog 'apps.remove-appx' 'Apps' 'AppxRemove' 'ProtectedSkip' $Pattern
            return
        }
    }

    if ($script:IsDryRun) {
        Add-ActionLog 'apps.remove-appx' 'Apps' 'AppxRemove' 'WouldRun' $Pattern
        return
    }

    if (-not $PSCmdlet.ShouldProcess($Pattern, 'Remove installed and provisioned AppX packages')) {
        Add-ActionLog 'apps.remove-appx' 'Apps' 'AppxRemove' 'Skipped' $Pattern
        return
    }

    $installed = @(Get-AppxPackage -AllUsers -Name $Pattern -ErrorAction SilentlyContinue)
    foreach ($package in $installed) {
        try {
            Remove-AppxPackage -Package $package.PackageFullName -AllUsers -ErrorAction Stop
            Add-ActionLog 'apps.remove-appx' 'Apps' 'Remove-AppxPackage' 'Done' $package.PackageFullName
            Add-Rollback @{ Type = 'AppxPackage'; Name = $package.Name; PackageFullName = $package.PackageFullName; Note = 'Reinstall from Microsoft Store or winget if available.' }
        } catch {
            Add-ActionLog 'apps.remove-appx' 'Apps' 'Remove-AppxPackage' 'Failed' "$($package.PackageFullName): $($_.Exception.Message)"
        }
    }

    $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like $Pattern })
    foreach ($package in $provisioned) {
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null
            Add-ActionLog 'apps.remove-appx' 'Apps' 'Remove-AppxProvisionedPackage' 'Done' $package.PackageName
            Add-Rollback @{ Type = 'ProvisionedAppx'; DisplayName = $package.DisplayName; PackageName = $package.PackageName; Note = 'Provisioning rollback is manual: reinstall/provision the package source if needed.' }
        } catch {
            Add-ActionLog 'apps.remove-appx' 'Apps' 'Remove-AppxProvisionedPackage' 'Failed' "$($package.PackageName): $($_.Exception.Message)"
        }
    }
}

function Invoke-AppRemoval {
    param([string[]]$ProtectedPatterns)
    if ($RunDefaultsLite -or ($Categories -notcontains 'All' -and $Categories -notcontains 'Apps')) { return }

    $patterns = @()
    if ($AppListPath) {
        $patterns += Read-ListFile -Path $AppListPath
    } else {
        $importedAppsPath = Join-Path $script:Root 'config/apps.win11debloat.json'
        if (Test-Path $importedAppsPath) {
            $apps = @(Convert-ToArray (Import-JsonFile -Path $importedAppsPath).apps)
            if ($Profile -eq 'MaxSpace') {
                $patterns += @($apps | Where-Object { $_.recommendation -in @('safe', 'optional') } | ForEach-Object { $_.appId })
            } else {
                $patterns += @($apps | Where-Object { $_.selectedByDefault -and $_.recommendation -ne 'unsafe' } | ForEach-Object { $_.appId })
            }
        } else {
            $patterns += Read-ListFile -Path (Join-Path $script:Root 'config/app-removal.balanced.txt')
            if ($Profile -eq 'MaxSpace') {
                $patterns += Read-ListFile -Path (Join-Path $script:Root 'config/app-removal.maxspace.txt')
            }
        }
    }

    foreach ($pattern in ($patterns | Sort-Object -Unique)) {
        Remove-AppxPatternSafe -Pattern $pattern -ProtectedPatterns $ProtectedPatterns
    }
}

function Invoke-WingetBloatRemoval {
    if (-not $RemoveWingetBloat) { return }
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        Add-ActionLog 'apps.winget-bloat' 'Apps' 'WingetUninstall' 'NotFound' 'winget.exe'
        return
    }

    $items = Read-ListFile -Path (Join-Path $script:Root 'config/winget-bloat.txt')
    foreach ($item in $items) {
        if ($script:IsDryRun) {
            Add-ActionLog 'apps.winget-bloat' 'Apps' 'WingetUninstall' 'WouldRun' $item
            continue
        }
        if ($PSCmdlet.ShouldProcess($item, 'winget uninstall')) {
            & $winget.Source uninstall --id $item --silent --accept-source-agreements --disable-interactivity 2>&1 | Out-String | ForEach-Object {
                Add-ActionLog 'apps.winget-bloat' 'Apps' 'WingetUninstall' 'Done' "$item :: $($_.Trim())"
            }
            Add-Rollback @{ Type = 'Winget'; Id = $item; Note = 'Reinstall with winget install if still available.' }
        }
    }
}

function Test-FeatureRequested {
    param([string]$FeatureId, [string]$Category)
    if ($Features -contains $FeatureId) { return $true }
    if ($Categories -notcontains 'All' -and $Categories -notcontains $Category) { return $false }
    $defaultsPath = Join-Path $script:Root 'config/defaults.win11debloat.json'
    if (-not (Test-Path $defaultsPath)) { return $false }
    $defaults = @(Convert-ToArray (Import-JsonFile -Path $defaultsPath).settings)
    return [bool]($defaults | Where-Object { $_.Name -eq $FeatureId -and $_.Value } | Select-Object -First 1)
}

function Invoke-StoreSearchSuggestionsDisable {
    if (-not (Test-FeatureRequested -FeatureId 'DisableStoreSearchSuggestions' -Category 'StartSearch')) { return }
    $paths = @()
    if ($Sysprep) {
        $paths += Join-Path $env:SystemDrive 'Users\Default\AppData\Local\Packages\Microsoft.WindowsStore_8wekyb3d8bbwe\LocalState\store.db'
    } elseif ($TargetUser) {
        $profileRoot = Join-Path $env:SystemDrive "Users\$TargetUser"
        $paths += Join-Path $profileRoot 'AppData\Local\Packages\Microsoft.WindowsStore_8wekyb3d8bbwe\LocalState\store.db'
    } else {
        $paths += "$env:LocalAppData\Packages\Microsoft.WindowsStore_8wekyb3d8bbwe\LocalState\store.db"
    }

    foreach ($storeDb in $paths) {
        if ($script:IsDryRun) {
            Add-ActionLog 'win11debloat.DisableStoreSearchSuggestions' 'StartSearch' 'AclDeny' 'WouldRun' $storeDb
            continue
        }
        if ($PSCmdlet.ShouldProcess($storeDb, 'Deny Everyone access to Store search suggestion database')) {
            $storeDbDir = Split-Path -Path $storeDb -Parent
            if (-not (Test-Path $storeDbDir)) { New-Item -Path $storeDbDir -ItemType Directory -Force | Out-Null }
            if (-not (Test-Path $storeDb)) { New-Item -Path $storeDb -ItemType File -Force | Out-Null }
            $acl = Get-Acl -Path $storeDb
            $sid = [System.Security.Principal.SecurityIdentifier]::new('S-1-1-0')
            $rule = [System.Security.AccessControl.FileSystemAccessRule]::new($sid, 'FullControl', 'Deny')
            $acl.SetAccessRule($rule) | Out-Null
            Set-Acl -Path $storeDb -AclObject $acl
            Add-ActionLog 'win11debloat.DisableStoreSearchSuggestions' 'StartSearch' 'AclDeny' 'Done' $storeDb
            Add-Rollback @{ Type = 'CommandNote'; Note = "Remove the Deny Everyone ACL from Store database if Store search suggestions should be restored: $storeDb" }
        }
    }
}

function Invoke-StartupTrim {
    if ($Categories -notcontains 'All' -and $Categories -notcontains 'Startup') { return }
    $startupPaths = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
    )
    $safePatterns = @('*Teams*', '*OneDriveStandaloneUpdater*', '*Spotify*', '*Discord*', '*Steam*', '*EpicGamesLauncher*', '*AdobeCollabSync*', '*Cortana*', '*Xbox*')

    foreach ($path in $startupPaths) {
        $resolved = Resolve-UserRegistryPath -Path $path
        if (-not (Test-Path $resolved)) { continue }
        $props = (Get-ItemProperty -Path $resolved).PSObject.Properties | Where-Object {
            $_.MemberType -eq 'NoteProperty' -and $_.Name -notlike 'PS*'
        }
        foreach ($prop in $props) {
            $match = $false
            foreach ($pattern in $safePatterns) {
                if ($prop.Name -like $pattern -or [string]$prop.Value -like $pattern) { $match = $true }
            }
            if ($match) {
                Remove-RegistryValueSafe -Path $resolved -Name $prop.Name -ActionId 'startup.safe-run-keys.disable' -Category 'Startup'
            }
        }
    }
}

function Invoke-GitConfig {
    if (-not $ApplyGitConfig -and ($Categories -notcontains 'Git')) { return }
    $git = Get-Command git -ErrorAction SilentlyContinue
    if (-not $git) {
        Add-ActionLog 'git.config' 'Git' 'GitConfig' 'NotFound' 'git'
        return
    }

    $pairs = [ordered]@{
        'core.autocrlf' = 'false'
        'core.safecrlf' = 'warn'
        'core.longpaths' = 'true'
        'credential.helper' = 'manager'
        'fetch.prune' = 'true'
        'pull.rebase' = 'false'
        'init.defaultBranch' = 'main'
        'rerere.enabled' = 'true'
        'maintenance.auto' = 'true'
        'gc.auto' = '256'
        'alias.st' = 'status --short --branch'
        'alias.lg' = 'log --graph --decorate --oneline --all'
    }

    foreach ($key in $pairs.Keys) {
        $existing = (& $git.Source config --global --get $key 2>$null)
        if ($existing -and -not $ForceGitConfig) {
            Add-ActionLog 'git.config' 'Git' 'GitConfig' 'SkippedExisting' "$key=$existing"
            continue
        }
        if ($script:IsDryRun) {
            Add-ActionLog 'git.config' 'Git' 'GitConfig' 'WouldRun' "$key=$($pairs[$key])"
            continue
        }
        if ($PSCmdlet.ShouldProcess($key, 'git config --global')) {
            & $git.Source config --global $key $pairs[$key]
            Add-Rollback @{ Type = 'GitConfig'; Key = $key; Existed = [bool]$existing; Value = $existing }
            Add-ActionLog 'git.config' 'Git' 'GitConfig' 'Done' "$key=$($pairs[$key])"
        }
    }
}

function Get-DevAppCatalog {
    $path = Join-Path $script:Root 'config/dev-apps.json'
    return @(Convert-ToArray (Import-JsonFile -Path $path).apps)
}

function Test-InteractiveHost {
    return ($Host.Name -notmatch 'ServerRemoteHost' -and $Host.UI -and $Host.UI.RawUI)
}

function Initialize-ProtectedGroups {
    param([object]$Config)
    if ($Config.PSObject.Properties.Name -contains 'groups') {
        $script:ProtectedGroups = @(Convert-ToArray $Config.groups)
    }
}

function Get-ServiceProtectedGroup {
    param([string]$ServiceName)
    foreach ($group in $script:ProtectedGroups) {
        if ((Convert-ToArray $group.services) -contains $ServiceName) { return $group }
    }
    return $null
}

function Get-AppxProtectedGroup {
    param([string]$Pattern)
    foreach ($group in $script:ProtectedGroups) {
        foreach ($p in (Convert-ToArray $group.appxPatterns)) {
            if ($Pattern -like $p -or $p -like $Pattern) { return $group }
        }
    }
    return $null
}

function Format-BypassWarningLines {
    param([string]$Text, [int]$Width = 62)
    $words = $Text -split '\s+'
    $lines = New-Object System.Collections.Generic.List[string]
    $current = ''
    foreach ($word in $words) {
        if ($current -eq '') {
            $current = $word
        } elseif (($current + ' ' + $word).Length -le $Width) {
            $current += ' ' + $word
        } else {
            $lines.Add($current) | Out-Null
            $current = $word
        }
    }
    if ($current) { $lines.Add($current) | Out-Null }
    return @($lines)
}

function Invoke-ProtectedBypassPrompt {
    param(
        [string]$GroupId,
        [string]$GroupLabel,
        [string]$Consequences
    )

    if ($script:BypassApprovals.ContainsKey($GroupId)) {
        return $script:BypassApprovals[$GroupId]
    }

    if ($script:IsDryRun) {
        Add-ActionLog "protection.bypass.$GroupId" 'Safety' 'ProtectionBypass' 'WouldPrompt' "DryRun: '$GroupLabel' bypass would require explicit YES + 5-second wait"
        $script:BypassApprovals[$GroupId] = $false
        return $false
    }

    if (-not (Test-InteractiveHost)) {
        Add-ActionLog "protection.bypass.$GroupId" 'Safety' 'ProtectionBypass' 'NonInteractive' "Cannot bypass '$GroupLabel' — bypass requires an interactive console session"
        $script:BypassApprovals[$GroupId] = $false
        return $false
    }

    $w = 70
    $border = '+' + ('-' * ($w - 2)) + '+'
    $fmt = "| {0,-$($w - 4)} |"

    Write-Host ''
    Write-Host $border -ForegroundColor Red
    Write-Host ($fmt -f '!! PROTECTED COMPONENT — BYPASS CONFIRMATION REQUIRED !!') -ForegroundColor Red
    Write-Host $border -ForegroundColor Red
    Write-Host ($fmt -f "  Group : $GroupLabel") -ForegroundColor Yellow
    Write-Host $border -ForegroundColor Red
    Write-Host ($fmt -f '  CONSEQUENCES OF BYPASSING THIS PROTECTION:') -ForegroundColor Red
    Write-Host ($fmt -f '') -ForegroundColor Red
    foreach ($line in (Format-BypassWarningLines -Text $Consequences -Width ($w - 6))) {
        Write-Host ($fmt -f "  $line") -ForegroundColor Yellow
    }
    Write-Host ($fmt -f '') -ForegroundColor Red
    Write-Host $border -ForegroundColor Red
    Write-Host ''
    Write-Host '  Read the consequences above carefully before continuing.' -ForegroundColor Yellow
    Write-Host ''

    for ($i = 5; $i -ge 1; $i--) {
        Write-Host "  Waiting $i second$(if ($i -ne 1) { 's' })..." -ForegroundColor DarkYellow
        Start-Sleep 1
    }
    Write-Host ''

    $answer = Read-Host "  Type YES (exactly, case-sensitive) to bypass '$GroupLabel' protection, or press Enter to keep it protected"
    $approved = ($answer -ceq 'YES')

    if ($approved) {
        Write-Host "  >> Bypass APPROVED for '$GroupLabel'. Changes will be applied." -ForegroundColor Yellow
        Add-ActionLog "protection.bypass.$GroupId" 'Safety' 'ProtectionBypass' 'Approved' "$GroupLabel — user confirmed YES after mandatory wait"
    } else {
        Write-Host "  >> Bypass declined. '$GroupLabel' remains protected — skipping." -ForegroundColor Green
        Add-ActionLog "protection.bypass.$GroupId" 'Safety' 'ProtectionBypass' 'Declined' "$GroupLabel — user did not confirm"
    }
    Write-Host ''

    $script:BypassApprovals[$GroupId] = $approved
    return $approved
}

function Read-DevAppSelection {
    param($Catalog)

    if ($DevApps.Count -gt 0) {
        return @($Catalog | Where-Object { $DevApps -contains $_.id -or $DevApps -contains $_.name })
    }

    if ($InstallDevApps) {
        $defaults = @($Catalog | Where-Object { $_.defaultSelected })
        Add-ActionLog 'devapps.prompt' 'DevApps' 'Prompt' 'AutoSelected' "InstallDevApps flag set — installing all default-selected apps: $(($defaults | ForEach-Object { $_.id }) -join ', ')"
        return $defaults
    }

    if (-not (Test-InteractiveHost)) {
        Add-ActionLog 'devapps.prompt' 'DevApps' 'Prompt' 'Skipped' 'Non-interactive host. Pass -DevApps app ids or -InstallDevApps to install explicitly.'
        return @()
    }

    Write-Host ''
    Write-Host 'Developer app setup is optional and never runs as part of debloat unless you approve it.'
    $answer = Read-Host 'Do you want to review/install developer apps now? [y/N]'
    if ($answer -notmatch '^(y|yes)$') {
        Add-ActionLog 'devapps.prompt' 'DevApps' 'Prompt' 'Skipped' 'User declined developer app setup.'
        return @()
    }

    Write-Host ''
    Write-Host 'Choose developer apps to install. Press Enter for defaults, type all, none, or comma-separated numbers/ids.'
    for ($i = 0; $i -lt $Catalog.Count; $i++) {
        $app = $Catalog[$i]
        $mark = if ($app.defaultSelected) { '[default]' } else { '         ' }
        $install = if ($app.installType -eq 'manual') { 'manual note' } elseif ($app.installType -eq 'npm') { 'npm' } else { 'winget' }
        Write-Host ("{0,2}. {1} {2} ({3}) - {4}" -f ($i + 1), $mark, $app.name, $install, $app.description)
    }

    $selection = Read-Host 'Selection'
    if ([string]::IsNullOrWhiteSpace($selection)) {
        return @($Catalog | Where-Object { $_.defaultSelected })
    }
    if ($selection -match '^(none|no|n)$') { return @() }
    if ($selection -match '^(all|a)$') { return @($Catalog) }

    $tokens = @($selection -split '[,\s]+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $selected = New-Object System.Collections.Generic.List[object]
    foreach ($token in $tokens) {
        if ($token -match '^\d+$') {
            $index = [int]$token - 1
            if ($index -ge 0 -and $index -lt $Catalog.Count) {
                $selected.Add($Catalog[$index]) | Out-Null
            }
            continue
        }
        $match = $Catalog | Where-Object { $_.id -eq $token -or $_.name -like $token } | Select-Object -First 1
        if ($match) { $selected.Add($match) | Out-Null }
    }

    return @($selected | Sort-Object id -Unique)
}

function Install-WingetDevApp {
    param($App)
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        Add-ActionLog $App.id 'DevApps' 'WingetInstall' 'NotFound' 'winget.exe / Desktop App Installer is required.'
        return
    }

    if ($script:IsDryRun) {
        Add-ActionLog $App.id 'DevApps' 'WingetInstall' 'WouldRun' $App.wingetId
        return
    }

    if ($PSCmdlet.ShouldProcess($App.name, "Install developer app with winget id $($App.wingetId)")) {
        $arguments = @('install', '--id', [string]$App.wingetId, '--exact', '--accept-package-agreements', '--accept-source-agreements')
        if ($App.silent) { $arguments += '--silent' }
        $output = & $winget.Source @arguments 2>&1 | Out-String
        Add-ActionLog $App.id 'DevApps' 'WingetInstall' 'Done' $output.Trim()
        Add-Rollback @{ Type = 'Winget'; Id = $App.wingetId; Note = "Uninstall with: winget uninstall --id $($App.wingetId) --exact" }
    }
}

function Install-NpmDevApp {
    param($App)
    $npm = Get-Command npm -ErrorAction SilentlyContinue
    if (-not $npm) {
        Add-ActionLog $App.id 'DevApps' 'NpmInstall' 'Skipped' 'npm not found. Install Node.js first, reopen PowerShell, then rerun this app.'
        return
    }

    if ($script:IsDryRun) {
        Add-ActionLog $App.id 'DevApps' 'NpmInstall' 'WouldRun' $App.npmPackage
        return
    }

    if ($PSCmdlet.ShouldProcess($App.name, "npm install -g $($App.npmPackage)")) {
        $output = & $npm.Source install -g ([string]$App.npmPackage) 2>&1 | Out-String
        Add-ActionLog $App.id 'DevApps' 'NpmInstall' 'Done' $output.Trim()
        Add-Rollback @{ Type = 'NpmGlobal'; Package = $App.npmPackage; Note = "Uninstall with: npm uninstall -g $($App.npmPackage)" }
    }
}

function Invoke-DevAppSetup {
    if (-not $OfferDevApps -and -not $InstallDevApps -and $Categories -notcontains 'DevApps' -and $DevApps.Count -eq 0) { return }

    $catalog = Get-DevAppCatalog
    $selected = @(Read-DevAppSelection -Catalog $catalog)
    if ($selected.Count -eq 0) {
        Add-ActionLog 'devapps.selection' 'DevApps' 'Selection' 'Skipped' 'No developer apps selected.'
        return
    }

    Add-ActionLog 'devapps.selection' 'DevApps' 'Selection' 'Done' (($selected | ForEach-Object { $_.id }) -join ', ')

    foreach ($app in $selected) {
        try {
            switch ([string]$app.installType) {
                'winget' { Install-WingetDevApp -App $app }
                'npm' { Install-NpmDevApp -App $app }
                'manual' { Add-ActionLog $app.id 'DevApps' 'Manual' 'Manual' $app.manualNote }
                default { Add-ActionLog $app.id 'DevApps' ([string]$app.installType) 'Unsupported' 'Unknown install type.' }
            }
        } catch {
            Add-ActionLog $app.id 'DevApps' ([string]$app.installType) 'Failed' $_.Exception.Message
            Add-ErrorLog $app.id $_.Exception.Message
        }
    }
}

function Get-BrowserCatalog {
    $path = Join-Path $script:Root 'config/browsers.json'
    return Import-JsonFile -Path $path
}

function Get-SelectedBrowser {
    param($BrowserConfig)
    $catalog = @(Convert-ToArray $BrowserConfig.browsers)
    $requested = if ([string]::IsNullOrWhiteSpace($PreferredBrowser)) { [string]$BrowserConfig.defaultBrowser } else { $PreferredBrowser }

    if ($OfferBrowserReplacement -and -not (Test-InteractiveHost) -and -not $SetDefaultBrowser -and -not $DisableEdgeBackground -and -not $DisableEdgePrompts -and -not $RemoveEdgeShortcut) {
        Add-ActionLog 'browser.prompt' 'Browsers' 'Prompt' 'Skipped' 'Non-interactive host. Pass -PreferredBrowser with -SetDefaultBrowser or Edge tweak switches explicitly.'
        return $null
    }

    if ($OfferBrowserReplacement -and (Test-InteractiveHost)) {
        Write-Host ''
        Write-Host 'Browser replacement is optional. Chrome is the default recommendation; Edge removal is not automatic.'
        $answer = Read-Host 'Do you want to review/install or switch browser now? [y/N]'
        if ($answer -notmatch '^(y|yes)$') {
            Add-ActionLog 'browser.prompt' 'Browsers' 'Prompt' 'Skipped' 'User declined browser replacement.'
            return $null
        }
        Write-Host ''
        for ($i = 0; $i -lt $catalog.Count; $i++) {
            $browser = $catalog[$i]
            $mark = if ($browser.id -eq $BrowserConfig.defaultBrowser) { '[default]' } else { '         ' }
            Write-Host ("{0,2}. {1} {2} - {3}" -f ($i + 1), $mark, $browser.name, $browser.description)
        }
        $selection = Read-Host 'Selection (Enter for Chrome)'
        if (-not [string]::IsNullOrWhiteSpace($selection)) {
            if ($selection -match '^\d+$') {
                $index = [int]$selection - 1
                if ($index -ge 0 -and $index -lt $catalog.Count) { return $catalog[$index] }
            }
            $requested = $selection
        }
    }

    return ($catalog | Where-Object { $_.id -eq $requested -or $_.name -like $requested } | Select-Object -First 1)
}

function Install-BrowserIfNeeded {
    param($Browser)
    if (-not $Browser -or $Browser.id -in @('none', 'edge')) { return }
    if ($Browser.installType -ne 'winget') {
        Add-ActionLog "browser.$($Browser.id)" 'Browsers' 'Install' 'Manual' "Install type '$($Browser.installType)' is not automated."
        return
    }
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        Add-ActionLog "browser.$($Browser.id)" 'Browsers' 'WingetInstall' 'NotFound' 'winget.exe / Desktop App Installer is required.'
        return
    }
    if ($script:IsDryRun) {
        Add-ActionLog "browser.$($Browser.id)" 'Browsers' 'WingetInstall' 'WouldRun' $Browser.wingetId
        return
    }
    if ($PSCmdlet.ShouldProcess($Browser.name, "Install browser with winget id $($Browser.wingetId)")) {
        $output = & $winget.Source install --id ([string]$Browser.wingetId) --exact --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-String
        Add-ActionLog "browser.$($Browser.id)" 'Browsers' 'WingetInstall' 'Done' $output.Trim()
        Add-Rollback @{ Type = 'Winget'; Id = $Browser.wingetId; Note = "Uninstall with: winget uninstall --id $($Browser.wingetId) --exact" }
    }
}

function Set-BrowserDefaultAssociation {
    param($Browser)
    if (-not $Browser -or [string]::IsNullOrWhiteSpace([string]$Browser.protocolProgId)) { return }
    $xmlPath = Join-Path $LogPath "default-browser-$($Browser.id).xml"
    $xml = @"
<?xml version="1.0" encoding="UTF-8"?>
<DefaultAssociations>
  <Association Identifier="http" ProgId="$($Browser.protocolProgId)" ApplicationName="$($Browser.name)" />
  <Association Identifier="https" ProgId="$($Browser.protocolProgId)" ApplicationName="$($Browser.name)" />
  <Association Identifier=".htm" ProgId="$($Browser.protocolProgId)" ApplicationName="$($Browser.name)" />
  <Association Identifier=".html" ProgId="$($Browser.protocolProgId)" ApplicationName="$($Browser.name)" />
</DefaultAssociations>
"@
    if ($script:IsDryRun) {
        Add-ActionLog "browser.$($Browser.id).default" 'Browsers' 'DefaultApp' 'WouldRun' "DISM default app association import: $xmlPath"
        return
    }
    Ensure-Directory -Path $LogPath
    $xml | Set-Content -Path $xmlPath -Encoding UTF8
    if ($PSCmdlet.ShouldProcess($Browser.name, 'Import default browser associations for new users')) {
        & dism.exe /Online /Import-DefaultAppAssociations:$xmlPath | Out-Null
        Add-ActionLog "browser.$($Browser.id).default" 'Browsers' 'DefaultApp' 'Done' "Imported default app associations for new users. Current users may still need Settings confirmation."
        Add-Rollback @{ Type = 'CommandNote'; Note = 'Current-user default browser changes are protected by Windows. Change back in Settings > Apps > Default apps if needed.' }
        Start-Process 'ms-settings:defaultapps' -ErrorAction SilentlyContinue
    }
}

function Invoke-EdgeReplacementTweaks {
    if ($DisableEdgeBackground -or $DisableEdgePrompts) {
        Set-RegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'BackgroundModeEnabled' -Value 0 -Kind DWord -ActionId 'browser.edge.background.disable' -Category 'Browsers'
        Set-RegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'StartupBoostEnabled' -Value 0 -Kind DWord -ActionId 'browser.edge.startup-boost.disable' -Category 'Browsers'
    }
    if ($DisableEdgePrompts) {
        Set-RegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'DefaultBrowserSettingEnabled' -Value 0 -Kind DWord -ActionId 'browser.edge.default-prompts.disable' -Category 'Browsers'
        Set-RegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'HideFirstRunExperience' -Value 1 -Kind DWord -ActionId 'browser.edge.first-run.disable' -Category 'Browsers'
    }
    if ($RemoveEdgeShortcut) {
        $shortcuts = @(
            "$env:PUBLIC\Desktop\Microsoft Edge.lnk",
            "$env:USERPROFILE\Desktop\Microsoft Edge.lnk"
        )
        foreach ($shortcut in $shortcuts) {
            if ($script:IsDryRun) {
                Add-ActionLog 'browser.edge.shortcut.remove' 'Browsers' 'RemoveShortcut' 'WouldRun' $shortcut
            } elseif (Test-Path $shortcut) {
                Remove-Item -Path $shortcut -Force -ErrorAction SilentlyContinue
                Add-ActionLog 'browser.edge.shortcut.remove' 'Browsers' 'RemoveShortcut' 'Done' $shortcut
            }
        }
    }
}

function Invoke-BrowserReplacement {
    if (-not $OfferBrowserReplacement -and -not $SetDefaultBrowser -and -not $RemoveEdgeShortcut -and -not $DisableEdgeBackground -and -not $DisableEdgePrompts) { return }
    if ($OfferBrowserReplacement -or $SetDefaultBrowser) {
        $browserConfig = Get-BrowserCatalog
        $browser = Get-SelectedBrowser -BrowserConfig $browserConfig
        if ($browser -and $browser.id -ne 'none') {
            Install-BrowserIfNeeded -Browser $browser
            if ($SetDefaultBrowser) {
                Set-BrowserDefaultAssociation -Browser $browser
            }
        }
    }
    Invoke-EdgeReplacementTweaks
}

function Invoke-Cleanup {
    if ($Categories -notcontains 'All' -and $Categories -notcontains 'Cleanup') { return }
    $targets = @($env:TEMP, "$env:WINDIR\Temp")
    foreach ($target in $targets) {
        if (-not $target -or -not (Test-Path $target)) { continue }
        if ($script:IsDryRun) {
            Add-ActionLog 'cleanup.temp' 'Cleanup' 'Cleanup' 'WouldRun' $target
            continue
        }
        if ($PSCmdlet.ShouldProcess($target, 'Remove temp files')) {
            Get-ChildItem -Path $target -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            Add-ActionLog 'cleanup.temp' 'Cleanup' 'Cleanup' 'Done' $target
        }
    }

    if ($script:IsDryRun) {
        Add-ActionLog 'cleanup.dism-component' 'Cleanup' 'Command' 'WouldRun' 'dism /Online /Cleanup-Image /StartComponentCleanup'
    } elseif ($PSCmdlet.ShouldProcess('Windows component store', 'DISM StartComponentCleanup')) {
        & dism.exe /Online /Cleanup-Image /StartComponentCleanup | Out-Null
        Add-ActionLog 'cleanup.dism-component' 'Cleanup' 'Command' 'Done' 'DISM component cleanup'
    }

    if ($DisableHibernation) {
        if ($script:IsDryRun) {
            Add-ActionLog 'cleanup.hibernate.disable' 'Cleanup' 'Command' 'WouldRun' 'powercfg /hibernate off'
        } elseif ($PSCmdlet.ShouldProcess('Hibernation', 'Disable hibernation and remove hiberfil.sys')) {
            & powercfg.exe /hibernate off | Out-Null
            Add-ActionLog 'cleanup.hibernate.disable' 'Cleanup' 'Command' 'Done' 'powercfg /hibernate off'
            Add-Rollback @{ Type = 'CommandNote'; Note = 'Re-enable hibernation with: powercfg /hibernate on' }
        }
    }

    if ($DisableReservedStorage) {
        if ($script:IsDryRun) {
            Add-ActionLog 'cleanup.reserved-storage.disable' 'Cleanup' 'Command' 'WouldRun' 'DISM /Set-ReservedStorageState /State:Disabled'
        } elseif ($PSCmdlet.ShouldProcess('Reserved Storage', 'Disable reserved storage')) {
            & dism.exe /Online /Set-ReservedStorageState /State:Disabled | Out-Null
            Add-ActionLog 'cleanup.reserved-storage.disable' 'Cleanup' 'Command' 'Done' 'Reserved storage disabled'
            Add-Rollback @{ Type = 'CommandNote'; Note = 'Re-enable reserved storage with: DISM /Online /Set-ReservedStorageState /State:Enabled' }
        }
    }

    if ($CleanupPreviousWindowsInstall -and (Test-Path "$env:SystemDrive\Windows.old")) {
        if ($script:IsDryRun) {
            Add-ActionLog 'cleanup.windows-old' 'Cleanup' 'Command' 'WouldRun' 'cleanmgr /verylowdisk'
        } elseif ($PSCmdlet.ShouldProcess('Windows.old', 'Run cleanup for previous Windows installation')) {
            Start-Process -FilePath "$env:SystemRoot\System32\cleanmgr.exe" -ArgumentList '/verylowdisk' -Wait
            Add-ActionLog 'cleanup.windows-old' 'Cleanup' 'Command' 'Done' 'cleanmgr /verylowdisk'
        }
    }
}

function New-RestorePointIfRequested {
    if (-not $RestorePoint) { return }
    if ($script:IsDryRun) {
        Add-ActionLog 'safety.restore-point' 'Safety' 'RestorePoint' 'WouldRun' 'Before WinDeepDebloat'
        return
    }
    if ($PSCmdlet.ShouldProcess('System Restore', 'Create restore point')) {
        Checkpoint-Computer -Description 'Before WinDeepDebloat' -RestorePointType 'MODIFY_SETTINGS'
        Add-ActionLog 'safety.restore-point' 'Safety' 'RestorePoint' 'Done' 'Before WinDeepDebloat'
    }
}

function Get-Inventory {
    $inventory = [ordered]@{}
    $inventory.Os = try { Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber, OSArchitecture } catch { $_.Exception.Message }
    $inventory.TopProcesses = try { Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 20 ProcessName, Id, @{Name='WorkingSetMB'; Expression = {[math]::Round($_.WorkingSet64 / 1MB, 1)}} } catch { $_.Exception.Message }
    $inventory.AppxPackages = try { Get-AppxPackage -AllUsers | Select-Object -First 400 Name, PackageFullName, NonRemovable } catch { $_.Exception.Message }
    $inventory.ProvisionedAppx = try { Get-AppxProvisionedPackage -Online | Select-Object DisplayName, PackageName } catch { $_.Exception.Message }
    $inventory.OptionalFeatures = try { Get-WindowsOptionalFeature -Online | Where-Object State -eq 'Enabled' | Select-Object FeatureName, State } catch { $_.Exception.Message }
    $inventory.Services = try { Get-Service | Select-Object Name, Status, StartType } catch { $_.Exception.Message }
    $inventory.StartupCommands = try { Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location, User } catch { $_.Exception.Message }
    $inventory.Disks = try { Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | Select-Object DeviceID, VolumeName, @{Name='FreeGB'; Expression = {[math]::Round($_.FreeSpace / 1GB, 1)}}, @{Name='SizeGB'; Expression = {[math]::Round($_.Size / 1GB, 1)}} } catch { $_.Exception.Message }
    return $inventory
}

function Save-Report {
    param([string]$Path)
    $script:Report.FinishedAt = (Get-Date).ToString('o')
    Ensure-Directory -Path (Split-Path -Parent $Path)
    $script:Report | ConvertTo-Json -Depth 12 | Set-Content -Path $Path -Encoding UTF8
    Write-Host "Report written to $Path"
}

function Test-ActionSelected {
    param($Action, [string]$OsTag)
    $actionCategories = @([string]$Action.category)
    $categoryOk = $Categories -contains 'All' -or ($actionCategories | Where-Object { $Categories -contains $_ }).Count -gt 0
    $featureId = if ($Action.PSObject.Properties.Name -contains 'featureId') { [string]$Action.featureId } else { '' }
    $explicitFeature = $Features -contains $featureId -or $Features -contains ([string]$Action.id)
    if (-not $categoryOk -and -not $explicitFeature) { return $false }

    $osSupport = Convert-ToArray $Action.osSupport
    if ($osSupport.Count -gt 0 -and $osSupport -notcontains $OsTag) { return $false }
    $build = Get-OsBuildNumber
    if (($Action.PSObject.Properties.Name -contains 'minBuild') -and $Action.minBuild -and $build -gt 0 -and $build -lt [int]$Action.minBuild) { return $false }
    if (($Action.PSObject.Properties.Name -contains 'maxBuild') -and $Action.maxBuild -and $build -gt 0 -and $build -gt [int]$Action.maxBuild) { return $false }

    if ($Action.id -eq 'optional.sandbox.enable') { return [bool]$EnableSandbox }
    if ($Action.id -eq 'optional.wsl.enable') { return [bool]$EnableWSL }
    if ($explicitFeature) { return $true }

    if ($Profile -eq 'Custom' -and -not $CustomManifest) { return $false }
    return (Convert-ToArray $Action.defaultProfiles) -contains $Profile
}

function Invoke-ManifestActions {
    param($Manifest, [string[]]$ProtectedServices)
    $osTag = Get-OsTag
    foreach ($action in (Convert-ToArray $Manifest.actions)) {
        if (-not (Test-ActionSelected -Action $action -OsTag $osTag)) { continue }
        try {
            if ($action.rebootRequired) { $script:Report.RebootRequired = $true }
            switch -Regex ([string]$action.type) {
                '^RegistryOperations$' { Invoke-RegistryOperationsAction -Action $action; break }
                '^Registry' { Invoke-RegistryAction -Action $action; break }
                '^Service' { Invoke-ServiceAction -Action $action -ProtectedServices $ProtectedServices; break }
                '^ScheduledTask' { Invoke-TaskAction -Action $action; break }
                '^OptionalFeature' { Invoke-OptionalFeatureAction -Action $action; break }
                default { Add-ActionLog $action.id $action.category $action.type 'Unsupported' 'No handler for action type.' }
            }
        } catch {
            Add-ActionLog $action.id $action.category $action.type 'Failed' $_.Exception.Message
            Add-ErrorLog $action.id $_.Exception.Message
        }
    }
}

function Invoke-Rollback {
    param([string]$Path)
    $run = Import-JsonFile -Path $Path
    $entries = @(Convert-ToArray $run.Rollback)
    [array]::Reverse($entries)
    foreach ($entry in $entries) {
        try {
            switch ([string]$entry.Type) {
                'Registry' {
                    if ($entry.Existed) {
                        Ensure-RegistryKey -Path ([string]$entry.Path)
                        $kind = if ($entry.Kind -eq 'DWord') { 'DWord' } else { 'String' }
                        if ([string]$entry.Name -eq '') {
                            Set-Item -Path ([string]$entry.Path) -Value $entry.Value
                        } else {
                            New-ItemProperty -Path ([string]$entry.Path) -Name ([string]$entry.Name) -Value $entry.Value -PropertyType $kind -Force | Out-Null
                        }
                        Add-ActionLog 'rollback.registry' 'Rollback' 'Registry' 'Done' "$($entry.Path)\$($entry.Name)"
                    } else {
                        Remove-ItemProperty -Path ([string]$entry.Path) -Name ([string]$entry.Name) -Force -ErrorAction SilentlyContinue
                        Add-ActionLog 'rollback.registry' 'Rollback' 'RegistryDelete' 'Done' "$($entry.Path)\$($entry.Name)"
                    }
                }
                'Service' {
                    if ($entry.StartupType) {
                        Set-Service -Name ([string]$entry.Name) -StartupType ([string]$entry.StartupType) -ErrorAction SilentlyContinue
                        Add-ActionLog 'rollback.service' 'Rollback' 'Service' 'Done' "$($entry.Name) -> $($entry.StartupType)"
                    }
                }
                'ScheduledTask' {
                    if ($entry.WasEnabled) {
                        Enable-ScheduledTask -TaskPath ([string]$entry.Path) -TaskName ([string]$entry.Name) | Out-Null
                        Add-ActionLog 'rollback.task' 'Rollback' 'ScheduledTask' 'Done' "$($entry.Path)$($entry.Name)"
                    }
                }
                'OptionalFeature' {
                    if ($entry.State -eq 'Enabled') {
                        Enable-WindowsOptionalFeature -Online -FeatureName ([string]$entry.Name) -NoRestart -All | Out-Null
                    } elseif ($entry.State -eq 'Disabled') {
                        Disable-WindowsOptionalFeature -Online -FeatureName ([string]$entry.Name) -NoRestart | Out-Null
                    }
                    Add-ActionLog 'rollback.optional-feature' 'Rollback' 'OptionalFeature' 'Done' "$($entry.Name) -> $($entry.State)"
                }
                'GitConfig' {
                    $git = Get-Command git -ErrorAction SilentlyContinue
                    if ($git) {
                        if ($entry.Existed) {
                            & $git.Source config --global ([string]$entry.Key) ([string]$entry.Value)
                        } else {
                            & $git.Source config --global --unset ([string]$entry.Key) 2>$null
                        }
                        Add-ActionLog 'rollback.git' 'Rollback' 'GitConfig' 'Done' ([string]$entry.Key)
                    }
                }
                default {
                    Add-ActionLog 'rollback.note' 'Rollback' ([string]$entry.Type) 'Manual' (($entry | ConvertTo-Json -Compress -Depth 5))
                }
            }
        } catch {
            Add-ActionLog 'rollback' 'Rollback' ([string]$entry.Type) 'Failed' $_.Exception.Message
            Add-ErrorLog 'rollback' $_.Exception.Message
        }
    }
}

try {
    if ($ImportConfig) {
        Import-RunConfig -Path $ImportConfig
    }

    $explicitFeatureSwitches = @()
    if ($DisableTelemetry) { $explicitFeatureSwitches += 'DisableTelemetry' }
    if ($DisableCopilot) { $explicitFeatureSwitches += 'DisableCopilot' }
    if ($HideTaskview) { $explicitFeatureSwitches += 'HideTaskview' }
    if ($DisableEdgeAI) { $explicitFeatureSwitches += 'DisableEdgeAI' }
    if ($DisableNotepadAI) { $explicitFeatureSwitches += 'DisableNotepadAI' }
    if ($DisablePaintAI) { $explicitFeatureSwitches += 'DisablePaintAI' }
    if ($DisableDeliveryOptimization) { $explicitFeatureSwitches += 'DisableDeliveryOptimization' }
    if ($explicitFeatureSwitches.Count -gt 0) {
        $Features = @($Features + $explicitFeatureSwitches | Sort-Object -Unique)
        $script:Report.Features = $Features
    }

    if ($RunDefaults -or $RunDefaultsLite) {
        $Profile = 'Balanced'
        $script:Report.Profile = $Profile
    }

    $manifestPath = if ($CustomManifest) { $CustomManifest } else { Join-Path $script:Root 'config/actions.json' }
    $manifests = Get-AllActionManifests -NativeManifestPath $manifestPath
    $allActions = Get-AllActions -Manifests $manifests

    if ($ListFeatures) { Show-FeatureList; return }
    if ($ListApps) { Show-AppList; return }
    if ($ListBrowsers) { Show-BrowserList; return }
    if ($ListStatus) { Show-StatusList; return }
    if ($Explain) { Show-Explanation -Id $Explain -Actions $allActions; return }
    if ($ExportConfig) { Export-RunConfig -Path $ExportConfig; return }

    if (-not (Test-IsWindows)) {
        throw 'WinDeepDebloat must be run on Windows. This host can only validate files and documentation.'
    }

    Ensure-Directory -Path $LogPath
    $reportPath = if ($DryRunReport) { $DryRunReport } else { Join-Path $LogPath "run-$(Get-Date -Format 'yyyyMMdd-HHmmss').json" }

    if ($Rollback) {
        Invoke-Rollback -Path $Rollback
        Save-Report -Path $reportPath
        return
    }

    $protected = Import-JsonFile -Path (Join-Path $script:Root 'config/protected-components.json')
    Initialize-ProtectedGroups -Config $protected

    $needsAdmin = -not $script:IsDryRun
    if ($needsAdmin -and -not (Test-IsAdmin)) {
        throw 'Run this script from an elevated PowerShell session. Use -DryRunReport for a non-mutating preview.'
    }

    Mount-DefaultUserHive
    New-RestorePointIfRequested

    Write-Host 'Collecting before inventory...'
    $script:Report.Inventory.Before = Get-Inventory

    Invoke-AppRemoval -ProtectedPatterns @(Convert-ToArray $protected.appxPatterns)
    Invoke-WingetBloatRemoval
    Invoke-StoreSearchSuggestionsDisable
    foreach ($manifest in $manifests) {
        Invoke-ManifestActions -Manifest $manifest -ProtectedServices @(Convert-ToArray $protected.services)
    }
    Invoke-StartupTrim
    Invoke-GitConfig
    Invoke-DevAppSetup
    Invoke-BrowserReplacement
    Invoke-Cleanup

    Write-Host 'Collecting after inventory...'
    $script:Report.Inventory.After = Get-Inventory
    Save-Report -Path $reportPath
} catch {
    Add-ErrorLog 'fatal' $_.Exception.Message
    Write-Error $_.Exception.Message
    try {
        $fallbackPath = if ($DryRunReport) { $DryRunReport } else { Join-Path $LogPath "failed-$(Get-Date -Format 'yyyyMMdd-HHmmss').json" }
        Save-Report -Path $fallbackPath
    } catch {
        Write-Warning "Could not save failure report: $($_.Exception.Message)"
    }
} finally {
    Dismount-DefaultUserHive
}
