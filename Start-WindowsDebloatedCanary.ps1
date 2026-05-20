#requires -version 5.1
<#
.SYNOPSIS
Native GUI launcher for Windows Debloated Canary.

.DESCRIPTION
Windows Debloated Canary is a WPF front end for Invoke-WinDeepDebloat.ps1. It
lets testers build a dry-run or apply command without memorizing the CLI flags.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
    throw 'Windows Debloated Canary GUI runs on Windows. Use tests/Test-Manifest.ps1 on non-Windows hosts.'
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$enginePath = Join-Path $root 'Invoke-WinDeepDebloat.ps1'

if (-not (Test-Path $enginePath)) {
    throw "Missing engine script: $enginePath"
}

function Import-CanaryJson {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return $null }
    return Get-Content -Path $Path -Raw | ConvertFrom-Json
}

function New-CanaryCheckBox {
    param(
        [string]$Content,
        [bool]$Checked = $false,
        [string]$ToolTip = ''
    )

    $box = New-Object System.Windows.Controls.CheckBox
    $box.Content = $Content
    $box.IsChecked = $Checked
    $box.Margin = '0,0,18,10'
    $box.Foreground = '#E8ECF3'
    $box.FontSize = 13
    if ($ToolTip) { $box.ToolTip = $ToolTip }
    return $box
}

function Add-CanaryText {
    param(
        [System.Windows.Controls.Panel]$Panel,
        [string]$Text,
        [int]$Size = 13,
        [string]$Color = '#AAB3C2',
        [string]$Weight = 'Normal'
    )

    $block = New-Object System.Windows.Controls.TextBlock
    $block.Text = $Text
    $block.FontSize = $Size
    $block.Foreground = $Color
    $block.FontWeight = $Weight
    $block.TextWrapping = 'Wrap'
    $block.Margin = '0,0,0,8'
    $Panel.Children.Add($block) | Out-Null
    return $block
}

function Join-CanaryArgs {
    param([string[]]$Args)
    $quoted = foreach ($arg in $Args) {
        if ($arg -match '[\s"]') { '"' + ($arg -replace '"', '\"') + '"' } else { $arg }
    }
    return ($quoted -join ' ')
}

$actions = Import-CanaryJson -Path (Join-Path $root 'config/actions.json')
$importedActions = Import-CanaryJson -Path (Join-Path $root 'config/actions.win11debloat.json')
$features = Import-CanaryJson -Path (Join-Path $root 'config/features.win11debloat.json')
$apps = Import-CanaryJson -Path (Join-Path $root 'config/apps.win11debloat.json')
$browsers = Import-CanaryJson -Path (Join-Path $root 'config/browsers.json')
$devApps = Import-CanaryJson -Path (Join-Path $root 'config/dev-apps.json')

