#requires -version 5.1
<#
.SYNOPSIS
Native GUI launcher for Windows Debloated Canary.

.DESCRIPTION
Windows Debloated Canary is a polished WPF front end for Invoke-WinDeepDebloat.ps1.
It uses standard Windows controls, system colors, and accent-styled buttons so it
feels like a native Windows 10/11 utility while keeping every generated command
visible to testers.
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

$root       = Split-Path -Parent $MyInvocation.MyCommand.Path
$enginePath = Join-Path $root 'Invoke-WinDeepDebloat.ps1'

if (-not (Test-Path $enginePath)) {
    throw "Missing engine script: $enginePath"
}

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Import-CanaryJson {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return $null }
    return Get-Content -Path $Path -Raw | ConvertFrom-Json
}

function Get-CanaryStatus {
    param([object]$StatusConfig, [string]$Id, [string]$Fallback = 'Beta')
    $match = @($StatusConfig.features | Where-Object { $_.id -eq $Id } | Select-Object -First 1)
    if ($match.Count -gt 0) { return [string]$match[0].status }
    return $Fallback
}

function Get-StatusColor {
    param([string]$Status)
    switch ($Status) {
        'Stable'     { '#16a34a' }
        'Beta'       { '#d97706' }
        'Alpha'      { '#dc2626' }
        'Unreleased' { '#6b7280' }
        default      { '#6b7280' }
    }
}

function New-CanaryCheckBox {
    param(
        [string]$Content,
        [bool]$Checked    = $false,
        [string]$ToolTip  = '',
        [string]$Status   = ''
    )

    $box = New-Object System.Windows.Controls.CheckBox
    $box.IsChecked              = $Checked
    $box.Margin                 = [System.Windows.Thickness]::new(0, 0, 20, 10)
    $box.MinHeight              = 28
    $box.VerticalContentAlignment = [System.Windows.VerticalAlignment]::Center
    if ($ToolTip) { $box.ToolTip = $ToolTip }

    if ($Status) {
        $panel             = New-Object System.Windows.Controls.StackPanel
        $panel.Orientation = [System.Windows.Controls.Orientation]::Horizontal

        $label                   = New-Object System.Windows.Controls.TextBlock
        $label.Text              = $Content
        $label.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

        $color              = Get-StatusColor -Status $Status
        $badge              = New-Object System.Windows.Controls.Border
        $badge.CornerRadius = [System.Windows.CornerRadius]::new(3)
        $badge.Padding      = [System.Windows.Thickness]::new(5, 1, 5, 1)
        $badge.Margin       = [System.Windows.Thickness]::new(8, 0, 0, 0)
        $badge.Background   = [System.Windows.Media.BrushConverter]::new().ConvertFrom($color)
        $badge.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

        $badgeText             = New-Object System.Windows.Controls.TextBlock
        $badgeText.Text        = $Status
        $badgeText.FontSize    = 10
        $badgeText.FontWeight  = [System.Windows.FontWeights]::SemiBold
        $badgeText.Foreground  = [System.Windows.Media.Brushes]::White

        $badge.Child = $badgeText
        $panel.Children.Add($label) | Out-Null
        $panel.Children.Add($badge) | Out-Null
        $box.Content = $panel
    } else {
        $box.Content = $Content
    }

    return $box
}

function Join-CanaryArgs {
    param([string[]]$Parts)
    $quoted = foreach ($p in $Parts) {
        if ($p -match "[\s']") { "'" + ($p -replace "'", "''") + "'" } else { $p }
    }
    return ($quoted -join ' ')
}

# ---------------------------------------------------------------------------
# Load config
# ---------------------------------------------------------------------------

$actions        = Import-CanaryJson (Join-Path $root 'config/actions.json')
$importedActions = Import-CanaryJson (Join-Path $root 'config/actions.win11debloat.json')
$features       = Import-CanaryJson (Join-Path $root 'config/features.win11debloat.json')
$apps           = Import-CanaryJson (Join-Path $root 'config/apps.win11debloat.json')
$browsers       = Import-CanaryJson (Join-Path $root 'config/browsers.json')
$devApps        = Import-CanaryJson (Join-Path $root 'config/dev-apps.json')
$statusConfig   = Import-CanaryJson (Join-Path $root 'config/feature-status.json')

