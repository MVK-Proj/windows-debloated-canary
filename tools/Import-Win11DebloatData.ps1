#requires -version 5.1
[CmdletBinding()]
param(
    [string]$SourceRoot = (Join-Path (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)) 'Win11Debloat-master'),
    [string]$OutputRoot = (Join-Path (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)) 'config')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Read-RegFile {
    param([string]$Path)
    if (-not $Path -or -not (Test-Path $Path)) { return $null }
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xff -and $bytes[1] -eq 0xfe) {
        return [Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
    }
    return [Text.Encoding]::UTF8.GetString($bytes)
}

function Convert-HexBytes {
    param([string]$Bytes)
    return @($Bytes.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ } | ForEach-Object { [Convert]::ToInt32($_, 16) })
}

function Convert-RegValue {
    param([string]$Value)
    if ($Value -eq '-') { return @{ operation = 'DeleteValue' } }
    if ($Value -match '^dword:(?<v>[0-9a-fA-F]{1,8})$') { return @{ operation = 'SetValue'; valueType = 'DWord'; valueData = [Convert]::ToInt32($matches.v, 16) } }
    if ($Value -match '^qword:(?<v>[0-9a-fA-F]{1,16})$') { return @{ operation = 'SetValue'; valueType = 'QWord'; valueData = [Convert]::ToInt64($matches.v, 16) } }
    if ($Value -match '^hex:(?<v>[0-9a-fA-F,\s]+)$') { return @{ operation = 'SetValue'; valueType = 'Binary'; valueData = @(Convert-HexBytes $matches.v) } }
    if ($Value -match '^"(?<v>.*)"$') { return @{ operation = 'SetValue'; valueType = 'String'; valueData = $matches.v.Replace('\"', '"').Replace('\\', '\') } }
    return @{ operation = 'Unsupported'; valueType = 'Unsupported'; valueData = $Value }
}

function Convert-RegFileToOperations {
    param([string]$Path)
    $content = Read-RegFile -Path $Path
    if ($null -eq $content) { return @() }

    $rawLines = $content -split "`r?`n"
    $lines = New-Object System.Collections.Generic.List[string]
    for ($i = 0; $i -lt $rawLines.Count; $i++) {
        $line = $rawLines[$i]
        while ($line.EndsWith('\') -and $i + 1 -lt $rawLines.Count) {
            $line = $line.Substring(0, $line.Length - 1) + $rawLines[++$i]
        }
        $lines.Add($line.Trim()) | Out-Null
    }

    $operations = New-Object System.Collections.Generic.List[object]
    $currentKey = $null
    $deletedKey = $false

    foreach ($line in $lines) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith(';') -or $line -match '^Windows Registry Editor Version') { continue }
        if ($line -match '^\[(?<delete>-)?(?<key>[^\]]+)\]$') {
            $currentKey = $matches.key.Trim()
            $deletedKey = $matches.delete -eq '-'
            if ($deletedKey) { $operations.Add([ordered]@{ operation = 'DeleteKey'; keyPath = $currentKey }) | Out-Null }
            continue
        }
        if (-not $currentKey -or $deletedKey) { continue }
        if ($line -notmatch '^(?<name>@|"[^"]+")=(?<value>.*)$') { continue }
        $name = if ($matches.name -eq '@') { '' } else { $matches.name.Trim('"') }
        $parsed = Convert-RegValue -Value $matches.value.Trim()
        $parsed.keyPath = $currentKey
        $parsed.valueName = $name
        $operations.Add([ordered]$parsed) | Out-Null
    }
    return @($operations)
}

function Convert-Category {
    param([string]$Category)
    switch ($Category) {
        'Privacy & Suggested Content' { 'Privacy'; break }
        'Start Menu & Search' { 'StartSearch'; break }
        'Windows Update' { 'WindowsUpdate'; break }
        'File Explorer' { 'FileExplorer'; break }
        'Multi-tasking' { 'Multitasking'; break }
        'Optional Windows Features' { 'OptionalFeatures'; break }
        'Gaming' { 'Apps'; break }
        'Other' { 'System'; break }
        default { if ($Category) { $Category } else { 'Win11Debloat' } }
    }
}

if (-not (Test-Path $SourceRoot)) { throw "Win11Debloat source folder not found: $SourceRoot" }
if (-not (Test-Path $OutputRoot)) { New-Item -Path $OutputRoot -ItemType Directory -Force | Out-Null }

$featuresConfig = Get-Content -Path (Join-Path $SourceRoot 'Config/Features.json') -Raw | ConvertFrom-Json
$appsConfig = Get-Content -Path (Join-Path $SourceRoot 'Config/Apps.json') -Raw | ConvertFrom-Json
$defaultsConfig = Get-Content -Path (Join-Path $SourceRoot 'Config/DefaultSettings.json') -Raw | ConvertFrom-Json
$defaultSet = @{}
foreach ($setting in @($defaultsConfig.Settings | Where-Object { $_.Value })) { $defaultSet[$setting.Name] = $true }

$source = [ordered]@{
    name = 'Raphire Win11Debloat'
    localPath = 'Win11Debloat-master'
    upstream = 'https://github.com/Raphire/Win11Debloat'
    importedAt = (Get-Date).ToString('o')
}

$features = @($featuresConfig.Features | ForEach-Object {
    [ordered]@{
        featureId = $_.FeatureId
        label = $_.Label
        tooltip = if ($_.ToolTip) { $_.ToolTip } else { '' }
        category = $_.Category
        mappedCategory = Convert-Category $_.Category
        registryKey = $_.RegistryKey
        registryUndoKey = $_.RegistryUndoKey
        minBuild = $_.MinVersion
        maxBuild = $_.MaxVersion
        requiresReboot = [bool]$_.RequiresReboot
        priority = $_.Priority
        defaultSelected = $defaultSet.ContainsKey($_.FeatureId)
        applyText = $_.ApplyText
    }
})

$actions = @($featuresConfig.Features | Where-Object { $_.RegistryKey } | ForEach-Object {
    $reg = Join-Path (Join-Path $SourceRoot 'Regfiles') $_.RegistryKey
    $undo = if ($_.RegistryUndoKey) { Join-Path (Join-Path $SourceRoot 'Regfiles/Undo') $_.RegistryUndoKey } else { $null }
    $sysprep = Join-Path (Join-Path $SourceRoot 'Regfiles/Sysprep') $_.RegistryKey
    [ordered]@{
        id = "win11debloat.$($_.FeatureId)"
        featureId = $_.FeatureId
        category = Convert-Category $_.Category
        win11DebloatCategory = $_.Category
        description = $_.Label
        tooltip = if ($_.ToolTip) { $_.ToolTip } else { '' }
        risk = if ($_.Label -match 'NOT RECOMMENDED|WARNING') { 'High' } else { 'Medium' }
        defaultProfiles = if ($defaultSet.ContainsKey($_.FeatureId)) { @('Balanced', 'Privacy', 'Gaming', 'MaxSpace') } else { @() }
        type = 'RegistryOperations'
        sourceRegFile = $_.RegistryKey
        undoRegFile = $_.RegistryUndoKey
        operations = @(Convert-RegFileToOperations $reg)
        undoOperations = @(Convert-RegFileToOperations $undo)
        sysprepOperations = @(Convert-RegFileToOperations $sysprep)
        requiresAdmin = $true
        osSupport = @('Windows10', 'Windows11')
        minBuild = $_.MinVersion
        maxBuild = $_.MaxVersion
        rebootRequired = [bool]$_.RequiresReboot
        source = 'Win11Debloat'
    }
})

[ordered]@{ schemaVersion = 1; source = $source; version = $appsConfig.Version; apps = @($appsConfig.Apps | ForEach-Object { [ordered]@{ friendlyName = $_.FriendlyName; appId = $_.AppId; description = $_.Description; selectedByDefault = [bool]$_.SelectedByDefault; recommendation = $_.Recommendation } }) } |
    ConvertTo-Json -Depth 20 | Set-Content -Path (Join-Path $OutputRoot 'apps.win11debloat.json') -Encoding UTF8
[ordered]@{ schemaVersion = 1; source = $source; version = $featuresConfig.Version; categories = $featuresConfig.Categories; uiGroups = $featuresConfig.UiGroups; features = $features } |
    ConvertTo-Json -Depth 20 | Set-Content -Path (Join-Path $OutputRoot 'features.win11debloat.json') -Encoding UTF8
[ordered]@{ schemaVersion = 1; source = $source; version = $defaultsConfig.Version; settings = $defaultsConfig.Settings } |
    ConvertTo-Json -Depth 20 | Set-Content -Path (Join-Path $OutputRoot 'defaults.win11debloat.json') -Encoding UTF8
[ordered]@{ schemaVersion = 1; source = $source; actions = $actions } |
    ConvertTo-Json -Depth 30 | Set-Content -Path (Join-Path $OutputRoot 'actions.win11debloat.json') -Encoding UTF8

Write-Host "Imported Win11Debloat data: $(@($appsConfig.Apps).Count) apps, $(@($featuresConfig.Features).Count) features, $(@($actions).Count) registry-backed actions."