$nativeActionCount = @($actions.actions).Count
$importedActionCount = @($importedActions.actions).Count
$featureCount = @($features.features).Count
$appCount = @($apps.apps).Count

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Windows Debloated Canary" Width="1120" Height="760" MinWidth="980" MinHeight="660"
        WindowStartupLocation="CenterScreen" Background="#0B0F17">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#F8FAFC"/>
      <Setter Property="Background" Value="#1E6BFF"/>
      <Setter Property="BorderBrush" Value="#3C82FF"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="16,10"/>
      <Setter Property="Margin" Value="0,0,10,0"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="MinHeight" Value="34"/>
      <Setter Property="Margin" Value="0,4,0,14"/>
    </Style>
  </Window.Resources>
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="320"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="#101722" Padding="24">
      <StackPanel>
        <TextBlock Text="Windows Debloated Canary" Foreground="#F8FAFC" FontSize="27" FontWeight="Bold" TextWrapping="Wrap" Margin="0,0,0,8"/>
        <TextBlock Text="Test Windows cleanup, debloat profiles, browser replacement, and developer setup through a reversible manifest engine." Foreground="#B7C0CE" FontSize="13" TextWrapping="Wrap" Margin="0,0,0,22"/>
        <Border Background="#172130" BorderBrush="#263449" BorderThickness="1" Padding="16" Margin="0,0,0,18">
          <StackPanel>
            <TextBlock Text="Manifest Coverage" Foreground="#F8FAFC" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,10"/>
            <TextBlock x:Name="StatsText" Foreground="#AAB3C2" FontSize="13" TextWrapping="Wrap"/>
          </StackPanel>
        </Border>
        <TextBlock Text="Profile" Foreground="#F8FAFC" FontWeight="SemiBold"/>
        <ComboBox x:Name="ProfileCombo">
          <ComboBoxItem Content="Balanced" IsSelected="True"/>
          <ComboBoxItem Content="Privacy"/>
          <ComboBoxItem Content="Gaming"/>
          <ComboBoxItem Content="MaxSpace"/>
          <ComboBoxItem Content="Custom"/>
        </ComboBox>
        <TextBlock Text="Browser" Foreground="#F8FAFC" FontWeight="SemiBold"/>
        <ComboBox x:Name="BrowserCombo"/>
        <TextBlock Text="Output" Foreground="#F8FAFC" FontWeight="SemiBold"/>
        <TextBox x:Name="OutputBox" Height="132" TextWrapping="Wrap" AcceptsReturn="True" IsReadOnly="True" Background="#0B0F17" Foreground="#C8D1DF" BorderBrush="#263449" Margin="0,4,0,14"/>
      </StackPanel>
    </Border>
    <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto">
      <StackPanel Margin="28">
        <TextBlock Text="Run Builder" Foreground="#F8FAFC" FontSize="22" FontWeight="Bold" Margin="0,0,0,6"/>
        <TextBlock Text="Preview first, then apply from an elevated PowerShell window when the generated command looks right." Foreground="#AAB3C2" FontSize="13" TextWrapping="Wrap" Margin="0,0,0,20"/>

        <UniformGrid Columns="2" Margin="0,0,0,12">
          <Border Background="#111A26" BorderBrush="#27364B" BorderThickness="1" Padding="18" Margin="0,0,10,10">
            <StackPanel>
              <TextBlock Text="Core switches" Foreground="#F8FAFC" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,12"/>
              <WrapPanel x:Name="CorePanel"/>
            </StackPanel>
          </Border>
          <Border Background="#111A26" BorderBrush="#27364B" BorderThickness="1" Padding="18" Margin="0,0,0,10">
            <StackPanel>
              <TextBlock Text="Risk-gated options" Foreground="#F8FAFC" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,12"/>
              <WrapPanel x:Name="RiskPanel"/>
            </StackPanel>
          </Border>
          <Border Background="#111A26" BorderBrush="#27364B" BorderThickness="1" Padding="18" Margin="0,0,10,10">
            <StackPanel>
              <TextBlock Text="Categories" Foreground="#F8FAFC" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,12"/>
              <WrapPanel x:Name="CategoryPanel"/>
            </StackPanel>
          </Border>
          <Border Background="#111A26" BorderBrush="#27364B" BorderThickness="1" Padding="18" Margin="0,0,0,10">
            <StackPanel>
              <TextBlock Text="Developer apps" Foreground="#F8FAFC" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,12"/>
              <WrapPanel x:Name="DevPanel"/>
            </StackPanel>
          </Border>
        </UniformGrid>

        <Border Background="#0F1622" BorderBrush="#27364B" BorderThickness="1" Padding="18" Margin="0,0,0,18">
          <StackPanel>
            <TextBlock Text="Generated command" Foreground="#F8FAFC" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,10"/>
            <TextBox x:Name="CommandBox" Height="84" TextWrapping="Wrap" AcceptsReturn="True" IsReadOnly="True" Background="#090D14" Foreground="#D8DEE9" BorderBrush="#263449" FontFamily="Consolas"/>
          </StackPanel>
        </Border>

        <StackPanel Orientation="Horizontal">
          <Button x:Name="PreviewButton" Content="Preview dry run"/>
          <Button x:Name="ApplyButton" Content="Apply elevated" Background="#0E9F6E" BorderBrush="#19B983"/>
          <Button x:Name="CopyButton" Content="Copy command" Background="#334155" BorderBrush="#475569"/>
          <Button x:Name="DocsButton" Content="Open README" Background="#334155" BorderBrush="#475569"/>
        </StackPanel>
      </StackPanel>
    </ScrollViewer>
  </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

