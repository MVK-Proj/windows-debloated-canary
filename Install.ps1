#requires -version 5.1
<#
.SYNOPSIS
    One-line ephemeral installer for Windows Debloated Canary.

.DESCRIPTION
    Downloads Windows Debloated Canary from GitHub, verifies prerequisites,
    and optionally launches the native WPF GUI.

    By default the installer runs in EPHEMERAL mode: files are placed in %TEMP%
    and automatically deleted when this terminal session closes.
    Pass -Persistent to keep a permanent installation instead.

    One-liner (elevated PowerShell):
        irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1 | iex

    One-liner with GUI auto-launch:
        & ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -LaunchGui

    Permanent install:
        & ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -Persistent

.PARAMETER Path
    Where to place the files. Defaults to a timestamped folder in %TEMP% (ephemeral)
    or %USERPROFILE%\WindowsDebloatedCanary when -Persistent is set.

.PARAMETER Branch
    GitHub branch to download. Default: main

.PARAMETER LaunchGui
    Launch the native WPF GUI immediately after the download completes.

.PARAMETER NoPrompts
    Skip all interactive prompts and accept defaults silently.

.PARAMETER Persistent
    Keep the installation permanently after this terminal closes.
    Without this flag the downloaded files are deleted automatically on session exit.

.PARAMETER Force
    Bypass security-sensitive double-confirmation prompts.
    For advanced users or scripted environments only.