$nativeActionCount   = @($actions.actions).Count
$importedActionCount = @($importedActions.actions).Count
$featureCount        = @($features.features).Count
$appCount            = @($apps.apps).Count

# ---------------------------------------------------------------------------
# XAML — polished Windows-native UI
# ---------------------------------------------------------------------------

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Windows Debloated Canary"
        Width="1160" Height="820" MinWidth="980" MinHeight="660"
        WindowStartupLocation="CenterScreen"
        Background="{DynamicResource {x:Static SystemColors.ControlBrushKey}}"
        FontFamily="Segoe UI" FontSize="13"
        UseLayoutRounding="True" SnapsToDevicePixels="True">

  <Window.Resources>

    <!-- Accent brushes -->
    <SolidColorBrush x:Key="Accent"        Color="#0078D4"/>
    <SolidColorBrush x:Key="AccentHover"   Color="#106EBE"/>
    <SolidColorBrush x:Key="AccentPressed" Color="#005A9E"/>

    <!-- Status-badge brushes (also referenced from code) -->
    <SolidColorBrush x:Key="StableColor"     Color="#16a34a"/>
    <SolidColorBrush x:Key="BetaColor"       Color="#d97706"/>
    <SolidColorBrush x:Key="AlphaColor"      Color="#dc2626"/>
    <SolidColorBrush x:Key="UnreleasedColor" Color="#6b7280"/>

    <!-- Console theme -->
    <SolidColorBrush x:Key="ConsoleBg" Color="#1a1b26"/>
    <SolidColorBrush x:Key="ConsoleFg" Color="#c0caf5"/>

    <!-- Primary accent button -->
    <Style x:Key="PrimaryBtn" TargetType="Button">
      <Setter Property="Background"   Value="#0078D4"/>
      <Setter Property="Foreground"   Value="White"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Padding"      Value="16,0"/>
      <Setter Property="Height"       Value="36"/>
      <Setter Property="FontWeight"   Value="SemiBold"/>
      <Setter Property="FontSize"     Value="13"/>
      <Setter Property="Cursor"       Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}"
                    CornerRadius="5" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#106EBE"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#005A9E"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Background" Value="#A8CEED"/>
                <Setter TargetName="bd" Property="Opacity" Value="0.65"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Secondary button -->
    <Style x:Key="SecondBtn" TargetType="Button">
      <Setter Property="Background"      Value="Transparent"/>
      <Setter Property="Foreground"      Value="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"/>
      <Setter Property="BorderBrush"     Value="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding"         Value="14,0"/>
      <Setter Property="Height"          Value="36"/>
      <Setter Property="FontSize"        Value="13"/>
      <Setter Property="Cursor"          Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd"
                    Background="{TemplateBinding Background}"
                    BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}"
                    CornerRadius="5" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background"
                        Value="{DynamicResource {x:Static SystemColors.ControlLightBrushKey}}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background"
                        Value="{DynamicResource {x:Static SystemColors.ControlDarkBrushKey}}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Danger/apply button -->
    <Style x:Key="DangerBtn" TargetType="Button" BasedOn="{StaticResource SecondBtn}">
      <Setter Property="BorderBrush" Value="#dc2626"/>
      <Setter Property="Foreground"  Value="#dc2626"/>
    </Style>

    <!-- GroupBox header text -->
    <Style TargetType="GroupBox">
      <Setter Property="Padding" Value="12,8,12,12"/>
      <Setter Property="Margin"  Value="0,0,0,12"/>
    </Style>

  </Window.Resources>

  <DockPanel LastChildFill="True">

    <!-- ═══════════════════════════════════ HEADER ═══════════════════════════════════ -->
    <Border DockPanel.Dock="Top" Padding="20,16" BorderThickness="0,0,0,1"
            BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
            Background="{DynamicResource {x:Static SystemColors.WindowBrushKey}}">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>

        <!-- App icon tile -->
        <Border Width="46" Height="46" CornerRadius="10" Background="#0078D4"
                Margin="0,0,16,0" VerticalAlignment="Center">
          <TextBlock Text="&#x229E;" FontSize="22" Foreground="White"
                     FontFamily="Segoe UI Symbol"
                     HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>

        <!-- Title + badges + subtitle -->
        <StackPanel Grid.Column="1" VerticalAlignment="Center">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="Windows Debloated Canary" FontSize="20" FontWeight="SemiBold"
                       Foreground="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"
                       VerticalAlignment="Center"/>
            <Border Margin="10,0,0,0" CornerRadius="10" Padding="8,2"
                    Background="#0078D4" VerticalAlignment="Center">
              <TextBlock Text="v0.1.1" FontSize="10" FontWeight="Bold" Foreground="White"/>
            </Border>
            <Border Margin="5,0,0,0" CornerRadius="10" Padding="8,2"
                    Background="#d97706" VerticalAlignment="Center">
              <TextBlock Text="CANARY" FontSize="10" FontWeight="Bold" Foreground="White"/>
            </Border>
          </StackPanel>
          <TextBlock Margin="0,5,0,0" FontSize="12"
                     Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                     Text="Preview, test, and apply Windows debloat profiles — always dry-run first."/>
        </StackPanel>

        <!-- Manifest stats card -->
        <Border Grid.Column="2" CornerRadius="6" Padding="14,10"
                BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
                BorderThickness="1" VerticalAlignment="Center">
          <TextBlock x:Name="StatsText" FontSize="11" TextAlignment="Right" LineHeight="20"
                     Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"/>
        </Border>
      </Grid>
    </Border>

    <!-- ════════════════════════════════ ACTION BAR ══════════════════════════════════ -->
    <Border DockPanel.Dock="Bottom" Padding="18,10" BorderThickness="0,1,0,0"
            BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
            Background="{DynamicResource {x:Static SystemColors.WindowBrushKey}}">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>

        <!-- Status indicator -->
        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
          <Ellipse x:Name="StatusDot" Width="9" Height="9" Fill="#16a34a"
                   Margin="0,0,9,0" VerticalAlignment="Center"/>
          <TextBlock x:Name="OutputBox" FontSize="12" TextWrapping="Wrap"
                     VerticalAlignment="Center" MaxWidth="620"
                     Foreground="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"
                     Text="Ready — run a dry-run preview before applying any changes."/>
        </StackPanel>

        <!-- Buttons -->
        <StackPanel Grid.Column="1" Orientation="Horizontal" Margin="16,0,0,0">
          <Button x:Name="PreviewButton" Content="&#x25B6;  Preview dry run"
                  MinWidth="158" Margin="0,0,8,0"
                  Style="{StaticResource PrimaryBtn}" IsDefault="True"/>
          <Button x:Name="ApplyButton"   Content="&#x26A1;  Apply elevated"
                  MinWidth="150" Margin="0,0,8,0"
                  Style="{StaticResource DangerBtn}"/>
          <Button x:Name="CopyButton"    Content="&#x2398;  Copy command"
                  MinWidth="140" Margin="0,0,8,0"
                  Style="{StaticResource SecondBtn}"/>
          <Button x:Name="DocsButton"    Content="&#x2753;  README"
                  MinWidth="108"
                  Style="{StaticResource SecondBtn}"/>
        </StackPanel>
      </Grid>
    </Border>

    <!-- ═══════════════════════════════════ TABS ════════════════════════════════════ -->
    <TabControl x:Name="MainTabs" Margin="14,14,14,14" FontSize="13">

      <!-- ─────────────────────────── RUN TAB ──────────────────────────── -->
      <TabItem>
        <TabItem.Header>
          <TextBlock Text="  Run  " FontSize="13" Padding="4,2"/>
        </TabItem.Header>

        <Grid Margin="12">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="310"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>

          <!-- LEFT: Profile / Browser / Command -->
          <StackPanel Grid.Column="0" Margin="0,0,14,0">

            <GroupBox Padding="12,8,12,12" Margin="0,0,0,12">
              <GroupBox.Header>
                <TextBlock Text="Profile" FontWeight="SemiBold" FontSize="12"/>
              </GroupBox.Header>
              <StackPanel>
                <TextBlock FontSize="11" Margin="0,0,0,8" TextWrapping="Wrap"
                           Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                           Text="Choose a preset before picking optional features."/>
                <ComboBox x:Name="ProfileCombo" Height="30">
                  <ComboBoxItem Content="Balanced"   IsSelected="True"/>
                  <ComboBoxItem Content="Privacy"/>
                  <ComboBoxItem Content="Gaming"/>
                  <ComboBoxItem Content="MaxSpace"/>
                  <ComboBoxItem Content="Custom"/>
                </ComboBox>
              </StackPanel>
            </GroupBox>

            <GroupBox Padding="12,8,12,12" Margin="0,0,0,12">
              <GroupBox.Header>
                <TextBlock Text="Browser" FontWeight="SemiBold" FontSize="12"/>
              </GroupBox.Header>
              <StackPanel>
                <ComboBox x:Name="BrowserCombo" Height="30"/>
                <TextBlock x:Name="BrowserStatusText" Margin="0,8,0,0" FontSize="11"
                           TextWrapping="Wrap"
                           Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"/>
              </StackPanel>
            </GroupBox>

            <GroupBox Padding="12,8,12,10" Margin="0,0,0,0">
              <GroupBox.Header>
                <TextBlock Text="Generated command" FontWeight="SemiBold" FontSize="12"/>
              </GroupBox.Header>
              <Border CornerRadius="5" Background="#1a1b26"
                      BorderBrush="#2a2b3d" BorderThickness="1">
                <TextBox x:Name="CommandBox"
                         Height="190" Padding="10" IsReadOnly="True"
                         TextWrapping="Wrap" AcceptsReturn="True"
                         FontFamily="Cascadia Code, Consolas, Courier New" FontSize="11"
                         Foreground="#c0caf5" Background="Transparent"
                         BorderThickness="0" CaretBrush="#c0caf5"
                         VerticalScrollBarVisibility="Auto"/>
              </Border>
            </GroupBox>
          </StackPanel>

          <!-- RIGHT: Option panels -->
          <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto">
            <StackPanel>

              <GroupBox Padding="12,8,12,12" Margin="0,0,0,12">
                <GroupBox.Header>
                  <TextBlock Text="Core options" FontWeight="SemiBold" FontSize="12"/>
                </GroupBox.Header>
                <WrapPanel x:Name="CorePanel"/>
              </GroupBox>

              <GroupBox Padding="12,8,12,12" Margin="0,0,0,12">
                <GroupBox.Header>
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="Risk-gated options" FontWeight="SemiBold" FontSize="12"
                               VerticalAlignment="Center"/>
                    <Border Margin="8,0,0,0" CornerRadius="3" Padding="6,1"
                            Background="#dc2626" VerticalAlignment="Center">
                      <TextBlock Text="Preview first" FontSize="10" FontWeight="SemiBold" Foreground="White"/>
                    </Border>
                  </StackPanel>
                </GroupBox.Header>
                <StackPanel>
                  <TextBlock FontSize="11" Margin="0,0,0,10" TextWrapping="Wrap"
                             Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                             Text="Alpha and Beta switches vary by Windows build and edition. Always dry-run on a test machine first."/>
                  <WrapPanel x:Name="RiskPanel"/>
                </StackPanel>
              </GroupBox>

              <GroupBox Padding="12,8,12,12" Margin="0,0,0,12">
                <GroupBox.Header>
                  <TextBlock Text="Categories" FontWeight="SemiBold" FontSize="12"/>
                </GroupBox.Header>
                <WrapPanel x:Name="CategoryPanel"/>
              </GroupBox>

              <GroupBox Padding="12,8,12,12" Margin="0,0,0,0">
                <GroupBox.Header>
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="Developer apps" FontWeight="SemiBold" FontSize="12"
                               VerticalAlignment="Center"/>
                    <Border Margin="8,0,0,0" CornerRadius="3" Padding="6,1"
                            Background="#6b7280" VerticalAlignment="Center">
                      <TextBlock Text="Alpha  ·  opt-in" FontSize="10" FontWeight="SemiBold" Foreground="White"/>
                    </Border>
                  </StackPanel>
                </GroupBox.Header>
                <StackPanel>
                  <TextBlock FontSize="11" Margin="0,0,0,10" TextWrapping="Wrap"
                             Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                             Text="Developer setup never runs during ordinary debloat unless explicitly selected here."/>
                  <WrapPanel x:Name="DevPanel"/>
                </StackPanel>
              </GroupBox>

            </StackPanel>
          </ScrollViewer>
        </Grid>
      </TabItem>

      <!-- ──────────────────────── FEATURE STATUS TAB ──────────────────── -->
      <TabItem>
        <TabItem.Header>
          <TextBlock Text="  Feature Status  " FontSize="13" Padding="4,2"/>
        </TabItem.Header>

        <Grid Margin="12">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>

          <TextBlock Grid.Row="0" FontSize="12" Margin="0,0,0,10" TextWrapping="Wrap"
                     Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                     Text="Status labels describe the maturity of each capability in this canary build. Preview Alpha and Beta features on disposable machines before using on daily systems."/>

          <ListView x:Name="FeatureStatusList" Grid.Row="1" FontSize="12">
            <ListView.View>
              <GridView>

                <!-- Colored status badge column -->
                <GridViewColumn Header="Status" Width="110">
                  <GridViewColumn.CellTemplate>
                    <DataTemplate>
                      <Border x:Name="Badge" CornerRadius="3" Padding="7,2"
                              HorizontalAlignment="Left" Background="#6b7280">
                        <TextBlock Text="{Binding Status}" FontSize="10"
                                   FontWeight="SemiBold" Foreground="White"/>
                      </Border>
                      <DataTemplate.Triggers>
                        <DataTrigger Binding="{Binding Status}" Value="Stable">
                          <Setter TargetName="Badge" Property="Background" Value="#16a34a"/>
                        </DataTrigger>
                        <DataTrigger Binding="{Binding Status}" Value="Beta">
                          <Setter TargetName="Badge" Property="Background" Value="#d97706"/>
                        </DataTrigger>
                        <DataTrigger Binding="{Binding Status}" Value="Alpha">
                          <Setter TargetName="Badge" Property="Background" Value="#dc2626"/>
                        </DataTrigger>
                        <DataTrigger Binding="{Binding Status}" Value="Unreleased">
                          <Setter TargetName="Badge" Property="Background" Value="#6b7280"/>
                        </DataTrigger>
                      </DataTemplate.Triggers>
                    </DataTemplate>
                  </GridViewColumn.CellTemplate>
                </GridViewColumn>

                <GridViewColumn Header="Area"    DisplayMemberBinding="{Binding Area}"    Width="130"/>
                <GridViewColumn Header="Feature" DisplayMemberBinding="{Binding Name}"    Width="240"/>
                <GridViewColumn Header="Summary" DisplayMemberBinding="{Binding Summary}" Width="510"/>
              </GridView>
            </ListView.View>
          </ListView>
        </Grid>
      </TabItem>

      <!-- ─────────────────────────── SAFETY NOTES TAB ─────────────────── -->
      <TabItem>
        <TabItem.Header>
          <TextBlock Text="  Safety Notes  " FontSize="13" Padding="4,2"/>
        </TabItem.Header>

        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="16" MaxWidth="900">

            <!-- Warning banner -->
            <Border BorderBrush="#d97706" BorderThickness="3,0,0,0"
                    CornerRadius="0,4,4,0" Padding="14,12" Margin="0,0,0,22"
                    Background="{DynamicResource {x:Static SystemColors.InfoBrushKey}}">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#x26A0;" FontSize="18" Foreground="#d97706"
                           Margin="0,0,12,0" VerticalAlignment="Center"/>
                <TextBlock FontSize="12" TextWrapping="Wrap" VerticalAlignment="Center"
                           Text="This is a canary build. Always run a dry-run preview before applying changes. Create a restore point before applying on a daily machine."/>
              </StackPanel>
            </Border>

            <TextBlock Text="Before applying" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" Margin="0,0,0,20" TextWrapping="Wrap"
                       Text="Click Preview dry run first — it writes a JSON action plan without changing Windows. Keep restore points enabled for apply runs. Review Alpha/Beta switches before using them on a daily machine."/>

            <TextBlock Text="Rollback expectations" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" Margin="0,0,0,20" TextWrapping="Wrap"
                       Text="Registry, service, scheduled task, optional feature, browser policy, and Git config changes capture rollback data where possible. Removed apps and Windows-protected defaults require manual reinstall or Settings confirmation."/>

            <TextBlock Text="Browser defaults" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" Margin="0,0,0,20" TextWrapping="Wrap"
                       Text="Windows protects per-user default browser changes with hash validation. This tool installs the selected browser via WinGet and imports new-user associations. Current users still confirm in Settings > Apps > Default apps."/>

            <TextBlock Text="Native Windows appearance" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" Margin="0,0,0,20" TextWrapping="Wrap"
                       Text="The GUI uses standard WPF controls, system colors, Segoe UI, keyboard focus behavior, and the normal Windows title bar so it follows the host Windows 10/11 light or dark theme."/>

            <TextBlock Text="Protected components" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" TextWrapping="Wrap"
                       Text="Defender, firewall, Windows Update, Store/WinGet, BITS, activation, recovery, drivers, networking, audio, input, Bluetooth, biometrics, printing, and hardware utilities are always protected from modification."/>

          </StackPanel>
        </ScrollViewer>
      </TabItem>

    </TabControl>
  </DockPanel>