$profileCombo = $window.FindName('ProfileCombo')
$browserCombo = $window.FindName('BrowserCombo')
$statsText = $window.FindName('StatsText')
$outputBox = $window.FindName('OutputBox')
$corePanel = $window.FindName('CorePanel')
$riskPanel = $window.FindName('RiskPanel')
$categoryPanel = $window.FindName('CategoryPanel')
$devPanel = $window.FindName('DevPanel')
$commandBox = $window.FindName('CommandBox')
$previewButton = $window.FindName('PreviewButton')
$applyButton = $window.FindName('ApplyButton')
$copyButton = $window.FindName('CopyButton')
$docsButton = $window.FindName('DocsButton')

$statsText.Text = "$nativeActionCount native actions, $importedActionCount imported actions, $featureCount feature toggles, $appCount imported app entries."

foreach ($browser in @($browsers.browsers)) {
    $item = New-Object System.Windows.Controls.ComboBoxItem
    $item.Content = "$($browser.name) [$($browser.id)]"
    $item.Tag = $browser.id
    $item.IsSelected = ($browser.id -eq $browsers.defaultBrowser)
    $browserCombo.Items.Add($item) | Out-Null
}

$state = @{}

foreach ($item in @(
    @{ Key = 'RunDefaults'; Label = 'Run balanced defaults'; Checked = $true; Tip = 'Use the Balanced profile and imported Win11Debloat defaults.' },
    @{ Key = 'RestorePoint'; Label = 'Create restore point'; Checked = $true; Tip = 'Ask Windows to create a restore point before changes.' },
    @{ Key = 'DisableEdgeBackground'; Label = 'Quiet Edge background'; Checked = $true; Tip = 'Disable Edge startup boost and background mode.' },
    @{ Key = 'DisableEdgePrompts'; Label = 'Reduce Edge prompts'; Checked = $true; Tip = 'Reduce first-run/default-browser prompts.' },
    @{ Key = 'RemoveEdgeShortcut'; Label = 'Remove Edge shortcut'; Checked = $false; Tip = 'Remove Edge desktop shortcuts when found.' },
    @{ Key = 'SetDefaultBrowser'; Label = 'Default app association'; Checked = $false; Tip = 'Import default-app associations for new users; current users still confirm in Settings.' }
)) {
    $box = New-CanaryCheckBox -Content $item.Label -Checked $item.Checked -ToolTip $item.Tip
    $state[$item.Key] = $box
    $corePanel.Children.Add($box) | Out-Null
}

foreach ($item in @(
    @{ Key = 'RemoveWingetBloat'; Label = 'Remove WinGet bloat'; Checked = $false },
    @{ Key = 'DisableHibernation'; Label = 'Disable hibernation'; Checked = $false },
    @{ Key = 'DisableReservedStorage'; Label = 'Disable reserved storage'; Checked = $false },
    @{ Key = 'CleanupPreviousWindowsInstall'; Label = 'Clean Windows.old'; Checked = $false },
    @{ Key = 'EnableSandbox'; Label = 'Enable Sandbox'; Checked = $false },
    @{ Key = 'EnableWSL'; Label = 'Enable WSL'; Checked = $false }
)) {
    $box = New-CanaryCheckBox -Content $item.Label -Checked $item.Checked
    $state[$item.Key] = $box
    $riskPanel.Children.Add($box) | Out-Null
}

foreach ($category in @('Apps', 'Privacy', 'AI', 'System', 'WindowsUpdate', 'Appearance', 'StartSearch', 'Taskbar', 'FileExplorer', 'Multitasking', 'Browsers', 'Cleanup', 'Startup')) {
    $box = New-CanaryCheckBox -Content $category -Checked $false
    $state["Category.$category"] = $box
    $categoryPanel.Children.Add($box) | Out-Null
}

foreach ($app in @($devApps.apps)) {
    $box = New-CanaryCheckBox -Content $app.name -Checked ([bool]$app.defaultSelected) -ToolTip $app.description
    $state["Dev.$($app.id)"] = $box
    $devPanel.Children.Add($box) | Out-Null
}

