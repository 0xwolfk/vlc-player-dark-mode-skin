#Requires -Version 5.1
<#
  vlc-dark-fusion - uninstaller / killswitch
  Reverses everything install.ps1 did: restores vlcrc from the backup it made
  (or strips the setting if no backup exists) and removes the QT_STYLE_OVERRIDE
  env var. Safe to run even if install.ps1 was never run.
#>

[CmdletBinding()]
param(
    [switch]$RestartExplorerNow
)

$ErrorActionPreference = 'Stop'

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Warn2($msg) { Write-Host "!!  $msg" -ForegroundColor Yellow }
function Write-Ok($msg)   { Write-Host "OK  $msg" -ForegroundColor Green }

# 1. Close VLC if running (same reason as install: it rewrites vlcrc on exit) --
$running = Get-Process -Name vlc -ErrorAction SilentlyContinue
if ($running) {
    Write-Warn2 "VLC is running - closing it so vlcrc changes stick."
    $running | Stop-Process -Force
    Start-Sleep -Milliseconds 500
}

# 2. Restore vlcrc -----------------------------------------------------------
$vlcrcPath = Join-Path $env:APPDATA 'vlc\vlcrc'
$vlcDir = Join-Path $env:APPDATA 'vlc'

$latestBackup = Get-ChildItem -Path $vlcDir -Filter 'vlcrc.backup-*' -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending | Select-Object -First 1

if ($latestBackup) {
    Copy-Item $latestBackup.FullName $vlcrcPath -Force
    Write-Ok "Restored vlcrc from $($latestBackup.Name)"
} elseif (Test-Path $vlcrcPath) {
    $content = Get-Content $vlcrcPath -Raw
    if ($content -match '(?m)^qt-dark-palette=1\s*\r?\n?') {
        $content = $content -replace '(?m)^qt-dark-palette=1\s*\r?\n?', ''
        Set-Content -Path $vlcrcPath -Value $content -NoNewline
        Write-Ok "Removed qt-dark-palette=1 from vlcrc (no backup file was found to restore instead)"
    } else {
        Write-Host "No qt-dark-palette setting found in vlcrc - nothing to undo there."
    }
} else {
    Write-Host "No vlcrc found - nothing to restore."
}

# 3. Remove the env var --------------------------------------------------
$existing = [Environment]::GetEnvironmentVariable('QT_STYLE_OVERRIDE', 'User')
if ($existing) {
    [Environment]::SetEnvironmentVariable('QT_STYLE_OVERRIDE', $null, 'User')
    Write-Ok "Removed QT_STYLE_OVERRIDE user environment variable (was '$existing')"
} else {
    Write-Host "QT_STYLE_OVERRIDE wasn't set - nothing to remove."
}

# 4. Apply immediately (optional) -----------------------------------------
if (-not $RestartExplorerNow) {
    $answer = Read-Host "Restart Explorer now so it applies immediately? [y/N]"
}
if ($RestartExplorerNow -or $answer -match '^(y|yes)$') {
    Stop-Process -Name explorer -Force
    Start-Sleep -Seconds 1
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) {
        Start-Process explorer.exe
    }
    Write-Ok "Explorer restarted."
} else {
    Write-Host "Skipped. It'll apply next time you log in."
}

Write-Host ""
Write-Ok "Uninstall complete. VLC is back to stock light theme."
