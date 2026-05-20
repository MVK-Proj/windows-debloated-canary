#requires -version 5.1
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [ValidateSet('Conservative', 'Balanced', 'Aggressive')]
    [string]$Profile = 'Balanced',

    [ValidateSet('All', 'Apps', 'Privacy', 'Services', 'Tasks', 'Cleanup', 'Git')]
    [string[]]$Only = @('All'),

    [switch]$DryRun,
    [switch]$CreateRestorePoint,
    [switch]$ConfigureGit,
    [switch]$RemoveEdge,
    [switch]$RemoveStoreApps,
    [string]$ReportPath = "$env:ProgramData\WindowsSlimmer\Reports\windows-slimmer-$(Get-Date -Format 'yyyyMMdd-HHmmss').json"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:Report = [ordered]@{
    StartedAt = (Get-Date).ToString('o')
    Computer = $env:COMPUTERNAME
    User = "$env:USERDOMAIN\$env:USERNAME"
    Profile = $Profile
    DryRun = [bool]$DryRun
    Actions = New-Object System.Collections.Generic.List[object]
    Errors = New-Object System.Collections.Generic.List[object]
}

function Add-ReportAction {
    param(
        [string]$Area,
        [string]$Name,
        [string]$Action,
        [string]$Status,
        [string]$Detail = ''
    )

    $script:Report.Actions.Add([ordered]@{
        Time = (Get-Date).ToString('o')
        Area = $Area
        Name = $Name
        Action = $Action
        Status = $Status
        Detail = $Detail
    }) | Out-Null
}

function Add-ReportError {
    param([string]$Area, [string]$Name, [string]$Message)
    $script:Report.Errors.Add([ordered]@{
        Time = (Get-Date).ToString('o')
        Area = $Area
        Name = $Name
        Message = $Message
    }) | Out-Null
}

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-Step {
    param(
        [string]$Area,
        [string]$Name,
        [string]$Action,
        [scriptblock]$ScriptBlock
    )

    try {
        if ($DryRun) {
            Add-ReportAction -Area $Area -Name $Name -Action $Action -Status 'WouldRun'
            Write-Host "[dry-run] $Area :: $Action :: $Name"
            return
        }

        if ($PSCmdlet.ShouldProcess($Name, "$Area - $Action")) {
            & $ScriptBlock
            Add-ReportAction -Area $Area -Name $Name -Action $Action -Status 'Done'
            Write-Host "[done] $Area :: $Action :: $Name"
        } else {
            Add-ReportAction -Area $Area -Name $Name -Action $Action -Status 'Skipped'
        }
    } catch {
        Add-ReportAction -Area $Area -Name $Name -Action $Action -Status 'Failed' -Detail $_.Exception.Message
        Add-ReportError -Area $Area -Name $Name -Message $_.Exception.Message
        Write-Warning "$Area :: $Name failed: $($_.Exception.Message)"
    }
}

function Ensure-RegistryKey {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }
}

function Set-RegistryDword {
    param([string]$Path, [string]$Name, [int]$Value)
    Invoke-Step -Area 'Privacy' -Name "$Path\$Name" -Action "Set DWORD $Value" -ScriptBlock {
        Ensure-RegistryKey -Path $Path
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType DWord -Force | Out-Null
    }
}

function Remove-AppxPattern {
    param([string]$Pattern)

    Invoke-Step -Area 'Apps' -Name $Pattern -Action 'Remove installed Appx packages' -ScriptBlock {
        $packages = Get-AppxPackage -AllUsers -Name $Pattern -ErrorAction SilentlyContinue
        foreach ($package in $packages) {
            try {
                Remove-AppxPackage -Package $package.PackageFullName -AllUsers -ErrorAction Stop
                Add-ReportAction -Area 'Apps' -Name $package.PackageFullName -Action 'Remove-AppxPackage' -Status 'Done'
            } catch {
                Add-ReportAction -Area 'Apps' -Name $package.PackageFullName -Action 'Remove-AppxPackage' -Status 'Failed' -Detail $_.Exception.Message
            }
        }
    }

    Invoke-Step -Area 'Apps' -Name $Pattern -Action 'Remove provisioned Appx packages' -ScriptBlock {
        $provisioned = Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like $Pattern }
        foreach ($package in $provisioned) {
            try {
                Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null
                Add-ReportAction -Area 'Apps' -Name $package.PackageName -Action 'Remove-AppxProvisionedPackage' -Status 'Done'
            } catch {
                Add-ReportAction -Area 'Apps' -Name $package.PackageName -Action 'Remove-AppxProvisionedPackage' -Status 'Failed' -Detail $_.Exception.Message
            }
        }
    }
}