function Get-CanaryCommandArgs {
    $args = New-Object System.Collections.Generic.List[string]
    $selectedProfile = ([System.Windows.Controls.ComboBoxItem]$profileCombo.SelectedItem).Content
    $args.Add('-Profile') | Out-Null
    $args.Add([string]$selectedProfile) | Out-Null

    foreach ($key in @('RunDefaults', 'RestorePoint', 'RemoveEdgeShortcut', 'DisableEdgeBackground', 'DisableEdgePrompts', 'SetDefaultBrowser', 'RemoveWingetBloat', 'DisableHibernation', 'DisableReservedStorage', 'CleanupPreviousWindowsInstall', 'EnableSandbox', 'EnableWSL')) {
        if ($state[$key].IsChecked) { $args.Add("-$key") | Out-Null }
    }

    $categories = foreach ($category in @('Apps', 'Privacy', 'AI', 'System', 'WindowsUpdate', 'Appearance', 'StartSearch', 'Taskbar', 'FileExplorer', 'Multitasking', 'Browsers', 'Cleanup', 'Startup')) {
        if ($state["Category.$category"].IsChecked) { $category }
    }
    if (@($categories).Count -gt 0) {
        $args.Add('-Categories') | Out-Null
        $args.Add(($categories -join ',')) | Out-Null
    }

    $selectedBrowser = [System.Windows.Controls.ComboBoxItem]$browserCombo.SelectedItem
    if ($selectedBrowser -and $selectedBrowser.Tag -and $selectedBrowser.Tag -ne 'none') {
        $args.Add('-OfferBrowserReplacement') | Out-Null
        $args.Add('-PreferredBrowser') | Out-Null
        $args.Add([string]$selectedBrowser.Tag) | Out-Null
    }

    $selectedDevApps = foreach ($app in @($devApps.apps)) {
        if ($state["Dev.$($app.id)"].IsChecked) { $app.id }
    }
    if (@($selectedDevApps).Count -gt 0) {
        $args.Add('-OfferDevApps') | Out-Null
        $args.Add('-DevApps') | Out-Null
        $args.Add(($selectedDevApps -join ',')) | Out-Null
    }

    return [string[]]$args
}

function Update-CanaryCommand {
    $previewPath = Join-Path $env:TEMP 'windows-debloated-canary-preview.json'
    $args = @('-ExecutionPolicy', 'Bypass', '-File', $enginePath) + (Get-CanaryCommandArgs) + @('-DryRunReport', $previewPath)
    $commandBox.Text = "powershell.exe $(Join-CanaryArgs -Args $args)"
}

foreach ($control in $state.Values) {
    $control.Add_Click({ Update-CanaryCommand })
}
$profileCombo.Add_SelectionChanged({ Update-CanaryCommand })
$browserCombo.Add_SelectionChanged({ Update-CanaryCommand })

$previewButton.Add_Click({
    try {
        $previewPath = Join-Path $env:TEMP 'windows-debloated-canary-preview.json'
        $args = @('-ExecutionPolicy', 'Bypass', '-File', $enginePath) + (Get-CanaryCommandArgs) + @('-DryRunReport', $previewPath)
        $outputBox.Text = "Running dry run...`r`n$enginePath"
        $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $args -Wait -PassThru -WindowStyle Hidden
        $outputBox.Text = "Dry run finished with exit code $($process.ExitCode).`r`nReport: $previewPath"
    } catch {
        $outputBox.Text = $_.Exception.Message
    }
})

$applyButton.Add_Click({
    $args = @('-NoExit', '-ExecutionPolicy', 'Bypass', '-File', $enginePath) + (Get-CanaryCommandArgs)
    Start-Process -FilePath 'powershell.exe' -ArgumentList $args -Verb RunAs
})

$copyButton.Add_Click({
    [System.Windows.Clipboard]::SetText($commandBox.Text)
    $outputBox.Text = 'Command copied to clipboard.'
})

$docsButton.Add_Click({
    Start-Process -FilePath (Join-Path $root 'README.md')
})

Update-CanaryCommand
$window.ShowDialog() | Out-Null