#>
[CmdletBinding()]
param(
    [string]$Path,
    [string]$Branch    = 'main',
    [switch]$LaunchGui,
    [switch]$NoPrompts,
    [switch]$Persistent,
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Resolve install path based on mode
if (-not $Path) {
    $Path = if ($Persistent) {
        "$env:USERPROFILE\WindowsDebloatedCanary"
    } else {
        Join-Path $env:TEMP "WDC-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    }
}

try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

# ─────────────────────────────────────────────────────────────────────────────
# Output helpers
# ─────────────────────────────────────────────────────────────────────────────

function Write-Banner {
    Write-Host ''
    Write-Host '  ╔══════════════════════════════════════════════════════════════╗' -ForegroundColor Cyan
    Write-Host '  ║      Windows Debloated Canary  ·  Installer  v0.2.0          ║' -ForegroundColor Cyan
    Write-Host '  ║      Preview  ·  Test  ·  Apply — safely, reversibly         ║' -ForegroundColor Cyan
    Write-Host '  ╚══════════════════════════════════════════════════════════════╝' -ForegroundColor Cyan
    Write-Host ''
}

function Write-Step { param([string]$Icon,[string]$Msg,[string]$Color='White') Write-Host "  $Icon  $Msg" -ForegroundColor $Color }
function Write-Ok   { param([string]$Msg) Write-Step '[OK] ' $Msg 'Green'  }
function Write-Info { param([string]$Msg) Write-Step '[ > ]' $Msg 'Cyan'   }
function Write-Warn { param([string]$Msg) Write-Step '[!!!]' $Msg 'Yellow' }
function Write-Fail { param([string]$Msg) Write-Step '[ERR]' $Msg 'Red'    }
function Write-Rule { Write-Host '  ────────────────────────────────────────────────────────────────' -ForegroundColor DarkGray }
function Write-Cmd  { param([string]$Cmd) Write-Host "      $Cmd" -ForegroundColor Yellow }
function Write-Dim  { param([string]$Msg) Write-Host "      $Msg" -ForegroundColor DarkGray }

# ─────────────────────────────────────────────────────────────────────────────
# Prerequisite checks
# ─────────────────────────────────────────────────────────────────────────────

function Assert-Windows {
    if ($env:OS -ne 'Windows_NT') {
        Write-Fail 'Windows Debloated Canary requires Windows 10 or 11.'
        exit 1
    }
    $build = [System.Environment]::OSVersion.Version.Build
    if ($build -lt 19041) {
        Write-Warn "Windows build $build detected. Build 19041 (20H1) or later is recommended."
    } else {
        Write-Ok "Windows build $build — supported."
    }
}

function Assert-PowerShell {
    $v = $PSVersionTable.PSVersion
    if ($v.Major -lt 5 -or ($v.Major -eq 5 -and $v.Minor -lt 1)) {
        Write-Fail "PowerShell 5.1 or later is required (found $v)."
        exit 1
    }
    Write-Ok "PowerShell $v — OK."
}

function Test-IsAdmin {
    $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    ([System.Security.Principal.WindowsPrincipal]$id).IsInRole(
        [System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-Admin {
    if (Test-IsAdmin) {
        Write-Ok 'Running as administrator.'
        return
    }

    Write-Warn 'Not running as administrator.'

    # Attempt UAC elevation when invoked as a file (not piped)
    $scriptFile = $MyInvocation.ScriptName
    if ($scriptFile -and (Test-Path $scriptFile)) {
        Write-Info 'Requesting elevation via UAC...'
        $args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$scriptFile`"",
                  '-Branch', "`"$Branch`"")
        if ($Path)       { $args += @('-Path',       "`"$Path`"")  }
        if ($Persistent) { $args += '-Persistent' }
        if ($LaunchGui)  { $args += '-LaunchGui'  }
        if ($NoPrompts)  { $args += '-NoPrompts'  }
        if ($Force)      { $args += '-Force'      }
        try {
            Start-Process powershell.exe -Verb RunAs -ArgumentList $args
            exit 0
        } catch {
            Write-Warn 'UAC elevation was declined or is unavailable.'
        }
    }

    Write-Warn 'Continuing without admin elevation.'
    Write-Warn 'The GUI and dry-run preview work without it.'
    Write-Warn '"Apply elevated" in the GUI will prompt for elevation when needed.'
}

# ─────────────────────────────────────────────────────────────────────────────
# Ephemeral cleanup
# Registers a PowerShell.Exiting event that removes the temp folder when
# this terminal session ends. The MessageData pattern passes $Path into
# the action script block without relying on variable capture.
# ─────────────────────────────────────────────────────────────────────────────

function Register-EphemeralCleanup {
    param([string]$CleanPath)
    $null = Register-EngineEvent -SourceIdentifier PowerShell.Exiting `
        -MessageData $CleanPath -Action {
            $target = $Event.MessageData
            if ($target -and (Test-Path $target)) {
                Remove-Item -Path $target -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
}

# ─────────────────────────────────────────────────────────────────────────────
# Security double-confirmation
# Requires the user to type CONFIRM after an initial y/n prompt.
# Pass -Force to the installer to bypass both prompts in scripted environments.
# ─────────────────────────────────────────────────────────────────────────────

function Confirm-SecurityOperation {
    param([string]$Operation)

    if ($Force) {
        Write-Warn "Security confirmation bypassed (-Force). Operation: $Operation"
        return $true
    }

    Write-Host ''
    Write-Host "  ⚠  Security-sensitive operation: $Operation" -ForegroundColor Yellow
    Write-Dim  'This can modify system settings. Ensure you have a restore point first.'
    Write-Host ''

    $step1 = Read-Host '  Proceed? [yes/no]'
    if ($step1 -notmatch '^[Yy](es)?$') {
        Write-Info 'Cancelled.'
        return $false
    }

    $step2 = Read-Host '  Type CONFIRM to proceed'
    if ($step2 -cne 'CONFIRM') {
        Write-Warn 'Phrase did not match. Cancelled.'
        return $false
    }

    return $true
}

# ─────────────────────────────────────────────────────────────────────────────
# Download helpers
# ─────────────────────────────────────────────────────────────────────────────

function Install-FromZip {
    param([string]$DestPath, [string]$Br)

    $url = "https://github.com/Mykola-08/windows-debloated-canary/archive/refs/heads/$Br.zip"
    $zip = Join-Path $env:TEMP "wdc-$Br-$(Get-Random).zip"
    $tmp = Join-Path $env:TEMP "wdc-extract-$(Get-Random)"

    Write-Info "Downloading branch '$Br' from GitHub..."
    try {
        [System.Net.ServicePointManager]::SecurityProtocol =
            [System.Net.SecurityProtocolType]::Tls12 -bor
            [System.Net.SecurityProtocolType]::Tls13
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'WindowsDebloatedCanary-Installer/2.0')
        $wc.DownloadFile($url, $zip)
    } catch {
        Write-Fail "Download failed: $_"
        Write-Warn 'Check your internet connection or clone manually:'
        Write-Cmd  "git clone https://github.com/Mykola-08/windows-debloated-canary.git `"$DestPath`""
        exit 1
    }

    Write-Info 'Extracting archive...'
    try {
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
    } catch {
        Write-Fail "Extraction failed: $_"
        exit 1
    }

    $extracted = Get-ChildItem -Path $tmp -Directory | Select-Object -First 1
    if (-not $extracted) {
        Write-Fail 'Unexpected archive structure — no top-level folder found.'
        exit 1
    }

    if (Test-Path $DestPath) { Remove-Item -Path $DestPath -Recurse -Force }
    Move-Item -Path $extracted.FullName -Destination $DestPath -Force
    Remove-Item -Path $zip, $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Ok "Extracted to: $DestPath"
}

function Install-FromGit {
    param([string]$DestPath, [string]$Br)

    Write-Info "Cloning repository (branch: $Br)..."
    if (Test-Path $DestPath) { Remove-Item -Path $DestPath -Recurse -Force }

    & git clone --depth 1 --branch $Br `
        'https://github.com/Mykola-08/windows-debloated-canary.git' $DestPath 2>&1 | Out-Null

    if ($LASTEXITCODE -ne 0) {
        Write-Warn 'git clone failed — falling back to ZIP download.'
        Install-FromZip -DestPath $DestPath -Br $Br
    } else {
        Write-Ok "Cloned to: $DestPath"
    }
}

# ─────────────────────────────────────────────────────────────────────────────
# Verification
# ─────────────────────────────────────────────────────────────────────────────

function Assert-Installed {
    param([string]$DestPath)
    $gui    = Join-Path $DestPath 'Start-WindowsDebloatedCanary.ps1'
    $engine = Join-Path $DestPath 'Invoke-WinDeepDebloat.ps1'
    if (-not (Test-Path $gui) -or -not (Test-Path $engine)) {
        Write-Fail 'Verification failed — expected scripts not found.'
        Write-Fail "Checked: $DestPath"
        exit 1
    }
    Write-Ok 'Verified — all scripts present.'
    return $gui
}

# ─────────────────────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────────────────────

Write-Banner

Write-Host '  Checking prerequisites...' -ForegroundColor Gray
Assert-Windows
Assert-PowerShell
Assert-Admin
Write-Host ''
Write-Rule
Write-Host ''

# Mode banner
if ($Persistent) {
    Write-Ok  "Mode         : Persistent — installation kept after session ends."
} else {
    Write-Warn "Mode         : Ephemeral — files in %TEMP%, removed when terminal closes."
    Write-Dim  "Use -Persistent to keep a permanent installation."
    Write-Host ''
}
Write-Info "Install path : $Path"
Write-Info "Branch       : $Branch"
if ($Force) { Write-Warn "Force mode   : Security confirmations are bypassed (-Force)." }
Write-Host ''

# Prompt before downloading
if (-not ($NoPrompts -or $Force)) {
    $ans = Read-Host '  Download Windows Debloated Canary? [Y/n]'
    if ($ans -and $ans -notmatch '^[Yy]') {
        Write-Info 'Cancelled.'
        exit 0
    }
    Write-Host ''
}

# Register ephemeral cleanup before download begins so any partial download is
# also cleaned up if the user closes the terminal mid-way.
if (-not $Persistent) {
    Register-EphemeralCleanup -CleanPath $Path
    Write-Info 'Auto-cleanup registered — files removed on terminal close.'
    Write-Host ''
}

# Set execution policy for this process only (reverts automatically on exit)
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
Write-Ok 'Execution policy set to Bypass for this session.'
Write-Host ''

# Download
if ($null -ne (Get-Command git -ErrorAction SilentlyContinue)) {
    Install-FromGit -DestPath $Path -Br $Branch
} else {
    Write-Info 'git not found — using ZIP download.'
    Install-FromZip -DestPath $Path -Br $Branch
}

$guiScript = Assert-Installed -DestPath $Path

# ─────────────────────────────────────────────────────────────────────────────
# Post-install summary
# ─────────────────────────────────────────────────────────────────────────────

Write-Host ''
Write-Rule
Write-Host ''
Write-Host '  [DONE]  Windows Debloated Canary is ready!' -ForegroundColor Green

if (-not $Persistent) {
    Write-Host ''
    Write-Host '  ⚠  EPHEMERAL — close this terminal and everything is removed.' -ForegroundColor Yellow
    Write-Dim  "To keep it permanently: re-run with -Persistent"
}

Write-Host ''
Write-Host '  Quick start:' -ForegroundColor White
Write-Host ''
Write-Info 'Launch the GUI (recommended):'
Write-Cmd  "& `"$guiScript`""
Write-Host ''
Write-Info 'Dry-run preview — full JSON plan, zero changes applied:'
Write-Cmd  "& `"$(Join-Path $Path 'Invoke-WinDeepDebloat.ps1')`" -RunDefaults -DryRunReport `"`$env:TEMP\wdc-preview.json`""
Write-Host ''
Write-Info 'Apply balanced defaults with a restore point (admin required):'
Write-Cmd  "& `"$(Join-Path $Path 'Invoke-WinDeepDebloat.ps1')`" -RunDefaults -RestorePoint"
Write-Host ''
Write-Info 'Install developer tools (Git, Node.js, VS Code, Cursor, Claude, ChatGPT, Codex …):'
Write-Cmd  "& `"$(Join-Path $Path 'Invoke-WinDeepDebloat.ps1')`" -InstallDevApps"
Write-Host ''
Write-Info 'List all feature maturity labels:'
Write-Cmd  "& `"$(Join-Path $Path 'Invoke-WinDeepDebloat.ps1')`" -ListStatus"
Write-Host ''
Write-Rule
Write-Host ''

# Launch GUI
if ($LaunchGui) {
    Write-Info 'Launching GUI...'
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$guiScript`""
} elseif (-not ($NoPrompts -or $Force)) {
    $launch = Read-Host '  Launch the GUI now? [Y/n]'
    if (-not $launch -or $launch -match '^[Yy]') {
        Write-Info 'Launching GUI...'
        Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$guiScript`""
    }
}

Write-Host ''
