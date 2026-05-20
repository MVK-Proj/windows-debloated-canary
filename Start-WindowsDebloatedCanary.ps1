#requires -version 5.1
<#
.SYNOPSIS
Native GUI launcher for Windows Debloated Canary.

.DESCRIPTION
Windows Debloated Canary is a WPF front end for Invoke-WinDeepDebloat.ps1. It
uses standard Windows controls and system colors so it feels like a Windows
10/11 utility while keeping every generated command visible to testers.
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

function Get-CanaryStatus {
    param(
        [object]$StatusConfig,
        [string]$Id,
        [string]$Fallback = 'Beta'
    )

    $match = @($StatusConfig.features | Where-Object { $_.id -eq $Id } | Select-Object -First 1)
    if ($match.Count -gt 0) { return [string]$match[0].status }
    return $Fallback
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
    $box.Margin = '0,0,18,8'
    $box.MinHeight = 24
    $box.VerticalContentAlignment = 'Center'
    if ($ToolTip) { $box.ToolTip = $ToolTip }
    return $box
}

function Join-CanaryArgs {
    param([string[]]$Args)
    $quoted = foreach ($arg in $Args) {
        if ($arg -match '[\s'']') { "'" + ($arg -replace "'", "''") + "'" } else { $arg }
    }
    return ($quoted -join ' ')
}

$actions = Import-CanaryJson -Path (Join-Path $root 'config/actions.json')
$importedActions = Import-CanaryJson -Path (Join-Path $root 'config/actions.win11debloat.json')
$features = Import-CanaryJson -Path (Join-Path $root 'config/features.win11debloat.json')
$apps = Import-CanaryJson -Path (Join-Path $root 'config/apps.win11debloat.json')
$browsers = Import-CanaryJson -Path (Join-Path $root 'config/browsers.json')
$devApps = Import-CanaryJson -Path (Join-Path $root 'config/dev-apps.json')
$statusConfig = Import-CanaryJson -Path (Join-Path $root 'config/feature-status.json')

