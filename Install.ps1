#requires -version 5.1
<#
.SYNOPSIS
    One-line installer for Windows Debloated Canary.

.DESCRIPTION
    Downloads Windows Debloated Canary from GitHub, verifies prerequisites,
    and optionally launches the native WPF GUI.

    One-liner (run in an elevated PowerShell window):

        irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1 | iex

    Or with parameters:

        & ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -LaunchGui

.PARAMETER Path
    Where to install. Default: $env:USERPROFILE\WindowsDebloatedCanary

.PARAMETER Branch
    GitHub branch to download. Default: main

.PARAMETER LaunchGui
    Launch the GUI immediately after installation.

.PARAMETER NoPrompts
    Skip all interactive prompts and accept defaults.
#>
[CmdletBinding()]
param(
    [string]$Path       = "$env:USERPROFILE\WindowsDebloatedCanary",
    [string]$Branch     = 'main',
    [switch]$LaunchGui,
    [switch]$NoPrompts
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Force UTF-8 output so line-drawing characters render correctly
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

# ─────────────────────────────────────────────────────────────────────────────
# Output helpers
# ─────────────────────────────────────────────────────────────────────────────

function Write-Banner {
    Write-Host ''
    Write-Host '  ╔══════════════════════════════════════════════════════════════╗' -ForegroundColor Cyan
    Write-Host '  ║      Windows Debloated Canary  ·  Installer  v0.1.1          ║' -ForegroundColor Cyan
    Write-Host '  ║      Preview  ·  Test  ·  Apply — safely, reversibly         ║' -ForegroundColor Cyan
    Write-Host '  ╚══════════════════════════════════════════════════════════════╝' -ForegroundColor Cyan
    Write-Host ''
}

function Write-Step    { param([string]$Icon,[string]$Msg,[string]$Color='White') Write-Host "  $Icon  $Msg" -ForegroundColor $Color }
function Write-Ok      { param([string]$Msg) Write-Step '[OK]'   $Msg 'Green'  }
function Write-Info    { param([string]$Msg) Write-Step '[ > ]'  $Msg 'Cyan'   }
function Write-Warn    { param([string]$Msg) Write-Step '[!!!]'  $Msg 'Yellow' }
function Write-Fail    { param([string]$Msg) Write-Step '[ERR]'  $Msg 'Red'    }
function Write-Rule    { Write-Host '  ────────────────────────────────────────────────────────────────' -ForegroundColor DarkGray }
function Write-Cmd     { param([string]$Cmd) Write-Host "      $Cmd" -ForegroundColor Yellow }

# ─────────────────────────────────────────────────────────────────────────────
# Prerequisite checks
# ─────────────────────────────────────────────────────────────────────────────

function Assert-Windows {
    if ($env:OS -ne 'Windows_NT') {
        Write-Fail 'Windows Debloated Canary requires Windows 10 or Windows 11.'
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
    } else {
        Write-Warn 'Not running as administrator.'
        Write-Warn 'The GUI and dry-run preview work without elevation.'
        Write-Warn 'The "Apply elevated" button in the GUI will re-launch as admin when needed.'
    }
}

# ─────────────────────────────────────────────────────────────────────────────
# Download helpers
# ─────────────────────────────────────────────────────────────────────────────

function Install-FromZip {
    param([string]$DestPath, [string]$Br)

    $url     = "https://github.com/Mykola-08/windows-debloated-canary/archive/refs/heads/$Br.zip"
    $zip     = Join-Path $env:TEMP "wdc-$Br-$(Get-Random).zip"
    $tmp     = Join-Path $env:TEMP "wdc-extract-$(Get-Random)"

    Write-Info "Downloading branch '$Br' from GitHub..."
    try {
        [System.Net.ServicePointManager]::SecurityProtocol =
            [System.Net.SecurityProtocolType]::Tls12 -bor
            [System.Net.SecurityProtocolType]::Tls13
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'WindowsDebloatedCanary-Installer/1.0')
        $wc.DownloadFile($url, $zip)
    } catch {
        Write-Fail "Download failed: $_"
        Write-Warn 'Check your internet connection, or clone the repo manually:'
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

    if (Test-Path $DestPath) {
        Write-Warn "Removing previous installation at: $DestPath"
        Remove-Item -Path $DestPath -Recurse -Force
    }

    Move-Item -Path $extracted.FullName -Destination $DestPath -Force
    Remove-Item -Path $zip, $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Ok "Installed to: $DestPath"
}

function Install-FromGit {
    param([string]$DestPath, [string]$Br)

    $repoUrl = 'https://github.com/Mykola-08/windows-debloated-canary.git'
    Write-Info "Cloning repository (branch: $Br)..."

    if (Test-Path $DestPath) {
        Write-Warn "Removing previous installation at: $DestPath"
        Remove-Item -Path $DestPath -Recurse -Force
    }

    & git clone --depth 1 --branch $Br $repoUrl $DestPath 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Warn 'git clone failed — falling back to ZIP download.'
        Install-FromZip -DestPath $DestPath -Br $Br
    } else {
        Write-Ok "Cloned to: $DestPath"
    }
}