</Window>
'@

# ---------------------------------------------------------------------------
# Load window
# ---------------------------------------------------------------------------

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

$profileCombo      = $window.FindName('ProfileCombo')
$browserCombo      = $window.FindName('BrowserCombo')
$browserStatusText = $window.FindName('BrowserStatusText')
$statsText         = $window.FindName('StatsText')
$outputBox         = $window.FindName('OutputBox')
$statusDot         = $window.FindName('StatusDot')
$corePanel         = $window.FindName('CorePanel')
$riskPanel         = $window.FindName('RiskPanel')
$categoryPanel     = $window.FindName('CategoryPanel')
$devPanel          = $window.FindName('DevPanel')
$commandBox        = $window.FindName('CommandBox')
$previewButton     = $window.FindName('PreviewButton')
$applyButton       = $window.FindName('ApplyButton')
$copyButton        = $window.FindName('CopyButton')
$docsButton        = $window.FindName('DocsButton')
$featureStatusList = $window.FindName('FeatureStatusList')

# ---------------------------------------------------------------------------
# Status helpers
# ---------------------------------------------------------------------------

function Set-CanaryStatus {
    param([string]$Message, [string]$Color = '#16a34a')
    $outputBox.Text      = $Message
    $statusDot.Fill      = [System.Windows.Media.BrushConverter]::new().ConvertFrom($Color)
}