function Disable-ServiceIfPresent {
    param([string]$Name)
    Invoke-Step -Area 'Services' -Name $Name -Action 'Stop and disable service' -ScriptBlock {
        $service = Get-Service -Name $Name -ErrorAction SilentlyContinue
        if (-not $service) {
            Add-ReportAction -Area 'Services' -Name $Name -Action 'Lookup' -Status 'NotFound'
            return
        }

        if ($service.Status -ne 'Stopped') {
            Stop-Service -Name $Name -Force -ErrorAction SilentlyContinue
        }
        Set-Service -Name $Name -StartupType Disabled
    }
}

function Disable-TaskIfPresent {
    param([string]$TaskPath, [string]$TaskName)
    Invoke-Step -Area 'Tasks' -Name "$TaskPath$TaskName" -Action 'Disable scheduled task' -ScriptBlock {
        $task = Get-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction SilentlyContinue
        if (-not $task) {
            Add-ReportAction -Area 'Tasks' -Name "$TaskPath$TaskName" -Action 'Lookup' -Status 'NotFound'
            return
        }
        Disable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName | Out-Null
    }
}

function Invoke-Apps {
    $patterns = @(
        'Clipchamp.Clipchamp',
        'Microsoft.BingNews',
        'Microsoft.BingWeather',
        'Microsoft.GetHelp',
        'Microsoft.Getstarted',
        'Microsoft.MicrosoftOfficeHub',
        'Microsoft.MicrosoftSolitaireCollection',
        'Microsoft.People',
        'Microsoft.PowerAutomateDesktop',
        'Microsoft.Todos',
        'Microsoft.WindowsFeedbackHub',
        'Microsoft.WindowsMaps',
        'Microsoft.YourPhone',
        'Microsoft.ZuneMusic',
        'Microsoft.ZuneVideo',
        'MicrosoftWindows.Client.WebExperience',
        'MSTeams'
    )

    if ($Profile -in @('Balanced', 'Aggressive')) {
        $patterns += @(
            'Microsoft.GamingApp',
            'Microsoft.Xbox*',
            'MicrosoftCorporationII.MicrosoftFamily',
            'MicrosoftCorporationII.QuickAssist'
        )
    }

    if ($Profile -eq 'Aggressive') {
        $patterns += @(
            'Microsoft.549981C3F5F10',
            'Microsoft.Microsoft3DViewer',
            'Microsoft.MixedReality.Portal',
            'Microsoft.OneConnect',
            'Microsoft.SkypeApp',
            'Microsoft.WindowsSoundRecorder'
        )
    }

    if ($RemoveStoreApps) {
        $patterns += @('Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp')
    }

    if ($RemoveEdge) {
        $patterns += @('Microsoft.MicrosoftEdge.Stable', 'Microsoft.MicrosoftEdgeDevToolsClient')
    }

    $patterns | Sort-Object -Unique | ForEach-Object { Remove-AppxPattern -Pattern $_ }
}

function Invoke-Privacy {
    Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
    Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'DisableTelemetryOptInSettingsUx' 1
    Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' 'DisabledByGroupPolicy' 1
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
    Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableActivityFeed' 0
    Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' 0
    Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'UploadUserActivities' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'CortanaConsent' 0
    Set-RegistryDword 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarDa' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarMn' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'ContentDeliveryAllowed' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'OemPreInstalledAppsEnabled' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'PreInstalledAppsEnabled' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SilentInstalledAppsEnabled' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338388Enabled' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338389Enabled' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-353698Enabled' 0
    Set-RegistryDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SystemPaneSuggestionsEnabled' 0

    if ($Profile -in @('Balanced', 'Aggressive')) {
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent' 1
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding' 1
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Chat' 'ChatIcon' 3
        Set-RegistryDword 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch' 1
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana' 0
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'AITEnable' 0
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'DisableInventory' 1
    }

    if ($Profile -eq 'Aggressive') {
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting' 'Disabled' 1
        Set-RegistryDword 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows' 'CEIPEnable' 0
    }
}

function Invoke-Services {
    @('DiagTrack', 'dmwappushservice', 'RetailDemo') | ForEach-Object { Disable-ServiceIfPresent $_ }

    if ($Profile -in @('Balanced', 'Aggressive')) {
        @('MapsBroker', 'XblAuthManager', 'XblGameSave', 'XboxGipSvc', 'XboxNetApiSvc') | ForEach-Object {
            Disable-ServiceIfPresent $_
        }
    }

    if ($Profile -eq 'Aggressive') {
        @('WSearch', 'SysMain') | ForEach-Object { Disable-ServiceIfPresent $_ }
    }
}

