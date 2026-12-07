<#
.SYNOPSIS
  Installs open-punto-switcher for the current user and starts it.

.DESCRIPTION
  1. Finds AutoHotkey v2; installs it with winget when it is missing (asks first, needs administrator rights once:
     only an administrator install gets AutoHotkey64_UIA.exe, which lets the script work in elevated windows).
  2. Runs the tests (they also check that a Latin keyboard layout, such as English, and a non-Latin one, such as Russian, Ukrainian, Greek or Hebrew, are installed).
  3. Copies the program to %LOCALAPPDATA%\Programs\open-punto-switcher.
  4. Autostart: a shortcut to supervisor.ahk in the user's Startup folder (no administrator rights, no services).
  5. Starts the supervisor and waits for the script to report its start in its log.
  Run it again after an update (git pull): it replaces the files and restarts the running copy.

.PARAMETER Autostart
  Startup (default): shortcut in the Startup folder. None: no shortcut (an existing one is removed); keep it running
  some other way, for example your own task scheduler entry that runs supervisor.ahk.

.PARAMETER InstallAutoHotkey
  Install AutoHotkey v2 with winget without asking when it is missing.

.PARAMETER NoStart
  Do not start the program now.

.PARAMETER StartupFolder
  Where the autostart shortcut goes (tests); default: the current user's Startup folder.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\install.ps1
#>
[CmdletBinding()]
param(
    [ValidateSet('Startup', 'None')][string]$Autostart = 'Startup',
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\open-punto-switcher'),
    [switch]$InstallAutoHotkey,
    [switch]$NoStart,
    [string]$StartupFolder = [Environment]::GetFolderPath('Startup')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\ahk.ps1')

$Name = 'open-punto-switcher'
$LogDir = Join-Path $env:LOCALAPPDATA $Name
$Shortcut = Join-Path $StartupFolder "$Name.lnk"
$Files = 'open-punto-switcher.ahk', 'supervisor.ahk', 'uninstall.ps1', 'lib\switcher.ahk', 'lib\ahk.ps1', 'README.md', 'LICENSE'

function Write-Step([string]$Text) { Write-Host "== $Text" -ForegroundColor Cyan }
function Write-Note([string]$Text) { Write-Host "   $Text" }
function Write-Warn([string]$Text) { Write-Host "   WARNING: $Text" -ForegroundColor Yellow }
function Stop-Install([string]$Text) {
    Write-Host "   FAILED: $Text" -ForegroundColor Red
    exit 1
}

function Get-SourceVersion {
    $ErrorActionPreference = 'Continue'
    if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.git'))) {
        # a downloaded archive: the newest version in CHANGELOG.md
        $log = Join-Path $PSScriptRoot 'CHANGELOG.md'
        if (Test-Path -LiteralPath $log) {
            $h = @(Select-String -LiteralPath $log -Pattern '^## +([0-9][^ ]*)' | Select-Object -First 1)
            if ($h) { return $h[0].Matches[0].Groups[1].Value + ' (archive)' }
        }
        return 'unknown (not a git checkout)'
    }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return 'unknown (git not found)' }
    $v = & git -C $PSScriptRoot describe --always --dirty --tags 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $v) { return 'unknown' }
    return "$v"
}

# The newest "start:" (or "no ... layout pair") line of the script's log written at or after $Since.
function Wait-ScriptStart([datetime]$Since, [int]$TimeoutSec) {
    $log = Join-Path $LogDir 'events.log'
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if (Test-Path -LiteralPath $log) {
            foreach ($line in @(Get-Content -LiteralPath $log -Tail 40 -Encoding UTF8)) {
                if ($line.Length -lt 20) { continue }
                $t = [datetime]::MinValue
                if (-not [datetime]::TryParseExact($line.Substring(0, 19), 'yyyy-MM-dd HH:mm:ss',
                        [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$t)) { continue }
                if ($t -lt $Since) { continue }
                $msg = $line.Substring(20)
                if ($msg -like 'start:*' -or $msg -like 'no English*' -or $msg -like 'no Latin*') { return $msg }
            }
        }
        Start-Sleep -Milliseconds 500
    }
    return $null
}