# ---------------------------------------------------------------------------
# Populate stats card
# ---------------------------------------------------------------------------

$statsText.Text = "$nativeActionCount native actions`n$importedActionCount imported actions`n$featureCount features  ·  $appCount apps"

# ---------------------------------------------------------------------------
# Populate Feature Status list
# ---------------------------------------------------------------------------

foreach ($feature in @($statusConfig.features | Sort-Object status, area, name)) {
    $featureStatusList.Items.Add([pscustomobject]@{
        Status  = [string]$feature.status
        Area    = [string]$feature.area
        Name    = [string]$feature.name
        Summary = [string]$feature.summary
    }) | Out-Null
}

# ---------------------------------------------------------------------------
# Populate Browser combo
# ---------------------------------------------------------------------------

foreach ($browser in @($browsers.browsers)) {
    $status = Get-CanaryStatus -StatusConfig $statusConfig -Id 'browser.replacement' -Fallback 'Beta'
    $item            = New-Object System.Windows.Controls.ComboBoxItem
    $item.Content    = "$($browser.name)  [$($browser.id)]  — $status"
    $item.Tag        = $browser.id
    $item.ToolTip    = $browser.description
    $item.IsSelected = ($browser.id -eq $browsers.defaultBrowser)
    $browserCombo.Items.Add($item) | Out-Null
}