$nativeActionCount = @($actions.actions).Count
$importedActionCount = @($importedActions.actions).Count
$featureCount = @($features.features).Count
$appCount = @($apps.apps).Count

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Windows Debloated Canary" Width="1080" Height="760" MinWidth="940" MinHeight="640"
        WindowStartupLocation="CenterScreen"
        Background="{DynamicResource {x:Static SystemColors.ControlBrushKey}}"
        FontFamily="Segoe UI" FontSize="12"
        UseLayoutRounding="True" SnapsToDevicePixels="True">
  <DockPanel LastChildFill="True">
    <Border DockPanel.Dock="Top" Padding="18,14" BorderThickness="0,0,0,1"
            BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
            Background="{DynamicResource {x:Static SystemColors.WindowBrushKey}}">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <StackPanel>
          <TextBlock Text="Windows Debloated Canary" FontSize="22" FontWeight="SemiBold"
                     Foreground="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"/>
          <TextBlock Text="Preview, test, and apply Windows debloat profiles with native Windows controls."
                     Margin="0,3,0,0" Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"/>
        </StackPanel>
        <TextBlock x:Name="StatsText" Grid.Column="1" VerticalAlignment="Center" TextAlignment="Right"
                   Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"/>
      </Grid>
    </Border>

    <Border DockPanel.Dock="Bottom" Padding="14" BorderThickness="0,1,0,0"
            BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
            Background="{DynamicResource {x:Static SystemColors.WindowBrushKey}}">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <TextBlock x:Name="OutputBox" VerticalAlignment="Center" TextWrapping="Wrap"
                   Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                   Text="Ready. Start with a dry run before applying changes."/>
        <StackPanel Grid.Column="1" Orientation="Horizontal" Margin="16,0,0,0">
          <Button x:Name="PreviewButton" Content="Preview dry run" MinWidth="118" Margin="0,0,8,0" IsDefault="True"/>
          <Button x:Name="ApplyButton" Content="Apply elevated" MinWidth="118" Margin="0,0,8,0"/>
          <Button x:Name="CopyButton" Content="Copy command" MinWidth="112" Margin="0,0,8,0"/>
          <Button x:Name="DocsButton" Content="Open README" MinWidth="108"/>
        </StackPanel>
      </Grid>
    </Border>

    <TabControl x:Name="MainTabs" Margin="14">
      <TabItem Header="Run">
        <Grid Margin="12">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="300"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>

          <StackPanel Grid.Column="0" Margin="0,0,14,0">
            <GroupBox Header="Profile" Padding="12" Margin="0,0,0,12">
              <StackPanel>
                <TextBlock Text="Choose a preset before selecting optional test features." TextWrapping="Wrap"
                           Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}" Margin="0,0,0,8"/>
                <ComboBox x:Name="ProfileCombo" MinHeight="28">
                  <ComboBoxItem Content="Balanced" IsSelected="True"/>
                  <ComboBoxItem Content="Privacy"/>
                  <ComboBoxItem Content="Gaming"/>
                  <ComboBoxItem Content="MaxSpace"/>
                  <ComboBoxItem Content="Custom"/>
                </ComboBox>
              </StackPanel>
            </GroupBox>

            <GroupBox Header="Browser" Padding="12" Margin="0,0,0,12">
              <StackPanel>
                <ComboBox x:Name="BrowserCombo" MinHeight="28"/>
                <TextBlock x:Name="BrowserStatusText" Margin="0,8,0,0" TextWrapping="Wrap"
                           Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"/>
              </StackPanel>
            </GroupBox>

            <GroupBox Header="Command" Padding="12">
              <TextBox x:Name="CommandBox" Height="158" TextWrapping="Wrap" AcceptsReturn="True"
                       IsReadOnly="True" FontFamily="Consolas" VerticalScrollBarVisibility="Auto"/>
            </GroupBox>
          </StackPanel>

          <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto">
            <StackPanel>
              <GroupBox Header="Core options" Padding="12" Margin="0,0,0,12">
                <WrapPanel x:Name="CorePanel"/>
              </GroupBox>

              <GroupBox Header="Test and risk-gated options" Padding="12" Margin="0,0,0,12">
                <StackPanel>
                  <TextBlock Text="Alpha and Beta switches should be previewed first and tested on disposable machines before daily use."
                             TextWrapping="Wrap" Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}" Margin="0,0,0,10"/>
                  <WrapPanel x:Name="RiskPanel"/>
                </StackPanel>
              </GroupBox>

              <GroupBox Header="Categories" Padding="12" Margin="0,0,0,12">
                <WrapPanel x:Name="CategoryPanel"/>
              </GroupBox>

              <GroupBox Header="Developer apps" Padding="12">
                <StackPanel>
                  <TextBlock Text="Developer setup is Alpha and always opt-in. It never runs during ordinary debloat unless selected."
                             TextWrapping="Wrap" Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}" Margin="0,0,0,10"/>
                  <WrapPanel x:Name="DevPanel"/>
                </StackPanel>
              </GroupBox>
            </StackPanel>
          </ScrollViewer>
        </Grid>
      </TabItem>

      <TabItem Header="Feature status">
        <Grid Margin="12">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <TextBlock Text="Status labels describe the maturity of each capability in this canary build."
                     TextWrapping="Wrap" Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}" Margin="0,0,0,10"/>
          <ListView x:Name="FeatureStatusList" Grid.Row="1">
            <ListView.View>
              <GridView>
                <GridViewColumn Header="Status" DisplayMemberBinding="{Binding Status}" Width="92"/>
                <GridViewColumn Header="Area" DisplayMemberBinding="{Binding Area}" Width="130"/>
                <GridViewColumn Header="Feature" DisplayMemberBinding="{Binding Name}" Width="245"/>
                <GridViewColumn Header="Summary" DisplayMemberBinding="{Binding Summary}" Width="500"/>
              </GridView>
            </ListView.View>
          </ListView>
        </Grid>
      </TabItem>

      <TabItem Header="Safety notes">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="12" MaxWidth="860">
            <TextBlock FontSize="18" FontWeight="SemiBold" Text="Before applying"/>
            <TextBlock Margin="0,8,0,16" TextWrapping="Wrap"
                       Text="Run a dry-run report first, keep restore points enabled, and review Alpha/Beta switches before using them on a daily machine."/>
            <TextBlock FontSize="18" FontWeight="SemiBold" Text="Rollback expectations"/>
            <TextBlock Margin="0,8,0,16" TextWrapping="Wrap"
                       Text="Registry, service, scheduled task, optional feature, browser policy, and Git config changes capture rollback data where possible. Removed apps and Windows-protected defaults can require manual reinstall or Settings confirmation."/>
            <TextBlock FontSize="18" FontWeight="SemiBold" Text="Native Windows behavior"/>
            <TextBlock Margin="0,8,0,0" TextWrapping="Wrap"
                       Text="The GUI uses standard WPF controls, system colors, Segoe UI, keyboard focus behavior, and the normal Windows title bar so it follows the host Windows 10/11 theme."/>
          </StackPanel>
        </ScrollViewer>
      </TabItem>
    </TabControl>
  </DockPanel>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

$profileCombo = $window.FindName('ProfileCombo')
$browserCombo = $window.FindName('BrowserCombo')
$browserStatusText = $window.FindName('BrowserStatusText')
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
$featureStatusList = $window.FindName('FeatureStatusList')

$statsText.Text = "$nativeActionCount native actions`n$importedActionCount imported actions`n$featureCount features, $appCount apps"

foreach ($feature in @($statusConfig.features | Sort-Object status, area, name)) {
    $featureStatusList.Items.Add([pscustomobject]@{
        Status = [string]$feature.status
        Area = [string]$feature.area
        Name = [string]$feature.name
        Summary = [string]$feature.summary
    }) | Out-Null
}

