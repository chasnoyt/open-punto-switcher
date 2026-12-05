<#
.SYNOPSIS
  Removes open-punto-switcher installed by install.ps1: the autostart shortcut, the running supervisor and script,
  the program files. The logs in %LOCALAPPDATA%\open-punto-switcher stay unless -RemoveLogs is given.
  Only files install.ps1 puts there are deleted; a folder is removed only when it is empty after that.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\open-punto-switcher\uninstall.ps1"
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\open-punto-switcher'),
    [switch]$KeepFiles,
    [switch]$RemoveLogs,
    [string]$StartupFolder = [Environment]::GetFolderPath('Startup')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\ahk.ps1')

$Name = 'open-punto-switcher'
$LogDir = Join-Path $env:LOCALAPPDATA $Name
$Files = 'open-punto-switcher.ahk', 'supervisor.ahk', 'uninstall.ps1', 'lib\switcher.ahk', 'lib\ahk.ps1', 'README.md',
    'LICENSE', 'version.txt'
$dst = [IO.Path]::GetFullPath($InstallDir).TrimEnd('\')
$main = Join-Path $dst 'open-punto-switcher.ahk'
$supervisor = Join-Path $dst 'supervisor.ahk'

# 1. Autostart
$shortcut = Join-Path $StartupFolder "$Name.lnk"
if (Test-Path -LiteralPath $shortcut) {
    Remove-Item -LiteralPath $shortcut -Force
    Write-Host "removed $shortcut"
}

# 2. The supervisor first (it would start the script again), found by its command line
$sup = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'AutoHotkey%'" |
    Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($supervisor, [StringComparison]::OrdinalIgnoreCase) -ge 0 })
foreach ($p in $sup) {
    Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
    Write-Host "stopped the supervisor (pid $($p.ProcessId))"
}

# 3. The script. A copy running with UI Access can be neither stopped nor sent a message from here: a new copy started
#    with the same interpreter closes it (#SingleInstance Force) and exits at once (--exit).
if (Test-Path -LiteralPath $main) {
    $ahk = Find-AutoHotkey
    if ($ahk) {
        $exe = if ($ahk.Uia) { $ahk.Uia } else { $ahk.Exe }
        $p = Start-Process -FilePath $exe -ArgumentList ('"' + $main + '" --exit') -PassThru
        $null = $p.Handle
        if ($p.WaitForExit(15000)) {
            Write-Host 'stopped the script'
        } else {
            Write-Host "WARNING: $exe --exit did not finish in 15 s" -ForegroundColor Yellow
        }
    } else {
        Write-Host 'WARNING: AutoHotkey not found; if the script still runs, exit it from its tray icon' -ForegroundColor Yellow
    }
}

# 4. Files
if (-not $KeepFiles -and (Test-Path -LiteralPath $dst)) {
    if ((Get-Location).Path.StartsWith($dst, [StringComparison]::OrdinalIgnoreCase)) { Set-Location -LiteralPath $env:TEMP }
    foreach ($f in $Files) {
        $path = Join-Path $dst $f
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
    foreach ($dir in @((Join-Path $dst 'lib'), $dst)) {
        if ((Test-Path -LiteralPath $dir) -and -not (Get-ChildItem -LiteralPath $dir -Force | Select-Object -First 1)) {
            Remove-Item -LiteralPath $dir -Force
        }
    }
    if (Test-Path -LiteralPath $dst) {
        Write-Host "left $dst : it holds files install.ps1 did not put there"
    } else {
        Write-Host "removed $dst"
    }
}

# 5. Logs
if ($RemoveLogs -and (Test-Path -LiteralPath $LogDir)) {
    foreach ($f in 'events.log', 'events.log.1', 'supervisor.log', 'supervisor.log.1') {
        $path = Join-Path $LogDir $f
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
    if (-not (Get-ChildItem -LiteralPath $LogDir -Force | Select-Object -First 1)) { Remove-Item -LiteralPath $LogDir -Force }
    Write-Host "removed the logs in $LogDir"
}
Write-Host 'open-punto-switcher is uninstalled.' -ForegroundColor Green