# ─────────────────────────────────────────────────────────────────────────────
# Verify
# ─────────────────────────────────────────────────────────────────────────────

function Assert-Installed {
    param([string]$DestPath)
    $gui    = Join-Path $DestPath 'Start-WindowsDebloatedCanary.ps1'
    $engine = Join-Path $DestPath 'Invoke-WinDeepDebloat.ps1'
    if (-not (Test-Path $gui) -or -not (Test-Path $engine)) {
        Write-Fail 'Installation verification failed — expected scripts not found.'
        Write-Fail "Path checked: $DestPath"
        exit 1
    }
    Write-Ok 'Installation verified — all scripts present.'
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
Write-Info "Install path : $Path"
Write-Info "Branch       : $Branch"
Write-Host ''

if (-not $NoPrompts) {
    $ans = Read-Host '  Install Windows Debloated Canary? [Y/n]'
    if ($ans -and $ans -notmatch '^[Yy]') {
        Write-Info 'Installation cancelled.'
        exit 0
    }
    Write-Host ''
}

# Download
$gitAvailable = $null -ne (Get-Command git -ErrorAction SilentlyContinue)
if ($gitAvailable) {
    Install-FromGit -DestPath $Path -Br $Branch
} else {
    Write-Info 'git not found — using ZIP download.'
    Install-FromZip -DestPath $Path -Br $Branch
}

$guiScript = Assert-Installed -DestPath $Path

# Set execution policy for this process scope (non-destructive, reverts when session ends)
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
Write-Ok 'Execution policy set to Bypass for this session.'

# ─────────────────────────────────────────────────────────────────────────────
# Post-install summary
# ─────────────────────────────────────────────────────────────────────────────

Write-Host ''
Write-Rule
Write-Host ''
Write-Host '  [DONE]  Windows Debloated Canary is installed!' -ForegroundColor Green
Write-Host ''
Write-Host '  Quick start:' -ForegroundColor White
Write-Host ''

Write-Info 'Launch the GUI (recommended starting point):'
Write-Cmd  "Set-ExecutionPolicy -Scope Process Bypass -Force"
Write-Cmd  "& `"$guiScript`""
Write-Host ''

Write-Info 'Dry-run preview — see what would change, nothing is applied:'
Write-Cmd  "& `"$(Join-Path $Path 'Invoke-WinDeepDebloat.ps1')`" -RunDefaults -DryRunReport `"`$env:TEMP\wdc-preview.json`""
Write-Host ''

Write-Info 'Apply balanced defaults with a restore point (requires admin):'
Write-Cmd  "& `"$(Join-Path $Path 'Invoke-WinDeepDebloat.ps1')`" -RunDefaults -RestorePoint"
Write-Host ''

Write-Info 'List feature maturity status:'
Write-Cmd  "& `"$(Join-Path $Path 'Invoke-WinDeepDebloat.ps1')`" -ListStatus"
Write-Host ''

Write-Rule
Write-Host ''

# Launch GUI
if ($LaunchGui) {
    Write-Info 'Launching GUI...'
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$guiScript`""
} elseif (-not $NoPrompts) {
    $launch = Read-Host '  Launch the GUI now? [Y/n]'
    if (-not $launch -or $launch -match '^[Yy]') {
        Write-Info 'Launching GUI...'
        Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$guiScript`""
    }
}

Write-Host ''