# ---------------------------------------------------------------------------
# Build checkbox state map
# ---------------------------------------------------------------------------

$state = @{}

# Core options
foreach ($item in @(
    @{ Key = 'RunDefaults';          Label = 'Run balanced defaults';     Checked = $true;  Status = 'Stable'; Tip = 'Use the Balanced profile and imported Win11Debloat defaults.' },
    @{ Key = 'RestorePoint';         Label = 'Create restore point';      Checked = $true;  Status = 'Stable'; Tip = 'Ask Windows to create a restore point before changes.' },
    @{ Key = 'DisableEdgeBackground';Label = 'Quiet Edge background';     Checked = $true;  Status = 'Beta';   Tip = 'Disable Edge startup boost and background mode.' },
    @{ Key = 'DisableEdgePrompts';   Label = 'Reduce Edge prompts';       Checked = $true;  Status = 'Beta';   Tip = 'Reduce first-run and default-browser prompts.' },
    @{ Key = 'RemoveEdgeShortcut';   Label = 'Remove Edge shortcut';      Checked = $false; Status = 'Beta';   Tip = 'Remove Edge desktop shortcuts when found.' },
    @{ Key = 'SetDefaultBrowser';    Label = 'Default app association';   Checked = $false; Status = 'Beta';   Tip = 'Import default-app associations for new users; current users still confirm in Settings.' }
)) {
    $box = New-CanaryCheckBox -Content $item.Label -Checked $item.Checked -Status $item.Status -ToolTip $item.Tip
    $state[$item.Key] = $box
    $corePanel.Children.Add($box) | Out-Null
}