# 1. AutoHotkey v2
Write-Step 'AutoHotkey v2'
$ahk = Find-AutoHotkey
if (-not $ahk) {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) {
        Stop-Install 'AutoHotkey v2 is not installed and winget is not available. Install AutoHotkey v2 from https://www.autohotkey.com (run the setup as administrator, default folder), then run this script again.'
    }
    if (-not $InstallAutoHotkey) {
        $answer = Read-Host '   AutoHotkey v2 is not installed. Install it now with winget? Windows asks for administrator rights once. [Y/n]'
        if ($answer -and $answer -notmatch '^(y|yes|d|da)$') { Stop-Install 'AutoHotkey v2 is required.' }
    }
    Write-Note 'winget install AutoHotkey.AutoHotkey (as administrator)...'
    $wingetArgs = 'install --id AutoHotkey.AutoHotkey --exact --silent --accept-package-agreements --accept-source-agreements'
    try {
        $p = Start-Process -FilePath $winget.Source -ArgumentList $wingetArgs -Verb RunAs -Wait -PassThru
        Write-Note "winget exit code $($p.ExitCode)"
    } catch {
        Stop-Install "winget was not started ($($_.Exception.Message)). Without administrator rights: install AutoHotkey v2 from https://www.autohotkey.com yourself, then run this script again."
    }
    $ahk = Find-AutoHotkey
    if (-not $ahk) { Stop-Install 'AutoHotkey v2 still not found after winget. Install it from https://www.autohotkey.com and run this script again.' }
}
Write-Note "$($ahk.Exe) (version $($ahk.Version))"
if ($ahk.Uia) {
    Write-Note 'UI Access: yes (works in windows run as administrator too)'
} else {
    Write-Warn 'AutoHotkey64_UIA.exe not found: windows run as administrator will not be handled. To fix, reinstall AutoHotkey v2 as administrator into Program Files.'
}

# 2. Tests
Write-Step 'Tests'
$r = Invoke-AhkTests -Exe $ahk.Exe -Root $PSScriptRoot
if ($r.Fails -ne 0) {
    $r.Lines | Where-Object { $_ -like 'FAIL*' } | ForEach-Object { Write-Note $_ }
    $r.Errors | ForEach-Object { Write-Note $_ }
    if ($r.Lines | Where-Object { $_ -like 'FAIL*Latin + non-Latin layouts installed*' }) {
        Stop-Install 'two keyboard layouts are needed: a Latin one (English) and a non-Latin one (Russian, Ukrainian, Greek, Hebrew, Arabic, Georgian...). Settings > Time & Language > Language & region > add the languages (each brings its keyboard), then run this script again.'
    }
    Stop-Install "tests failed ($($r.Fails)); nothing was installed."
}
Write-Note "passed: $(@($r.Lines | Where-Object { $_ -like 'ok *' }).Count) checks"

# 3. Punto Switcher reacts to Pause as well
$punto = Get-Process -Name punto -ErrorAction SilentlyContinue
if ($punto) {
    Write-Warn 'Punto Switcher is running: both programs react to Pause. Exit Punto Switcher and turn off its autostart (its settings, or Task Manager > Startup apps).'
}

# 4. Files
Write-Step "Files -> $InstallDir"
$src = (Resolve-Path -LiteralPath $PSScriptRoot).Path.TrimEnd('\')
$dst = [IO.Path]::GetFullPath($InstallDir).TrimEnd('\')
if ($src -ieq $dst) {
    Write-Note 'running from the install folder: files left as they are'
} else {
    foreach ($f in $Files) {
        $to = Join-Path $dst $f
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $to) | Out-Null
        Copy-Item -LiteralPath (Join-Path $src $f) -Destination $to -Force
    }
    Set-Content -LiteralPath (Join-Path $dst 'version.txt') -Value (Get-SourceVersion) -Encoding ASCII
    Write-Note "$($Files.Count) files, version $(Get-Content -LiteralPath (Join-Path $dst 'version.txt'))"
}
$supervisor = Join-Path $dst 'supervisor.ahk'

# 5. Autostart
Write-Step "Autostart: $Autostart"
if ($Autostart -eq 'Startup') {
    New-Item -ItemType Directory -Force -Path $StartupFolder | Out-Null
    $sh = New-Object -ComObject WScript.Shell
    $lnk = $sh.CreateShortcut($Shortcut)
    $lnk.TargetPath = $ahk.Exe
    $lnk.Arguments = '"' + $supervisor + '"'
    $lnk.WorkingDirectory = $dst
    $lnk.Description = 'open-punto-switcher: Pause fixes text typed in the wrong keyboard layout'
    $lnk.Save()
    Write-Note $Shortcut
} elseif (Test-Path -LiteralPath $Shortcut) {
    Remove-Item -LiteralPath $Shortcut -Force
    Write-Note "removed $Shortcut"
} else {
    Write-Note 'no shortcut'
}

# 6. Start (a new supervisor replaces the running one, and the script it starts replaces the running script)
if ($NoStart) {
    Write-Step 'Not started (-NoStart)'
    exit 0
}
Write-Step 'Start'
$since = (Get-Date).AddSeconds(-1)
Start-Process -FilePath $ahk.Exe -ArgumentList ('"' + $supervisor + '"') -WorkingDirectory $dst
$started = Wait-ScriptStart -Since $since -TimeoutSec 20
if (-not $started) {
    Stop-Install "no start line in $LogDir\events.log within 20 s; see $LogDir\supervisor.log"
}
if ($started -like 'no English*' -or $started -like 'no Latin*') {
    Stop-Install 'the script found no Latin + non-Latin layout pair'
}
Write-Note "running ($started)"
Write-Host ''
Write-Host 'Done. Type a word in the wrong layout and press Pause. Pause again turns it back.' -ForegroundColor Green
Write-Host "Logs (events only, never the text): $LogDir"
Write-Host "Uninstall: powershell -ExecutionPolicy Bypass -File `"$dst\uninstall.ps1`""
