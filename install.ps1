#Requires -Version 5.1
<#
  vlc-dark-fusion - installer
  Flips VLC's native dark palette on and forces the Fusion Qt style so the
  menu bar / list headers actually go dark too. No skins, no binary patching,
  no GUI code touched - two settings, both reversible with uninstall.ps1.
#>

[CmdletBinding()]
param(
    [switch]$RestartExplorerNow
)

$ErrorActionPreference = 'Stop'

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Warn2($msg) { Write-Host "!!  $msg" -ForegroundColor Yellow }
function Write-Ok($msg)   { Write-Host "OK  $msg" -ForegroundColor Green }

# 1. Find VLC and check version -----------------------------------------
$candidatePaths = @(
    "$env:ProgramFiles\VideoLAN\VLC\vlc.exe",
    "${env:ProgramFiles(x86)}\VideoLAN\VLC\vlc.exe"
)
$vlcExe = $candidatePaths | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $vlcExe) {
    Write-Warn2 "Couldn't find vlc.exe in the usual install locations."
    Write-Warn2 "Checked: $($candidatePaths -join ', ')"
    Write-Warn2 "If VLC is installed somewhere else, edit `$candidatePaths at the top of this script and rerun."
    exit 1
}

$version = (Get-Item $vlcExe).VersionInfo.FileVersion
Write-Step "Found VLC $version at $vlcExe"

$parsedVersion = $null
if (-not [Version]::TryParse(($version -replace '[^\d.].*$',''), [ref]$parsedVersion)) {
    Write-Warn2 "Couldn't parse VLC version string '$version' - continuing anyway, but the dark-palette option needs VLC 3.0.22+."
} elseif ($parsedVersion -lt [Version]'3.0.22') {
    Write-Warn2 "VLC $version is older than 3.0.22 - this build predates the native 'Enable Dark Mode' option (qt-dark-palette)."
    Write-Warn2 "Update VLC first: https://www.videolan.org/vlc/"
    exit 1
}

# 2. Make sure VLC is closed (editing vlcrc while it's running gets overwritten) --
$running = Get-Process -Name vlc -ErrorAction SilentlyContinue
if ($running) {
    Write-Warn2 "VLC is currently running - it rewrites vlcrc on exit, which would silently undo this."
    $answer = Read-Host "Close VLC now and continue? [Y/n]"
    if ($answer -match '^(n|no)$') {
        Write-Host "Aborted. Close VLC and rerun this script."
        exit 1
    }
    $running | Stop-Process -Force
    Start-Sleep -Milliseconds 500
}

# 3. Back up and edit vlcrc ------------------------------------------------
$vlcrcPath = Join-Path $env:APPDATA 'vlc\vlcrc'

if (-not (Test-Path $vlcrcPath)) {
    Write-Warn2 "$vlcrcPath doesn't exist yet - VLC creates it on first launch."
    Write-Warn2 "Launch VLC once, close it, then rerun this script."
    exit 1
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupPath = "$vlcrcPath.backup-$timestamp"
Copy-Item $vlcrcPath $backupPath
Write-Ok "Backed up vlcrc to $backupPath"

$content = Get-Content $vlcrcPath -Raw

if ($content -match '(?m)^qt-dark-palette=') {
    $content = $content -replace '(?m)^qt-dark-palette=.*$', 'qt-dark-palette=1'
    Write-Ok "Updated existing qt-dark-palette setting to 1"
} elseif ($content -match '(?m)^#qt-dark-palette=') {
    $content = $content -replace '(?m)^#qt-dark-palette=.*$', 'qt-dark-palette=1'
    Write-Ok "Enabled commented-out qt-dark-palette setting"
} elseif ($content -match '\[qt\]') {
    # Insert right after the [qt] section header
    $content = $content -replace '(\[qt\][^\r\n]*\r?\n)', "`$1`n# Applies a dark theme to the style. (boolean)`nqt-dark-palette=1`n"
    Write-Ok "Added qt-dark-palette=1 to the [qt] section"
} else {
    # No [qt] section at all (unusual, but handle it) - append one
    $content += "`n[qt] # Qt interface`n`n# Applies a dark theme to the style. (boolean)`nqt-dark-palette=1`n"
    Write-Ok "Appended a new [qt] section with qt-dark-palette=1"
}

Set-Content -Path $vlcrcPath -Value $content -NoNewline
Write-Ok "vlcrc updated"

# 4. Force the Fusion Qt style (user-level env var, no admin) --------------
$existing = [Environment]::GetEnvironmentVariable('QT_STYLE_OVERRIDE', 'User')
if ($existing -and $existing -ne 'Fusion') {
    Write-Warn2 "QT_STYLE_OVERRIDE is already set to '$existing' for your user account."
    Write-Warn2 "Overwriting it with 'Fusion' - this affects every Qt app you run, not just VLC (VLC has no way to scope this to itself)."
    $answer = Read-Host "Continue and overwrite it? [y/N]"
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host "Left QT_STYLE_OVERRIDE untouched. VLC's dark palette is on, but the menu bar / headers may still render light."
        exit 0
    }
}
[Environment]::SetEnvironmentVariable('QT_STYLE_OVERRIDE', 'Fusion', 'User')
Write-Ok "Set QT_STYLE_OVERRIDE=Fusion (user environment variable)"

# 5. Apply immediately (optional) ------------------------------------------
Write-Host ""
Write-Step "Done. New env vars only reach processes launched fresh after this point."
Write-Host "    Log off/on, OR restart Explorer now (brief taskbar/desktop flicker, nothing closes)."

if (-not $RestartExplorerNow) {
    $answer = Read-Host "Restart Explorer now so it applies immediately? [y/N]"
}
if ($RestartExplorerNow -or $answer -match '^(y|yes)$') {
    Stop-Process -Name explorer -Force
    Start-Sleep -Seconds 1
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) {
        Start-Process explorer.exe
    }
    Write-Ok "Explorer restarted - launch VLC and it'll be dark."
} else {
    Write-Host "Skipped. It'll apply next time you log in."
}

Write-Host ""
Write-Ok "Install complete. To undo everything: .\uninstall.ps1"