function Invoke-Tasks {
    $tasks = @(
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'Microsoft Compatibility Appraiser' },
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'ProgramDataUpdater' },
        @{ Path = '\Microsoft\Windows\Autochk\'; Name = 'Proxy' },
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'Consolidator' },
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'KernelCeipTask' },
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'UsbCeip' },
        @{ Path = '\Microsoft\Windows\DiskDiagnostic\'; Name = 'Microsoft-Windows-DiskDiagnosticDataCollector' }
    )

    if ($Profile -in @('Balanced', 'Aggressive')) {
        $tasks += @(
            @{ Path = '\Microsoft\Windows\Feedback\Siuf\'; Name = 'DmClient' },
            @{ Path = '\Microsoft\Windows\Feedback\Siuf\'; Name = 'DmClientOnScenarioDownload' },
            @{ Path = '\Microsoft\Windows\Windows Error Reporting\'; Name = 'QueueReporting' },
            @{ Path = '\Microsoft\Windows\Maps\'; Name = 'MapsToastTask' },
            @{ Path = '\Microsoft\Windows\Maps\'; Name = 'MapsUpdateTask' }
        )
    }

    if ($Profile -eq 'Aggressive') {
        $tasks += @(
            @{ Path = '\Microsoft\Windows\Power Efficiency Diagnostics\'; Name = 'AnalyzeSystem' },
            @{ Path = '\Microsoft\Windows\Shell\'; Name = 'FamilySafetyMonitor' },
            @{ Path = '\Microsoft\Windows\Shell\'; Name = 'FamilySafetyRefreshTask' }
        )
    }

    foreach ($task in $tasks) {
        Disable-TaskIfPresent -TaskPath $task.Path -TaskName $task.Name
    }
}

function Invoke-Cleanup {
    Invoke-Step -Area 'Cleanup' -Name "$env:TEMP" -Action 'Remove temp files' -ScriptBlock {
        Get-ChildItem -Path $env:TEMP -Force -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }

    Invoke-Step -Area 'Cleanup' -Name "$env:WINDIR\Temp" -Action 'Remove Windows temp files' -ScriptBlock {
        Get-ChildItem -Path "$env:WINDIR\Temp" -Force -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }

    Invoke-Step -Area 'Cleanup' -Name 'DISM component cleanup' -Action 'Start component cleanup' -ScriptBlock {
        & dism.exe /Online /Cleanup-Image /StartComponentCleanup | Out-Host
    }

    Invoke-Step -Area 'Cleanup' -Name 'Storage Sense' -Action 'Start low disk cleanup if available' -ScriptBlock {
        $storageSense = "$env:SystemRoot\System32\cleanmgr.exe"
        if (Test-Path $storageSense) {
            Start-Process -FilePath $storageSense -ArgumentList '/verylowdisk' -Wait
        } else {
            Add-ReportAction -Area 'Cleanup' -Name 'cleanmgr.exe' -Action 'Lookup' -Status 'NotFound'
        }
    }
}

function Invoke-GitConfig {
    Invoke-Step -Area 'Git' -Name 'git.exe' -Action 'Apply global Git defaults' -ScriptBlock {
        $git = Get-Command git.exe -ErrorAction SilentlyContinue
        if (-not $git) {
            Add-ReportAction -Area 'Git' -Name 'git.exe' -Action 'Lookup' -Status 'NotFound'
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
            'maintenance.auto' = 'true'
            'gc.auto' = '256'
        }

        foreach ($key in $pairs.Keys) {
            & $git.Source config --global $key $pairs[$key]
            Add-ReportAction -Area 'Git' -Name $key -Action 'git config --global' -Status 'Done' -Detail $pairs[$key]
        }
    }
}

function New-RestorePointIfRequested {
    if (-not $CreateRestorePoint -or $DryRun) {
        return
    }

    Invoke-Step -Area 'Safety' -Name 'WindowsSlimmer restore point' -Action 'Create restore point' -ScriptBlock {
        Checkpoint-Computer -Description 'Before Windows Slimmer' -RestorePointType 'MODIFY_SETTINGS'
    }
}

function Save-Report {
    $script:Report.FinishedAt = (Get-Date).ToString('o')
    $directory = Split-Path -Parent $ReportPath
    if (-not (Test-Path $directory)) {
        New-Item -Path $directory -ItemType Directory -Force | Out-Null
    }
    $script:Report | ConvertTo-Json -Depth 8 | Set-Content -Path $ReportPath -Encoding UTF8
    Write-Host "Report written to $ReportPath"
}

try {
    if (-not (Test-IsAdmin)) {
        throw 'Run this script from an elevated PowerShell session.'
    }

    New-RestorePointIfRequested

    $runAll = $Only -contains 'All'
    if ($runAll -or $Only -contains 'Apps') { Invoke-Apps }
    if ($runAll -or $Only -contains 'Privacy') { Invoke-Privacy }
    if ($runAll -or $Only -contains 'Services') { Invoke-Services }
    if ($runAll -or $Only -contains 'Tasks') { Invoke-Tasks }
    if ($runAll -or $Only -contains 'Cleanup') { Invoke-Cleanup }
    if ($ConfigureGit -or $Only -contains 'Git') { Invoke-GitConfig }
} catch {
    Add-ReportError -Area 'Fatal' -Name 'Invoke-WindowsSlimmer' -Message $_.Exception.Message
    Write-Error $_.Exception.Message
} finally {
    Save-Report
}