# Risk-gated options
foreach ($item in @(
    @{ Key = 'RemoveWingetBloat';              Label = 'Remove WinGet bloat';        Checked = $false; Status = 'Alpha' },
    @{ Key = 'DisableHibernation';             Label = 'Disable hibernation';        Checked = $false; Status = 'Alpha' },
    @{ Key = 'DisableReservedStorage';         Label = 'Disable reserved storage';   Checked = $false; Status = 'Alpha' },
    @{ Key = 'CleanupPreviousWindowsInstall';  Label = 'Clean Windows.old';          Checked = $false; Status = 'Alpha' },
    @{ Key = 'EnableSandbox';                  Label = 'Enable Windows Sandbox';     Checked = $false; Status = 'Beta'  },
    @{ Key = 'EnableWSL';                      Label = 'Enable WSL';                 Checked = $false; Status = 'Beta'  }
)) {
    $box = New-CanaryCheckBox -Content $item.Label -Checked $item.Checked -Status $item.Status
    $state[$item.Key] = $box
    $riskPanel.Children.Add($box) | Out-Null
}

# Category checkboxes
$categoryStatus = @{
    Apps          = 'Beta'; Privacy     = 'Beta'; AI           = 'Beta'
    System        = 'Beta'; WindowsUpdate = 'Beta'; Appearance = 'Beta'
    StartSearch   = 'Beta'; Taskbar     = 'Beta'; FileExplorer = 'Beta'
    Multitasking  = 'Beta'; Browsers    = 'Beta'; Cleanup      = 'Stable'
    Startup       = 'Beta'; Git         = 'Stable'
}