foreach ($browser in @($browsers.browsers)) {
    $status = Get-CanaryStatus -StatusConfig $statusConfig -Id 'browser.replacement' -Fallback $statusConfig.defaults.browsers
    $item = New-Object System.Windows.Controls.ComboBoxItem
    $item.Content = "$($browser.name) - $status [$($browser.id)]"
    $item.Tag = $browser.id
    $item.ToolTip = $browser.description
    $item.IsSelected = ($browser.id -eq $browsers.defaultBrowser)
    $browserCombo.Items.Add($item) | Out-Null
}

$state = @{}

foreach ($item in @(
    @{ Key = 'RunDefaults'; Label = 'Run balanced defaults'; Checked = $true; Status = 'Stable'; Tip = 'Use the Balanced profile and imported Win11Debloat defaults.' },
    @{ Key = 'RestorePoint'; Label = 'Create restore point'; Checked = $true; Status = 'Stable'; Tip = 'Ask Windows to create a restore point before changes.' },
    @{ Key = 'DisableEdgeBackground'; Label = 'Quiet Edge background'; Checked = $true; Status = 'Beta'; Tip = 'Disable Edge startup boost and background mode.' },
    @{ Key = 'DisableEdgePrompts'; Label = 'Reduce Edge prompts'; Checked = $true; Status = 'Beta'; Tip = 'Reduce first-run/default-browser prompts.' },
    @{ Key = 'RemoveEdgeShortcut'; Label = 'Remove Edge shortcut'; Checked = $false; Status = 'Beta'; Tip = 'Remove Edge desktop shortcuts when found.' },
    @{ Key = 'SetDefaultBrowser'; Label = 'Default app association'; Checked = $false; Status = 'Beta'; Tip = 'Import default-app associations for new users; current users still confirm in Settings.' }
)) {
    $box = New-CanaryCheckBox -Content "$($item.Label) ($($item.Status))" -Checked $item.Checked -ToolTip $item.Tip
    $state[$item.Key] = $box
    $corePanel.Children.Add($box) | Out-Null
}

foreach ($item in @(
    @{ Key = 'RemoveWingetBloat'; Label = 'Remove WinGet bloat'; Checked = $false; Status = 'Alpha' },
    @{ Key = 'DisableHibernation'; Label = 'Disable hibernation'; Checked = $false; Status = 'Alpha' },
    @{ Key = 'DisableReservedStorage'; Label = 'Disable reserved storage'; Checked = $false; Status = 'Alpha' },
    @{ Key = 'CleanupPreviousWindowsInstall'; Label = 'Clean Windows.old'; Checked = $false; Status = 'Alpha' },
    @{ Key = 'EnableSandbox'; Label = 'Enable Sandbox'; Checked = $false; Status = 'Beta' },
    @{ Key = 'EnableWSL'; Label = 'Enable WSL'; Checked = $false; Status = 'Beta' }
)) {
    $box = New-CanaryCheckBox -Content "$($item.Label) ($($item.Status))" -Checked $item.Checked
    $state[$item.Key] = $box
    $riskPanel.Children.Add($box) | Out-Null
}

foreach ($category in @('Apps', 'Privacy', 'AI', 'System', 'WindowsUpdate', 'Appearance', 'StartSearch', 'Taskbar', 'FileExplorer', 'Multitasking', 'Browsers', 'Cleanup', 'Startup', 'Git')) {
    $box = New-CanaryCheckBox -Content "$category (Beta)" -Checked $false
    $state["Category.$category"] = $box
    $categoryPanel.Children.Add($box) | Out-Null
}

foreach ($app in @($devApps.apps)) {
    $status = if ($app.installType -eq 'manual') { 'Unreleased' } else { [string]$statusConfig.defaults.developerApps }
    $box = New-CanaryCheckBox -Content "$($app.name) ($status)" -Checked ([bool]$app.defaultSelected) -ToolTip $app.description
    if ($app.installType -eq 'manual') {
        $box.IsChecked = $false
        $box.IsEnabled = $false
        $box.ToolTip = "$($app.description) $($app.manualNote)"
    }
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

    $categories = foreach ($category in @('Apps', 'Privacy', 'AI', 'System', 'WindowsUpdate', 'Appearance', 'StartSearch', 'Taskbar', 'FileExplorer', 'Multitasking', 'Browsers', 'Cleanup', 'Startup', 'Git')) {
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
        if ($state["Dev.$($app.id)"].IsChecked -and $app.installType -ne 'manual') { $app.id }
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

    $selectedBrowser = [System.Windows.Controls.ComboBoxItem]$browserCombo.SelectedItem
    if ($selectedBrowser) {
        $browserStatusText.Text = "Browser replacement is Beta. Current-user defaults still require Windows Settings confirmation."
    }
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
        $outputBox.Text = 'Running dry run...'
        $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $args -Wait -PassThru -WindowStyle Hidden
        $outputBox.Text = "Dry run finished with exit code $($process.ExitCode). Report: $previewPath"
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
