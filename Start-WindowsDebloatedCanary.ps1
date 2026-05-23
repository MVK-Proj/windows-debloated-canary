#requires -version 5.1
<#
.SYNOPSIS
Native GUI launcher for Windows Debloated Canary.
.DESCRIPTION
Reads the user's Windows accent colour and dark/light mode from the system,
applies DWM dark-title-bar / Mica / Acrylic, and exposes all debloat options
plus a dedicated "Fix Issues" tab for common Windows 11 problems.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
    throw 'Windows Debloated Canary GUI runs on Windows only.'
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# ---------------------------------------------------------------------------
# Win32 / DWM P/Invoke
# ---------------------------------------------------------------------------
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class WinNative {
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, uint attr, ref int v, uint sz);
    public static void SetDarkTitleBar(IntPtr hwnd, bool dark) {
        try { int v = dark ? 1 : 0; DwmSetWindowAttribute(hwnd, 20, ref v, 4); } catch {}
    }
    public static bool TryMica(IntPtr hwnd) {
        try { int v = 2; DwmSetWindowAttribute(hwnd, 38, ref v, 4); return true; } catch { return false; }
    }
    public static bool TryMicaLegacy(IntPtr hwnd) {
        try { int v = 1; DwmSetWindowAttribute(hwnd, 1029, ref v, 4); return true; } catch { return false; }
    }
    [StructLayout(LayoutKind.Sequential)]
    private struct AccentPolicy { public int State, Flags, GradientColor, AnimationId; }
    [StructLayout(LayoutKind.Sequential)]
    private struct WCAD { public int Attr; public IntPtr Data; public int Size; }
    [DllImport("user32.dll")]
    private static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WCAD d);
    public static void TryAcrylic(IntPtr hwnd, int color) {
        try {
            var a = new AccentPolicy { State = 4, Flags = 2, GradientColor = color };
            int sz = Marshal.SizeOf(typeof(AccentPolicy));
            IntPtr p = Marshal.AllocHGlobal(sz);
            try {
                Marshal.StructureToPtr(a, p, false);
                var d = new WCAD { Attr = 19, Data = p, Size = sz };
                SetWindowCompositionAttribute(hwnd, ref d);
            } finally { Marshal.FreeHGlobal(p); }
        } catch {}
    }
}
'@ -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# Windows theme helpers
# ---------------------------------------------------------------------------
function Get-WinAccentColor {
    try {
        $raw = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -Name AccentColor -EA Stop).AccentColor
        return [System.Windows.Media.Color]::FromRgb(
            [byte]($raw -band 0xFF),
            [byte](($raw -shr 8) -band 0xFF),
            [byte](($raw -shr 16) -band 0xFF))
    } catch { return [System.Windows.Media.Color]::FromRgb(0, 120, 212) }
}
function Get-WinIsDarkMode {
    try {
        $v = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' `
              -Name AppsUseLightTheme -EA Stop).AppsUseLightTheme
        return ($v -eq 0)
    } catch { return $false }
}
function Test-IsElevated {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Get-ScaledColor {
    param([System.Windows.Media.Color]$c, [double]$f)
    [System.Windows.Media.Color]::FromRgb(
        [byte][Math]::Min(255,[Math]::Max(0,[Math]::Round($c.R*$f))),
        [byte][Math]::Min(255,[Math]::Max(0,[Math]::Round($c.G*$f))),
        [byte][Math]::Min(255,[Math]::Max(0,[Math]::Round($c.B*$f))))
}
function New-FrozenBrush {
    param([System.Windows.Media.Color]$c)
    $b = New-Object System.Windows.Media.SolidColorBrush $c; $b.Freeze(); $b
}
function Get-HexColor {
    param([System.Windows.Media.Color]$c)
    '#{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B
}

$script:AccentColor   = Get-WinAccentColor
$script:IsDarkMode    = Get-WinIsDarkMode
$script:AccentHover   = Get-ScaledColor $script:AccentColor 0.82
$script:AccentPressed = Get-ScaledColor $script:AccentColor 0.65
$script:AccentDisabled= Get-ScaledColor $script:AccentColor 1.4
$script:AccentTextColor = if (
    (0.299*$script:AccentColor.R + 0.587*$script:AccentColor.G + 0.114*$script:AccentColor.B)/255 -lt 0.5
) { [System.Windows.Media.Color]::FromRgb(255,255,255) } else { [System.Windows.Media.Color]::FromRgb(20,20,20) }

# ---------------------------------------------------------------------------
# Project helpers
# ---------------------------------------------------------------------------
$root       = Split-Path -Parent $MyInvocation.MyCommand.Path
$enginePath = Join-Path $root 'Invoke-WinDeepDebloat.ps1'
if (-not (Test-Path $enginePath)) { throw "Missing engine: $enginePath" }

function Import-CanaryJson {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return $null }
    Get-Content -Path $Path -Raw | ConvertFrom-Json
}
function Get-CanaryStatus {
    param([object]$SC,[string]$Id,[string]$Fallback='Beta')
    $m = @($SC.features | Where-Object { $_.id -eq $Id } | Select-Object -First 1)
    if ($m.Count -gt 0) { return [string]$m[0].status }
    $Fallback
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
    param([string]$Content,[bool]$Checked=$false,[string]$ToolTip='',[string]$Status='')
    $box = New-Object System.Windows.Controls.CheckBox
    $box.IsChecked = $Checked
    $box.Margin    = [System.Windows.Thickness]::new(0,0,20,10)
    $box.MinHeight = 28
    $box.VerticalContentAlignment = [System.Windows.VerticalAlignment]::Center
    if ($ToolTip) { $box.ToolTip = $ToolTip }
    if ($Status) {
        $panel = New-Object System.Windows.Controls.StackPanel
        $panel.Orientation = [System.Windows.Controls.Orientation]::Horizontal
        $lbl = New-Object System.Windows.Controls.TextBlock
        $lbl.Text = $Content; $lbl.VerticalAlignment = 'Center'
        $badge = New-Object System.Windows.Controls.Border
        $badge.CornerRadius = [System.Windows.CornerRadius]::new(3)
        $badge.Padding   = [System.Windows.Thickness]::new(5,1,5,1)
        $badge.Margin    = [System.Windows.Thickness]::new(8,0,0,0)
        $badge.Background= [System.Windows.Media.BrushConverter]::new().ConvertFrom((Get-StatusColor $Status))
        $badge.VerticalAlignment = 'Center'
        $bt = New-Object System.Windows.Controls.TextBlock
        $bt.Text=$Status; $bt.FontSize=10; $bt.FontWeight='SemiBold'; $bt.Foreground='White'
        $badge.Child=$bt; $panel.Children.Add($lbl)|Out-Null; $panel.Children.Add($badge)|Out-Null
        $box.Content=$panel
    } else { $box.Content=$Content }
    $box
}
function Join-CanaryArgs {
    param([string[]]$Parts)
    ($Parts | ForEach-Object { if ($_ -match "[\s']") { "'$($_ -replace "'","''")'" } else { $_ } }) -join ' '
}

# ---------------------------------------------------------------------------
# Load config
# ---------------------------------------------------------------------------
$actions         = Import-CanaryJson (Join-Path $root 'config/actions.json')
$importedActions = Import-CanaryJson (Join-Path $root 'config/actions.win11debloat.json')
$features        = Import-CanaryJson (Join-Path $root 'config/features.win11debloat.json')
$apps            = Import-CanaryJson (Join-Path $root 'config/apps.win11debloat.json')
$browsers        = Import-CanaryJson (Join-Path $root 'config/browsers.json')
$devApps         = Import-CanaryJson (Join-Path $root 'config/dev-apps.json')
$statusConfig    = Import-CanaryJson (Join-Path $root 'config/feature-status.json')

$nativeActionCount   = if ($actions)         { @($actions.actions).Count }        else { 0 }
$importedActionCount = if ($importedActions)  { @($importedActions.actions).Count } else { 0 }
$featureCount        = if ($features)         { @($features.features).Count }       else { 0 }
$appCount            = if ($apps)             { @($apps.apps).Count }               else { 0 }

# ---------------------------------------------------------------------------
# Fix-Issues definitions
# Each entry: Title, Category, Symptom, ActionDesc, Risk, NeedsAdmin, Fix (scriptblock)
# ---------------------------------------------------------------------------
$script:FixItems = @(
    @{
        Title      = 'Battery usage statistics show 0%'
        Category   = 'Power'
        Symptom    = 'Settings > System > Power & battery > Battery usage shows 0% for every app even when the battery is actively draining.'
        ActionDesc = 'Service: restarts the Power service.  Cache: clears the energy-usage database so Windows rebuilds accurate per-app statistics from scratch.'
        Risk       = 'Safe'
        NeedsAdmin = $true
        Fix        = {
            Restart-Service 'Power' -Force -ErrorAction Stop
            $db = "$env:LOCALAPPDATA\Microsoft\Windows\PowerExperience"
            if (Test-Path $db) { Remove-Item "$db\*" -Recurse -Force -ErrorAction SilentlyContinue }
            'Power service restarted and battery-tracking cache cleared. Run the device on battery for a few hours and the statistics will rebuild.'
        }
    },
    @{
        Title      = 'No sound / audio not working'
        Category   = 'Audio'
        Symptom    = 'No audio from speakers or headphones, playback devices are missing, or the volume icon shows a red X.'
        ActionDesc = 'Service: stops and restarts Windows Audio Endpoint Builder then Windows Audio. This resolves most software-level audio failures without a reboot.'
        Risk       = 'Safe'
        NeedsAdmin = $true
        Fix        = {
            Restart-Service 'AudioEndpointBuilder' -Force -ErrorAction Stop
            Restart-Service 'AudioSrv'             -Force -ErrorAction Stop
            'Audio services restarted. Try playing audio — if devices are still missing, unplug and replug your headphones or check Device Manager.'
        }
    },
    @{
        Title      = 'Copy / paste (clipboard) broken'
        Category   = 'System'
        Symptom    = 'Ctrl+C / Ctrl+V stops working, clipboard history is empty, or paste inserts stale or wrong content.'
        ActionDesc = 'Cache: clears the clipboard queue via the WPF Clipboard API. Process: terminates rdpclip and clipup if running, forcing Windows to restart them on next use.'
        Risk       = 'Safe'
        NeedsAdmin = $false
        Fix        = {
            [System.Windows.Clipboard]::Clear()
            Get-Process 'rdpclip','clipup' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            'Clipboard cleared and sync processes reset. Try copying and pasting again.'
        }
    },
    @{
        Title      = 'Windows Search returns no results'
        Category   = 'Search'
        Symptom    = 'Start menu search shows a blank list, the search bar does not respond, or indexing is stuck at a low number for days.'
        ActionDesc = 'Service: stops WSearch, waits 2 seconds, then restarts it. Windows automatically resumes indexing from where it left off.'
        Risk       = 'Safe'
        NeedsAdmin = $true
        Fix        = {
            Stop-Service 'WSearch' -Force -ErrorAction SilentlyContinue
            Start-Sleep 2
            Start-Service 'WSearch' -ErrorAction Stop
            'Windows Search restarted. Indexing will resume in the background — search results will improve over the next few minutes.'
        }
    },
    @{
        Title      = 'Start menu or taskbar not responding'
        Category   = 'Shell'
        Symptom    = 'Clicking the Start button does nothing, taskbar buttons are frozen, or taskbar icons have disappeared.'
        ActionDesc = 'Process: terminates StartMenuExperienceHost and ShellExperienceHost, then restarts Explorer.exe. The shell reloads in ~3 seconds without rebooting.'
        Risk       = 'Safe'
        NeedsAdmin = $false
        Fix        = {
            'StartMenuExperienceHost','ShellExperienceHost','explorer' |
                ForEach-Object { Get-Process $_ -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
            Start-Sleep 1
            Start-Process 'explorer.exe'
            'Shell restarted. The taskbar and Start menu should respond within a few seconds.'
        }
    },
    @{
        Title      = 'Right-click context menu is slow (2–5 second delay)'
        Category   = 'Shell'
        Symptom    = 'Right-clicking a file or desktop takes several seconds before the context menu appears.'
        ActionDesc = 'Registry (HKCU): adds the key that reverts Windows 11 to the classic Windows 10 context menu, which loads instantly. Explorer is restarted to apply. Reversible — delete HKCU\Software\Classes\CLSID\{86ca1aa0...} to restore the new menu.'
        Risk       = 'Low risk'
        NeedsAdmin = $false
        Fix        = {
            $key = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
            New-Item $key -Force | Out-Null
            Set-ItemProperty $key '(Default)' '' -Type String
            Get-Process 'explorer' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep 1; Start-Process 'explorer.exe'
            'Classic context menu restored and Explorer restarted. Right-click menus will now appear instantly.'
        }
    },
    @{
        Title      = 'Network slow or high latency after wake'
        Category   = 'Network'
        Symptom    = 'Unexpected latency spikes, DNS lookups time out, or the network feels sluggish after waking from sleep.'
        ActionDesc = 'Command: runs ipconfig /flushdns (clears stale DNS cache), netsh winsock reset (resets the Winsock catalogue), and netsh int ip reset (resets TCP/IP stack). A reboot is recommended after running this fix.'
        Risk       = 'Safe'
        NeedsAdmin = $true
        Fix        = {
            & ipconfig /flushdns    2>&1 | Out-Null
            & netsh winsock reset   2>&1 | Out-Null
            & netsh int ip reset    2>&1 | Out-Null
            'DNS cache flushed and network stack reset. Reboot the PC to fully apply Winsock and TCP/IP changes.'
        }
    },
    @{
        Title      = 'System clock shows wrong time'
        Category   = 'System'
        Symptom    = 'The clock in the taskbar is wrong and "Sync now" in Date & Time settings returns an error.'
        ActionDesc = 'Service: unregisters and re-registers the Windows Time service, then forces an immediate NTP sync with w32tm /resync /force.'
        Risk       = 'Safe'
        NeedsAdmin = $true
        Fix        = {
            Stop-Service 'W32Time' -Force -ErrorAction SilentlyContinue
            & w32tm /unregister 2>&1 | Out-Null
            & w32tm /register   2>&1 | Out-Null
            Start-Service 'W32Time' -ErrorAction Stop
            & w32tm /resync /force 2>&1 | Out-Null
            'Windows Time service re-registered and clock synced. The taskbar clock will update within a few seconds.'
        }
    },
    @{
        Title      = '100% disk usage (SysMain / Superfetch)'
        Category   = 'Performance'
        Symptom    = 'Task Manager shows 100% disk usage driven by the SysMain process, even on an SSD.'
        ActionDesc = 'Service: stops SysMain and sets it to Disabled. SysMain preloads apps based on usage patterns — useful on spinning HDDs, wasteful on SSDs where load times are already near-instant.'
        Risk       = 'Low risk'
        NeedsAdmin = $true
        Fix        = {
            Stop-Service 'SysMain' -Force -ErrorAction Stop
            Set-Service  'SysMain' -StartupType Disabled
            'SysMain stopped and disabled. Disk usage should drop within seconds. Re-enable it in Services (services.msc) if app launch times slow down noticeably.'
        }
    },
    @{
        Title      = 'Windows Update stuck or showing errors'
        Category   = 'Update'
        Symptom    = 'Windows Update downloads get stuck at a percentage, show error codes like 0x80070002, or the update history is blank.'
        ActionDesc = 'Service: stops wuauserv, bits, cryptsvc, msiserver. Cache: deletes files in %SystemRoot%\SoftwareDistribution\Download. Service: restarts the update services so Windows re-downloads pending updates.'
        Risk       = 'Safe'
        NeedsAdmin = $true
        Fix        = {
            Stop-Service 'wuauserv','bits','cryptsvc','msiserver' -Force -ErrorAction SilentlyContinue
            $sd = "$env:SystemRoot\SoftwareDistribution\Download"
            if (Test-Path $sd) { Remove-Item "$sd\*" -Recurse -Force -ErrorAction SilentlyContinue }
            Start-Service 'wuauserv','bits','cryptsvc' -ErrorAction SilentlyContinue
            'Update cache cleared and services restarted. Open Windows Update and click Check for updates to retry.'
        }
    },
    @{
        Title      = 'Microsoft Store apps fail to install'
        Category   = 'Apps'
        Symptom    = 'Apps fail to install or update from the Microsoft Store with errors like 0x80073CF0, 0x80131500, or a perpetual spinning indicator.'
        ActionDesc = 'Command: runs WSReset.exe, which clears the Store cache and re-registers Store packages without removing installed apps.'
        Risk       = 'Safe'
        NeedsAdmin = $false
        Fix        = {
            Start-Process 'wsreset.exe' -Wait
            'Microsoft Store cache cleared. Try installing the app again — the Store window will reopen automatically.'
        }
    },
    @{
        Title      = 'File Explorer slow or crashing'
        Category   = 'Shell'
        Symptom    = 'File Explorer takes a long time to open folders, hangs on network paths, or crashes immediately on launch.'
        ActionDesc = 'Cache: deletes thumbcache_*.db files from %LOCALAPPDATA%\Microsoft\Windows\Explorer, which rebuilds the thumbnail database. Process: restarts Explorer.exe.'
        Risk       = 'Safe'
        NeedsAdmin = $false
        Fix        = {
            Get-Process 'explorer' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            $cacheDir = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
            if (Test-Path $cacheDir) {
                Get-ChildItem "$cacheDir\thumbcache_*.db" -ErrorAction SilentlyContinue |
                    Remove-Item -Force -ErrorAction SilentlyContinue
            }
            Start-Sleep 1; Start-Process 'explorer.exe'
            'Thumbnail cache cleared and Explorer restarted. Large folders should open faster now.'
        }
    },
    @{
        Title      = 'Printer queue stuck / spooler crashed'
        Category   = 'Printing'
        Symptom    = 'Print jobs are stuck in the queue, the printer shows as offline, or the Print Spooler service has stopped.'
        ActionDesc = 'Service: stops Spooler. Cache: removes all pending jobs from %SystemRoot%\System32\spool\PRINTERS. Service: restarts Spooler. Note: all queued jobs are permanently removed.'
        Risk       = 'Safe'
        NeedsAdmin = $true
        Fix        = {
            Stop-Service 'Spooler' -Force -ErrorAction SilentlyContinue
            Remove-Item "$env:SystemRoot\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue
            Start-Service 'Spooler' -ErrorAction Stop
            'Print spooler cleared and restarted. Queued jobs have been removed — resend your print jobs.'
        }
    }
)

# ---------------------------------------------------------------------------
# XAML
# ---------------------------------------------------------------------------
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Windows Debloated Canary"
        Width="1160" Height="840" MinWidth="980" MinHeight="680"
        WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" FontSize="13"
        UseLayoutRounding="True" SnapsToDevicePixels="True"
        Background="{DynamicResource {x:Static SystemColors.ControlBrushKey}}">

  <WindowChrome.WindowChrome>
    <WindowChrome ResizeBorderThickness="4" CaptionHeight="0"
                  GlassFrameThickness="0" UseAeroCaptionButtons="True"/>
  </WindowChrome.WindowChrome>

  <Window.Resources>
    <!-- Accent: all overridden from code using the user's real Windows accent colour -->
    <SolidColorBrush x:Key="AccentBrush"         Color="#0078D4"/>
    <SolidColorBrush x:Key="AccentHoverBrush"    Color="#106EBE"/>
    <SolidColorBrush x:Key="AccentPressedBrush"  Color="#005A9E"/>
    <SolidColorBrush x:Key="AccentDisabledBrush" Color="#A8CEED"/>
    <SolidColorBrush x:Key="AccentTextBrush"     Color="White"/>
    <!-- Console palette (intentionally fixed — terminal aesthetic) -->
    <SolidColorBrush x:Key="ConsoleBg"     Color="#1a1b26"/>
    <SolidColorBrush x:Key="ConsoleFg"     Color="#c0caf5"/>
    <SolidColorBrush x:Key="ConsoleBorder" Color="#2a2b3d"/>

    <Style x:Key="PrimaryBtn" TargetType="Button">
      <Setter Property="Background"      Value="{DynamicResource AccentBrush}"/>
      <Setter Property="Foreground"      Value="{DynamicResource AccentTextBrush}"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Padding"         Value="14,0"/>
      <Setter Property="Height"          Value="34"/>
      <Setter Property="FontWeight"      Value="SemiBold"/>
      <Setter Property="Cursor"          Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}"
                    CornerRadius="5" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="{DynamicResource AccentHoverBrush}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="{DynamicResource AccentPressedBrush}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Background" Value="{DynamicResource AccentDisabledBrush}"/>
                <Setter TargetName="bd" Property="Opacity"    Value="0.6"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SecondBtn" TargetType="Button">
      <Setter Property="Background"      Value="{DynamicResource {x:Static SystemColors.ControlBrushKey}}"/>
      <Setter Property="Foreground"      Value="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"/>
      <Setter Property="BorderBrush"     Value="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding"         Value="14,0"/>
      <Setter Property="Height"          Value="34"/>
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

    <Style x:Key="DangerBtn" TargetType="Button" BasedOn="{StaticResource SecondBtn}">
      <Setter Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
      <Setter Property="Foreground"  Value="{DynamicResource AccentBrush}"/>
    </Style>

    <Style TargetType="GroupBox">
      <Setter Property="Padding" Value="12,8,12,12"/>
      <Setter Property="Margin"  Value="0,0,0,12"/>
    </Style>
  </Window.Resources>

  <DockPanel x:Name="MainPanel" LastChildFill="True">

    <!-- HEADER -->
    <Border DockPanel.Dock="Top" Padding="20,14" BorderThickness="0,0,0,1"
            BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
            Background="{DynamicResource {x:Static SystemColors.WindowBrushKey}}">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <Border Width="44" Height="44" CornerRadius="9"
                Background="{DynamicResource AccentBrush}"
                Margin="0,0,14,0" VerticalAlignment="Center">
          <TextBlock Text="&#x229E;" FontSize="20" FontFamily="Segoe UI Symbol"
                     Foreground="{DynamicResource AccentTextBrush}"
                     HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <StackPanel Grid.Column="1" VerticalAlignment="Center">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="Windows Debloated Canary" FontSize="19" FontWeight="SemiBold"
                       Foreground="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"
                       VerticalAlignment="Center"/>
            <Border Margin="10,0,0,0" CornerRadius="10" Padding="8,2"
                    Background="{DynamicResource AccentBrush}" VerticalAlignment="Center">
              <TextBlock Text="v0.1.1" FontSize="10" FontWeight="Bold"
                         Foreground="{DynamicResource AccentTextBrush}"/>
            </Border>
            <Border Margin="5,0,0,0" CornerRadius="10" Padding="8,2"
                    Background="#d97706" VerticalAlignment="Center">
              <TextBlock Text="CANARY" FontSize="10" FontWeight="Bold" Foreground="White"/>
            </Border>
          </StackPanel>
          <TextBlock Margin="0,4,0,0" FontSize="12"
                     Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                     Text="Preview, test, and apply Windows debloat profiles — always dry-run first."/>
        </StackPanel>
        <Border Grid.Column="2" CornerRadius="6" Padding="14,9"
                BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
                BorderThickness="1" VerticalAlignment="Center">
          <TextBlock x:Name="StatsText" FontSize="11" TextAlignment="Right" LineHeight="20"
                     Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"/>
        </Border>
      </Grid>
    </Border>

    <!-- ACTION BAR -->
    <Border DockPanel.Dock="Bottom" Padding="18,9" BorderThickness="0,1,0,0"
            BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}"
            Background="{DynamicResource {x:Static SystemColors.WindowBrushKey}}">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
          <Ellipse x:Name="StatusDot" Width="9" Height="9" Fill="#16a34a"
                   Margin="0,0,9,0" VerticalAlignment="Center"/>
          <TextBlock x:Name="OutputBox" FontSize="12" TextWrapping="Wrap"
                     VerticalAlignment="Center" MaxWidth="580"
                     Foreground="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"
                     Text="Ready — run a dry-run preview before applying any changes."/>
        </StackPanel>
        <StackPanel Grid.Column="1" Orientation="Horizontal" Margin="16,0,0,0">
          <Button x:Name="PreviewButton" Content="&#x25B6;  Preview dry run"
                  MinWidth="154" Margin="0,0,8,0"
                  Style="{StaticResource PrimaryBtn}" IsDefault="True"/>
          <Button x:Name="ApplyButton" Content="&#x26A1;  Apply elevated"
                  MinWidth="148" Margin="0,0,8,0"
                  Style="{StaticResource DangerBtn}"/>
          <Button x:Name="CopyButton"  Content="&#x2398;  Copy command"
                  MinWidth="138" Margin="0,0,8,0"
                  Style="{StaticResource SecondBtn}"/>
          <Button x:Name="DocsButton"  Content="&#x2753;  README"
                  MinWidth="105"
                  Style="{StaticResource SecondBtn}"/>
        </StackPanel>
      </Grid>
    </Border>

    <!-- TABS -->
    <TabControl x:Name="MainTabs" Margin="14" FontSize="13">

      <!-- ── RUN ── -->
      <TabItem>
        <TabItem.Header><TextBlock Text="  Run  " Padding="4,2"/></TabItem.Header>
        <Grid Margin="12">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="310"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0" Margin="0,0,14,0">
            <GroupBox>
              <GroupBox.Header><TextBlock Text="Profile" FontWeight="SemiBold" FontSize="12"/></GroupBox.Header>
              <StackPanel>
                <TextBlock FontSize="11" Margin="0,0,0,8" TextWrapping="Wrap"
                           Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                           Text="Choose a preset, then customise optional features on the right."/>
                <ComboBox x:Name="ProfileCombo" Height="30">
                  <ComboBoxItem Content="Balanced"  IsSelected="True"/>
                  <ComboBoxItem Content="Privacy"/>
                  <ComboBoxItem Content="Gaming"/>
                  <ComboBoxItem Content="MaxSpace"/>
                  <ComboBoxItem Content="Custom"/>
                </ComboBox>
              </StackPanel>
            </GroupBox>
            <GroupBox>
              <GroupBox.Header><TextBlock Text="Browser" FontWeight="SemiBold" FontSize="12"/></GroupBox.Header>
              <StackPanel>
                <ComboBox x:Name="BrowserCombo" Height="30"/>
                <TextBlock x:Name="BrowserStatusText" Margin="0,8,0,0" FontSize="11"
                           TextWrapping="Wrap"
                           Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"/>
              </StackPanel>
            </GroupBox>
            <GroupBox Margin="0,0,0,0">
              <GroupBox.Header><TextBlock Text="Dry-run preview command" FontWeight="SemiBold" FontSize="12"/></GroupBox.Header>
              <StackPanel>
                <Border CornerRadius="5" Background="{DynamicResource ConsoleBg}"
                        BorderBrush="{DynamicResource ConsoleBorder}" BorderThickness="1">
                  <TextBox x:Name="CommandBox" Height="160" Padding="10" IsReadOnly="True"
                           TextWrapping="Wrap" AcceptsReturn="True"
                           FontFamily="Cascadia Code, Consolas, Courier New" FontSize="11"
                           Foreground="{DynamicResource ConsoleFg}" Background="Transparent"
                           BorderThickness="0" CaretBrush="{DynamicResource ConsoleFg}"
                           VerticalScrollBarVisibility="Auto"/>
                </Border>
                <TextBlock Margin="0,6,0,0" FontSize="11" TextWrapping="Wrap"
                           Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                           Text="&#x25B6; Preview runs this command exactly — no changes are made. &#x26A1; Apply builds the same command without -DryRunReport and launches it elevated via UAC."/>
              </StackPanel>
            </GroupBox>
          </StackPanel>
          <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto">
            <StackPanel>
              <GroupBox>
                <GroupBox.Header><TextBlock Text="Core options" FontWeight="SemiBold" FontSize="12"/></GroupBox.Header>
                <WrapPanel x:Name="CorePanel"/>
              </GroupBox>
              <GroupBox>
                <GroupBox.Header>
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="Risk-gated options" FontWeight="SemiBold" FontSize="12" VerticalAlignment="Center"/>
                    <Border Margin="8,0,0,0" CornerRadius="3" Padding="6,1" Background="#dc2626" VerticalAlignment="Center">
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
              <GroupBox>
                <GroupBox.Header><TextBlock Text="Categories" FontWeight="SemiBold" FontSize="12"/></GroupBox.Header>
                <WrapPanel x:Name="CategoryPanel"/>
              </GroupBox>
              <GroupBox Margin="0,0,0,0">
                <GroupBox.Header>
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="Developer apps" FontWeight="SemiBold" FontSize="12" VerticalAlignment="Center"/>
                    <Border Margin="8,0,0,0" CornerRadius="3" Padding="6,1" Background="#6b7280" VerticalAlignment="Center">
                      <TextBlock Text="Alpha · opt-in" FontSize="10" FontWeight="SemiBold" Foreground="White"/>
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

      <!-- ── FEATURE STATUS ── -->
      <TabItem>
        <TabItem.Header><TextBlock Text="  Feature Status  " Padding="4,2"/></TabItem.Header>
        <Grid Margin="12">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <TextBlock FontSize="12" Margin="0,0,0,10" TextWrapping="Wrap"
                     Foreground="{DynamicResource {x:Static SystemColors.GrayTextBrushKey}}"
                     Text="Status labels show the maturity of each capability. Preview Alpha and Beta features on disposable machines before using on daily systems."/>
          <ListView x:Name="FeatureStatusList" Grid.Row="1" FontSize="12">
            <ListView.View>
              <GridView>
                <GridViewColumn Header="Status" Width="110">
                  <GridViewColumn.CellTemplate>
                    <DataTemplate>
                      <Border x:Name="Badge" CornerRadius="3" Padding="7,2"
                              HorizontalAlignment="Left" Background="#6b7280">
                        <TextBlock Text="{Binding Status}" FontSize="10" FontWeight="SemiBold" Foreground="White"/>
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

      <!-- ── FIX ISSUES ── -->
      <TabItem>
        <TabItem.Header><TextBlock Text="  Fix Issues  " Padding="4,2"/></TabItem.Header>
        <Grid Margin="12">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <TextBlock Grid.Row="0" FontSize="12" Margin="0,0,0,6" TextWrapping="Wrap"
                     Foreground="{DynamicResource {x:Static SystemColors.ControlTextBrushKey}}"
                     Text="One-click fixes for common Windows 11 problems. Each card describes the symptom, what the fix actually does (Service / Registry / Cache / Command), and the risk level."/>
          <Border Grid.Row="1" BorderBrush="#d97706" BorderThickness="3,0,0,0"
                  CornerRadius="0,4,4,0" Padding="12,9" Margin="0,0,0,10"
                  Background="{DynamicResource {x:Static SystemColors.InfoBrushKey}}">
            <TextBlock FontSize="11" TextWrapping="Wrap"
                       Text="Some fixes require administrator rights. If the fix fails with an access error, close this window and relaunch via the Start-WindowsDebloatedCanary.bat file as administrator, or right-click it and choose Run as administrator."/>
          </Border>
          <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="FixPanel" Margin="0,2,0,0"/>
          </ScrollViewer>
        </Grid>
      </TabItem>

      <!-- ── SAFETY NOTES ── -->
      <TabItem>
        <TabItem.Header><TextBlock Text="  Safety Notes  " Padding="4,2"/></TabItem.Header>
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="16" MaxWidth="900">
            <Border BorderBrush="#d97706" BorderThickness="3,0,0,0"
                    CornerRadius="0,4,4,0" Padding="14,12" Margin="0,0,0,22"
                    Background="{DynamicResource {x:Static SystemColors.InfoBrushKey}}">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#x26A0;" FontSize="18" Foreground="#d97706"
                           Margin="0,0,12,0" VerticalAlignment="Center"/>
                <TextBlock FontSize="12" TextWrapping="Wrap" VerticalAlignment="Center"
                           Text="Canary build — always run a dry-run preview before applying. Create a restore point before applying on a daily machine."/>
              </StackPanel>
            </Border>
            <TextBlock Text="What each label means" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,8"/>
            <TextBlock FontSize="12" Margin="0,0,0,4"  TextWrapping="Wrap" Text="&#x2022;  Remove — uninstalls the app or provisioned package via AppX or WinGet. Recovery usually requires the Microsoft Store or WinGet."/>
            <TextBlock FontSize="12" Margin="0,0,0,4"  TextWrapping="Wrap" Text="&#x2022;  Stop / Disable — sets a service to Manual or Disabled start. Rollback is automatic from the run report."/>
            <TextBlock FontSize="12" Margin="0,0,0,4"  TextWrapping="Wrap" Text="&#x2022;  Registry — sets a DWORD/String value in HKLM or HKCU. The run report captures the before-value for rollback."/>
            <TextBlock FontSize="12" Margin="0,0,0,16" TextWrapping="Wrap" Text="&#x2022;  Policy — writes to a supported Group Policy key. Survives user sign-out and reboots. Rollback removes the key."/>
            <TextBlock Text="Before applying"           FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" Margin="0,0,0,18" TextWrapping="Wrap"
                       Text="Use Preview dry run first — it writes a full JSON action plan without changing anything. Keep restore points enabled. Review Alpha/Beta switches before using on a daily machine."/>
            <TextBlock Text="Rollback"                  FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" Margin="0,0,0,18" TextWrapping="Wrap"
                       Text="Registry, service, scheduled task, optional feature, browser policy, and Git config changes capture before-state for automatic rollback. Removed apps and protected browser defaults require manual reinstall or Settings confirmation."/>
            <TextBlock Text="Browser defaults"          FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" Margin="0,0,0,18" TextWrapping="Wrap"
                       Text="Windows protects per-user default browser changes with hash validation. This tool installs via WinGet and imports new-user associations. Current users still confirm in Settings > Apps > Default apps."/>
            <TextBlock Text="Windows theming"           FontSize="15" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock FontSize="12" TextWrapping="Wrap"
                       Text="The GUI reads your Windows accent colour and dark/light mode at launch. Buttons, icon tiles, and version badges all use your real system accent colour. All other colours use SystemColors so the window follows your Windows theme automatically."/>
          </StackPanel>
        </ScrollViewer>
      </TabItem>

    </TabControl>
  </DockPanel>
</Window>
'@

# ---------------------------------------------------------------------------
# Load window + inject accent resources
# ---------------------------------------------------------------------------
$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

$window.Resources['AccentBrush']         = New-FrozenBrush $script:AccentColor
$window.Resources['AccentHoverBrush']    = New-FrozenBrush $script:AccentHover
$window.Resources['AccentPressedBrush']  = New-FrozenBrush $script:AccentPressed
$window.Resources['AccentDisabledBrush'] = New-FrozenBrush $script:AccentDisabled
$window.Resources['AccentTextBrush']     = New-FrozenBrush $script:AccentTextColor

# ---------------------------------------------------------------------------
# Named element references
# ---------------------------------------------------------------------------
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
$fixPanel          = $window.FindName('FixPanel')

# ---------------------------------------------------------------------------
# DWM integration
# ---------------------------------------------------------------------------
$window.Add_SourceInitialized({
    try {
        $src  = [System.Windows.Interop.HwndSource]::FromVisual($window)
        $hwnd = $src.Handle
        [WinNative]::SetDarkTitleBar($hwnd, $script:IsDarkMode)
        $micaOk = [WinNative]::TryMica($hwnd) -or [WinNative]::TryMicaLegacy($hwnd)
        if (-not $micaOk) {
            $c = $script:AccentColor
            $abgr = ([int]150 -shl 24) -bor ([int]$c.B -shl 16) -bor ([int]$c.G -shl 8) -bor [int]$c.R
            [WinNative]::TryAcrylic($hwnd, $abgr)
        }
    } catch {}
})

# ---------------------------------------------------------------------------
# Status helper
# ---------------------------------------------------------------------------
function Set-CanaryStatus {
    param([string]$Message, [string]$DotColor = '#16a34a')
    $outputBox.Text = $Message
    try { $statusDot.Fill = [System.Windows.Media.BrushConverter]::new().ConvertFrom($DotColor) } catch {}
}

# ---------------------------------------------------------------------------
# Populate stats, feature list, browser combo
# ---------------------------------------------------------------------------
$statsText.Text = "$nativeActionCount native actions`n$importedActionCount imported actions`n$featureCount features  ·  $appCount apps"

if ($statusConfig) {
    foreach ($f in @($statusConfig.features | Sort-Object status, area, name)) {
        $featureStatusList.Items.Add([pscustomobject]@{
            Status  = [string]$f.status
            Area    = [string]$f.area
            Name    = [string]$f.name
            Summary = [string]$f.summary
        }) | Out-Null
    }
}

if ($browsers) {
    foreach ($b in @($browsers.browsers)) {
        $s    = if ($statusConfig) { Get-CanaryStatus $statusConfig 'browser.replacement' 'Beta' } else { 'Beta' }
        $item = New-Object System.Windows.Controls.ComboBoxItem
        $item.Content    = "$($b.name)  [$($b.id)]  — $s"
        $item.Tag        = $b.id
        $item.ToolTip    = $b.description
        $item.IsSelected = ($b.id -eq $browsers.defaultBrowser)
        $browserCombo.Items.Add($item) | Out-Null
    }
}

# ---------------------------------------------------------------------------
# Build checkboxes
# ---------------------------------------------------------------------------
$state = @{}

# Core — label says what type of change the option makes
foreach ($item in @(
    @{ Key='RunDefaults';           Label='Run balanced defaults';
       Checked=$true;  Status='Stable'
       Tip='Applies the Balanced profile using imported Win11Debloat registry and service actions. Type: Registry · Service · Policy.' },
    @{ Key='RestorePoint';          Label='Create restore point';
       Checked=$true;  Status='Stable'
       Tip='Asks Windows to create a System Restore point before making any changes. Type: System checkpoint.' },
    @{ Key='DisableEdgeBackground'; Label='Quiet Edge background';
       Checked=$true;  Status='Beta'
       Tip='Policy: sets AllowPrelaunch=0 and BackgroundModeEnabled=0 in the Edge policy hive so Edge does not run at startup or in the background.' },
    @{ Key='DisableEdgePrompts';    Label='Reduce Edge prompts';
       Checked=$true;  Status='Beta'
       Tip='Policy: suppresses Edge first-run wizard, default-browser nag, and import prompts via supported Group Policy keys.' },
    @{ Key='RemoveEdgeShortcut';    Label='Remove Edge desktop shortcut';
       Checked=$false; Status='Beta'
       Tip='Remove: deletes Edge shortcuts from Public Desktop and current-user Desktop if present.' },
    @{ Key='SetDefaultBrowser';     Label='Import new-user browser default';
       Checked=$false; Status='Beta'
       Tip='Registry: imports a default-app association XML for new user profiles. Current users still confirm the change in Settings > Apps > Default apps.' }
)) {
    $box = New-CanaryCheckBox -Content $item.Label -Checked $item.Checked -Status $item.Status -ToolTip $item.Tip
    $state[$item.Key] = $box
    $corePanel.Children.Add($box) | Out-Null
}

# Risk-gated
foreach ($item in @(
    @{ Key='RemoveWingetBloat';             Label='Remove WinGet bloat list';
       Checked=$false; Status='Alpha'
       Tip='Remove: uninstalls package IDs listed in config/winget-bloat.txt via WinGet. Reinstall with winget install <id>.' },
    @{ Key='DisableHibernation';            Label='Disable hibernation';
       Checked=$false; Status='Alpha'
       Tip='Command: runs powercfg /h off. Deletes hiberfil.sys (saves disk space equal to installed RAM). Reversible with powercfg /h on.' },
    @{ Key='DisableReservedStorage';        Label='Disable reserved storage';
       Checked=$false; Status='Alpha'
       Tip='Registry: sets ReservedStorageState=0 (DISM). Frees ~7 GB reserved for updates. May slow future update downloads slightly.' },
    @{ Key='CleanupPreviousWindowsInstall'; Label='Clean Windows.old';
       Checked=$false; Status='Alpha'
       Tip='Command: runs Disk Cleanup task to remove the previous Windows installation folder. Permanent — cannot roll back to the previous OS version after this.' },
    @{ Key='EnableSandbox';                 Label='Enable Windows Sandbox';
       Checked=$false; Status='Beta'
       Tip='Optional feature: enables the WindowsSandbox Windows feature via DISM. Requires a supported Windows 11 edition. Reboot needed.' },
    @{ Key='EnableWSL';                     Label='Enable WSL';
       Checked=$false; Status='Beta'
       Tip='Optional feature: enables Microsoft-Windows-Subsystem-Linux and VirtualMachinePlatform via DISM. Reboot needed.' }
)) {
    $box = New-CanaryCheckBox -Content $item.Label -Checked $item.Checked -Status $item.Status -ToolTip $item.Tip
    $state[$item.Key] = $box
    $riskPanel.Children.Add($box) | Out-Null
}

# Categories
$catMeta = @{
    Apps='Beta'; Privacy='Beta'; AI='Beta'; System='Beta'; WindowsUpdate='Beta'
    Appearance='Beta'; StartSearch='Beta'; Taskbar='Beta'; FileExplorer='Beta'
    Multitasking='Beta'; Browsers='Beta'; Cleanup='Stable'; Startup='Beta'; Git='Stable'
}
$catTips = @{
    Apps         = 'Remove: uninstalls AppX/provisioned packages. Some may be restored from the Microsoft Store.'
    Privacy      = 'Registry · Policy: disables telemetry, advertising ID, activity history, location, and diagnostic data.'
    AI           = 'Registry · Policy: disables Copilot, Recall, Click to Do, and AI features in Paint/Notepad/Edge.'
    System       = 'Registry · Service: applies safe system policy and service adjustments.'
    WindowsUpdate= 'Registry · Policy: adjusts update behaviour and delivery optimisation peer-to-peer settings.'
    Appearance   = 'Registry: sets dark mode, disables animations and transparency, adjusts lock screen and Spotlight.'
    StartSearch  = 'Registry · Policy: removes recommendations, taskbar search box, and Store suggestions.'
    Taskbar      = 'Registry: hides Task View, Chat, Widgets; adjusts combine mode and taskbar alignment.'
    FileExplorer = 'Registry: shows extensions, drive letters, compact view; sets Explorer to open This PC.'
    Multitasking = 'Registry: adjusts Snap, Alt+Tab, and window behaviour settings.'
    Browsers     = 'Policy · Registry: applies Edge background/prompt controls and browser default association settings.'
    Cleanup      = 'Command: runs temp cleanup and DISM component cleanup (Stable). Hibernation/storage recovery are Alpha.'
    Startup      = 'Registry: removes known safe entries from HKCU and HKLM Run keys.'
    Git          = 'Config: applies developer-friendly global Git defaults (core.autocrlf, pull.rebase, etc.).'
}
foreach ($cat in @('Apps','Privacy','AI','System','WindowsUpdate','Appearance',
                    'StartSearch','Taskbar','FileExplorer','Multitasking',
                    'Browsers','Cleanup','Startup','Git')) {
    $s   = if ($catMeta.ContainsKey($cat))  { $catMeta[$cat]  } else { 'Beta' }
    $tip = if ($catTips.ContainsKey($cat))  { $catTips[$cat]  } else { '' }
    $box = New-CanaryCheckBox -Content $cat -Checked $false -Status $s -ToolTip $tip
    $state["Category.$cat"] = $box
    $categoryPanel.Children.Add($box) | Out-Null
}

# Dev apps
if ($devApps) {
    foreach ($app in @($devApps.apps)) {
        $s   = if ($app.installType -eq 'manual') { 'Unreleased' } else { [string]$statusConfig.defaults.developerApps }
        $tip = if ($app.installType -eq 'manual') {
            "$($app.description) — $($app.manualNote)"
        } else {
            "Install: $($app.description) Type: $($app.installType)$(if($app.wingetId){" · WinGet ID: $($app.wingetId)"})$(if($app.npmPackage){" · npm: $($app.npmPackage)"})"
        }
        $box = New-CanaryCheckBox -Content $app.name -Checked ([bool]$app.defaultSelected) -Status $s -ToolTip $tip
        if ($app.installType -eq 'manual') { $box.IsChecked = $false; $box.IsEnabled = $false }
        $state["Dev.$($app.id)"] = $box
        $devPanel.Children.Add($box) | Out-Null
    }
}

# ---------------------------------------------------------------------------
# Build Fix-Issues cards
# ---------------------------------------------------------------------------
$catColors = @{
    Power='#d97706'; Audio='#7c3aed'; System='#2563eb'; Search='#16a34a'
    Shell='#475569'; Network='#0891b2'; Performance='#dc2626'; Update='#d97706'
    Apps='#16a34a'; Printing='#64748b'
}

function New-FixCard {
    param([hashtable]$Item, [object]$Win)

    $catColor  = if ($catColors.ContainsKey($Item.Category)) { $catColors[$Item.Category] } else { '#475569' }
    $riskColor = switch ($Item.Risk) { 'Safe' { '#16a34a' } 'Low risk' { '#d97706' } default { '#dc2626' } }
    $conv      = [System.Windows.Media.BrushConverter]::new()

    # Card border
    $card = New-Object System.Windows.Controls.Border
    $card.CornerRadius    = [System.Windows.CornerRadius]::new(6)
    $card.Margin          = [System.Windows.Thickness]::new(0,0,0,10)
    $card.Padding         = [System.Windows.Thickness]::new(14,12,14,12)
    $card.BorderThickness = [System.Windows.Thickness]::new(1)
    $card.BorderBrush     = [System.Windows.SystemColors]::ActiveBorderBrush
    $card.Background      = [System.Windows.SystemColors]::WindowBrush

    $stack = New-Object System.Windows.Controls.StackPanel

    # — Row 1: header (category badge + title + risk badge + Fix button) —
    $row1 = New-Object System.Windows.Controls.DockPanel
    $row1.LastChildFill = $true
    $row1.Margin = [System.Windows.Thickness]::new(0,0,0,8)

    # Fix button (docked right)
    $fixBtn = New-Object System.Windows.Controls.Button
    $fixBtn.Content = 'Fix now'
    $fixBtn.Style   = $Win.Resources['PrimaryBtn']
    $fixBtn.MinWidth = 90
    $fixBtn.Margin  = [System.Windows.Thickness]::new(12,0,0,0)
    $fixBtn.VerticalAlignment = 'Center'
    [System.Windows.Controls.DockPanel]::SetDock($fixBtn, 'Right')
    $row1.Children.Add($fixBtn) | Out-Null

    # Title group (fills remaining space)
    $titlePanel = New-Object System.Windows.Controls.StackPanel
    $titlePanel.Orientation = 'Horizontal'
    $titlePanel.VerticalAlignment = 'Center'

    foreach ($badge in @(
        @{ Text=$Item.Category; Color=$catColor },
        @{ Text=$Item.Risk;     Color=$riskColor }
    )) {
        $b = New-Object System.Windows.Controls.Border
        $b.CornerRadius = [System.Windows.CornerRadius]::new(3)
        $b.Padding = [System.Windows.Thickness]::new(6,1,6,1)
        $b.Margin  = [System.Windows.Thickness]::new(0,0,8,0)
        $b.Background = $conv.ConvertFrom($badge.Color)
        $b.VerticalAlignment = 'Center'
        $bt = New-Object System.Windows.Controls.TextBlock
        $bt.Text = $badge.Text; $bt.FontSize=10; $bt.FontWeight='SemiBold'; $bt.Foreground='White'
        $b.Child = $bt
        $titlePanel.Children.Add($b) | Out-Null
    }

    $titleTb = New-Object System.Windows.Controls.TextBlock
    $titleTb.Text = $Item.Title
    $titleTb.FontWeight = 'SemiBold'
    $titleTb.FontSize = 13
    $titleTb.VerticalAlignment = 'Center'
    $titleTb.Foreground = [System.Windows.SystemColors]::ControlTextBrush
    $titlePanel.Children.Add($titleTb) | Out-Null
    $row1.Children.Add($titlePanel) | Out-Null
    $stack.Children.Add($row1) | Out-Null

    # Separator
    $sep = New-Object System.Windows.Controls.Separator
    $sep.Margin = [System.Windows.Thickness]::new(0,0,0,8)
    $stack.Children.Add($sep) | Out-Null

    # — Row 2: Symptom —
    $symTb = New-Object System.Windows.Controls.TextBlock
    $symTb.FontSize = 11; $symTb.TextWrapping = 'Wrap'
    $symTb.Margin   = [System.Windows.Thickness]::new(0,0,0,4)
    $symTb.Foreground = [System.Windows.SystemColors]::ControlTextBrush
    $symTb.Text = "Symptom: $($Item.Symptom)"
    $stack.Children.Add($symTb) | Out-Null

    # — Row 3: Action description —
    $actTb = New-Object System.Windows.Controls.TextBlock
    $actTb.FontSize = 11; $actTb.TextWrapping = 'Wrap'
    $actTb.Margin   = [System.Windows.Thickness]::new(0,0,0,10)
    $actTb.Foreground = [System.Windows.SystemColors]::GrayTextBrush
    $actTb.Text = "Fix: $($Item.ActionDesc)"
    $stack.Children.Add($actTb) | Out-Null

    # — Row 4: Result status —
    $statusTb = New-Object System.Windows.Controls.TextBlock
    $statusTb.FontSize = 11; $statusTb.TextWrapping = 'Wrap'
    $statusTb.Foreground = [System.Windows.SystemColors]::GrayTextBrush
    $stack.Children.Add($statusTb) | Out-Null

    # Wire Fix button
    $capturedItem   = $Item
    $capturedStatus = $statusTb
    $capturedBtn    = $fixBtn

    $fixBtn.Add_Click({
        $capturedBtn.IsEnabled = $false
        $capturedBtn.Content   = 'Working…'
        $capturedStatus.Text   = ''
        try {
            if ($capturedItem.NeedsAdmin -and -not (Test-IsElevated)) {
                $capturedStatus.Foreground = $conv.ConvertFrom('#d97706')
                $capturedStatus.Text = 'Administrator rights required. Relaunch the script as administrator (right-click > Run as administrator) and try again.'
                return
            }
            $result = & $capturedItem.Fix
            $capturedStatus.Foreground = $conv.ConvertFrom('#16a34a')
            $capturedStatus.Text = "Done: $result"
        } catch {
            $capturedStatus.Foreground = $conv.ConvertFrom('#dc2626')
            $capturedStatus.Text = "Error: $($_.Exception.Message)"
        } finally {
            $capturedBtn.IsEnabled = $true
            $capturedBtn.Content   = 'Fix now'
        }
    }.GetNewClosure())

    $card.Child = $stack
    return $card
}

foreach ($item in $script:FixItems) {
    $fixPanel.Children.Add((New-FixCard -Item $item -Win $window)) | Out-Null
}

# ---------------------------------------------------------------------------
# Command builder
# ---------------------------------------------------------------------------
function Get-CanaryCommandArgs {
    $list = New-Object System.Collections.Generic.List[string]

    $sel = ([System.Windows.Controls.ComboBoxItem]$profileCombo.SelectedItem).Content
    $list.Add('-Profile') | Out-Null; $list.Add([string]$sel) | Out-Null

    foreach ($key in @('RunDefaults','RestorePoint','RemoveEdgeShortcut',
                        'DisableEdgeBackground','DisableEdgePrompts','SetDefaultBrowser',
                        'RemoveWingetBloat','DisableHibernation','DisableReservedStorage',
                        'CleanupPreviousWindowsInstall','EnableSandbox','EnableWSL')) {
        if ($state.ContainsKey($key) -and $state[$key].IsChecked) { $list.Add("-$key") | Out-Null }
    }

    $cats = @(foreach ($cat in @('Apps','Privacy','AI','System','WindowsUpdate','Appearance',
                                  'StartSearch','Taskbar','FileExplorer','Multitasking',
                                  'Browsers','Cleanup','Startup','Git')) {
        if ($state.ContainsKey("Category.$cat") -and $state["Category.$cat"].IsChecked) { $cat }
    })
    if ($cats.Count -gt 0) {
        $list.Add('-Categories') | Out-Null
        $list.Add($cats -join ',') | Out-Null
    }

    $bsel = [System.Windows.Controls.ComboBoxItem]$browserCombo.SelectedItem
    if ($bsel -and $bsel.Tag -and $bsel.Tag -ne 'none') {
        $list.Add('-OfferBrowserReplacement') | Out-Null
        $list.Add('-PreferredBrowser')        | Out-Null
        $list.Add([string]$bsel.Tag)          | Out-Null
    }

    if ($devApps) {
        $devSel = @(foreach ($app in @($devApps.apps)) {
            if ($state.ContainsKey("Dev.$($app.id)") -and
                $state["Dev.$($app.id)"].IsChecked -and
                $app.installType -ne 'manual') { $app.id }
        })
        if ($devSel.Count -gt 0) {
            $list.Add('-OfferDevApps') | Out-Null
            $list.Add('-DevApps')      | Out-Null
            $list.Add($devSel -join ',') | Out-Null
        }
    }

    return [string[]]$list
}

function Update-CanaryCommand {
    $prev  = Join-Path $env:TEMP 'wdc-preview.json'
    $parts = @('-ExecutionPolicy','Bypass','-File',$enginePath) +
             (Get-CanaryCommandArgs) + @('-DryRunReport',$prev)
    $commandBox.Text = "powershell.exe $(Join-CanaryArgs -Parts $parts)"

    $bsel = [System.Windows.Controls.ComboBoxItem]$browserCombo.SelectedItem
    $browserStatusText.Text = if ($bsel -and $bsel.Tag -and $bsel.Tag -ne 'none') {
        'Browser replacement is Beta. Current-user defaults still require Windows Settings confirmation.'
    } else { 'No browser replacement selected.' }
}

# ---------------------------------------------------------------------------
# Wire change events
# ---------------------------------------------------------------------------
foreach ($ctrl in $state.Values) { $ctrl.Add_Click({ Update-CanaryCommand }) }
$profileCombo.Add_SelectionChanged({ Update-CanaryCommand })
$browserCombo.Add_SelectionChanged({ Update-CanaryCommand })

# ---------------------------------------------------------------------------
# Button handlers
# ---------------------------------------------------------------------------
$previewButton.Add_Click({
    try {
        $prev  = Join-Path $env:TEMP 'wdc-preview.json'
        $parts = @('-ExecutionPolicy','Bypass','-File',$enginePath) +
                 (Get-CanaryCommandArgs) + @('-DryRunReport',$prev)
        Set-CanaryStatus 'Running dry-run preview…' '#d97706'
        $proc = Start-Process powershell.exe -ArgumentList $parts -Wait -PassThru -WindowStyle Hidden
        if ($proc.ExitCode -eq 0) {
            Set-CanaryStatus "Dry run complete — report saved to: $prev" '#16a34a'
        } else {
            Set-CanaryStatus "Dry run exited $($proc.ExitCode). Check: $prev" '#dc2626'
        }
    } catch { Set-CanaryStatus "Error: $($_.Exception.Message)" '#dc2626' }
})

$applyButton.Add_Click({
    $confirm = [System.Windows.MessageBox]::Show(
        "This will launch an elevated PowerShell session and APPLY the selected debloat changes to Windows.`n`nHave you run a dry-run preview first and reviewed the output?`n`nSelect Yes to continue or No to cancel.",
        'Apply changes — confirmation required',
        [System.Windows.MessageBoxButton]::YesNo,
        [System.Windows.MessageBoxImage]::Warning
    )
    if ($confirm -ne [System.Windows.MessageBoxResult]::Yes) {
        Set-CanaryStatus 'Apply cancelled.' '#d97706'
        return
    }
    $parts = @('-NoExit','-ExecutionPolicy','Bypass','-File',$enginePath) + (Get-CanaryCommandArgs)
    Start-Process powershell.exe -ArgumentList $parts -Verb RunAs
    Set-CanaryStatus 'Launched elevated PowerShell for apply run.' (Get-HexColor $script:AccentColor)
})

$copyButton.Add_Click({
    [System.Windows.Clipboard]::SetText($commandBox.Text)
    Set-CanaryStatus 'Command copied to clipboard.' '#16a34a'
})

$docsButton.Add_Click({
    Start-Process -FilePath (Join-Path $root 'README.md')
})

# ---------------------------------------------------------------------------
# Initial render + show
# ---------------------------------------------------------------------------
Update-CanaryCommand
$window.ShowDialog() | Out-Null