foreach ($category in @('Apps','Privacy','AI','System','WindowsUpdate','Appearance','StartSearch','Taskbar','FileExplorer','Multitasking','Browsers','Cleanup','Startup','Git')) {
    $s   = if ($categoryStatus.ContainsKey($category)) { $categoryStatus[$category] } else { 'Beta' }
    $box = New-CanaryCheckBox -Content $category -Checked $false -Status $s
    $state["Category.$category"] = $box
    $categoryPanel.Children.Add($box) | Out-Null
}

# Developer app checkboxes
foreach ($app in @($devApps.apps)) {
    $s = if ($app.installType -eq 'manual') { 'Unreleased' } else { [string]$statusConfig.defaults.developerApps }
    $box = New-CanaryCheckBox -Content $app.name -Checked ([bool]$app.defaultSelected) -Status $s -ToolTip $app.description
    if ($app.installType -eq 'manual') {
        $box.IsChecked = $false
        $box.IsEnabled = $false
        $box.ToolTip   = "$($app.description) — $($app.manualNote)"
    }
    $state["Dev.$($app.id)"] = $box
    $devPanel.Children.Add($box) | Out-Null
}

# ---------------------------------------------------------------------------
# Command builder
# ---------------------------------------------------------------------------

function Get-CanaryCommandArgs {
    $list = New-Object System.Collections.Generic.List[string]

    $selectedProfile = ([System.Windows.Controls.ComboBoxItem]$profileCombo.SelectedItem).Content
    $list.Add('-Profile') | Out-Null
    $list.Add([string]$selectedProfile) | Out-Null

    foreach ($key in @('RunDefaults','RestorePoint','RemoveEdgeShortcut','DisableEdgeBackground',
                        'DisableEdgePrompts','SetDefaultBrowser','RemoveWingetBloat',
                        'DisableHibernation','DisableReservedStorage',
                        'CleanupPreviousWindowsInstall','EnableSandbox','EnableWSL')) {
        if ($state[$key].IsChecked) { $list.Add("-$key") | Out-Null }
    }

    $categories = foreach ($cat in @('Apps','Privacy','AI','System','WindowsUpdate','Appearance',
                                      'StartSearch','Taskbar','FileExplorer','Multitasking',
                                      'Browsers','Cleanup','Startup','Git')) {
        if ($state["Category.$cat"].IsChecked) { $cat }
    }
    if (@($categories).Count -gt 0) {
        $list.Add('-Categories') | Out-Null
        $list.Add(($categories -join ',')) | Out-Null
    }

    $selectedBrowser = [System.Windows.Controls.ComboBoxItem]$browserCombo.SelectedItem
    if ($selectedBrowser -and $selectedBrowser.Tag -and $selectedBrowser.Tag -ne 'none') {
        $list.Add('-OfferBrowserReplacement') | Out-Null
        $list.Add('-PreferredBrowser')        | Out-Null
        $list.Add([string]$selectedBrowser.Tag) | Out-Null
    }

    $selectedDevApps = foreach ($app in @($devApps.apps)) {
        if ($state["Dev.$($app.id)"].IsChecked -and $app.installType -ne 'manual') { $app.id }
    }
    if (@($selectedDevApps).Count -gt 0) {
        $list.Add('-OfferDevApps') | Out-Null
        $list.Add('-DevApps')      | Out-Null
        $list.Add(($selectedDevApps -join ',')) | Out-Null
    }

    return [string[]]$list
}

function Update-CanaryCommand {
    $previewPath = Join-Path $env:TEMP 'wdc-preview.json'
    $parts = @('-ExecutionPolicy', 'Bypass', '-File', $enginePath) +
             (Get-CanaryCommandArgs) +
             @('-DryRunReport', $previewPath)
    $commandBox.Text = "powershell.exe $(Join-CanaryArgs -Parts $parts)"

    $sel = [System.Windows.Controls.ComboBoxItem]$browserCombo.SelectedItem
    if ($sel -and $sel.Tag -and $sel.Tag -ne 'none') {
        $browserStatusText.Text = 'Browser replacement is Beta. Current-user defaults still require Windows Settings confirmation.'
    } else {
        $browserStatusText.Text = 'No browser replacement selected.'
    }
}

# ---------------------------------------------------------------------------
# Wire up change events
# ---------------------------------------------------------------------------

foreach ($control in $state.Values) {
    $control.Add_Click({ Update-CanaryCommand })
}
$profileCombo.Add_SelectionChanged({ Update-CanaryCommand })
$browserCombo.Add_SelectionChanged({ Update-CanaryCommand })

# ---------------------------------------------------------------------------
# Button handlers
# ---------------------------------------------------------------------------

$previewButton.Add_Click({
    try {
        $previewPath = Join-Path $env:TEMP 'wdc-preview.json'
        $parts = @('-ExecutionPolicy', 'Bypass', '-File', $enginePath) +
                 (Get-CanaryCommandArgs) +
                 @('-DryRunReport', $previewPath)
        Set-CanaryStatus 'Running dry-run preview...' '#d97706'
        $proc = Start-Process powershell.exe -ArgumentList $parts -Wait -PassThru -WindowStyle Hidden
        if ($proc.ExitCode -eq 0) {
            Set-CanaryStatus "Dry run complete. Report saved to: $previewPath" '#16a34a'
        } else {
            Set-CanaryStatus "Dry run finished with exit code $($proc.ExitCode). Check: $previewPath" '#dc2626'
        }
    } catch {
        Set-CanaryStatus "Error: $($_.Exception.Message)" '#dc2626'
    }
})

$applyButton.Add_Click({
    $parts = @('-NoExit', '-ExecutionPolicy', 'Bypass', '-File', $enginePath) + (Get-CanaryCommandArgs)
    Start-Process powershell.exe -ArgumentList $parts -Verb RunAs
    Set-CanaryStatus 'Launched elevated PowerShell for apply run.' '#0078D4'
})

$copyButton.Add_Click({
    [System.Windows.Clipboard]::SetText($commandBox.Text)
    Set-CanaryStatus 'Command copied to clipboard.' '#16a34a'
})

$docsButton.Add_Click({
    Start-Process -FilePath (Join-Path $root 'README.md')
})

# ---------------------------------------------------------------------------
# Initial render and show
# ---------------------------------------------------------------------------

Update-CanaryCommand
$window.ShowDialog() | Out-Null
