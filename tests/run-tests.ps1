<#
.SYNOPSIS
  Runs the tests of open-punto-switcher; exit code 0 when every check passes.

.PARAMETER Mode
  logic (default): conversion tables and buffer logic; needs a Latin and a non-Latin layout installed
        (Russian samples run when Russian is one of them).
  layouts: loads Ukrainian, Belarusian, Bulgarian, Serbian, Kazakh, Greek, Hebrew, Arabic, Persian, Georgian (two),
        Armenian, Thai, Hindi and Russian layouts for a moment, checks the tables of each, then puts the layout list
        back.
  uia: reads the selection of every Windows Terminal window through UI Automation (lengths only).
  live: types into a test window of its own: click it when it appears and keep hands off the keyboard for about
        5 seconds. Exit the running open-punto-switcher first (its tray icon): both would react to Pause.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1
#>
[CmdletBinding()]
param([ValidateSet('logic', 'layouts', 'uia', 'live')][string]$Mode = 'logic')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'lib\ahk.ps1')

$ahk = Find-AutoHotkey
if (-not $ahk) {
    Write-Host 'AutoHotkey v2 not found: run install.ps1, or install AutoHotkey v2 from https://www.autohotkey.com' -ForegroundColor Red
    exit 1
}
$testMode = if ($Mode -eq 'logic') { '' } else { $Mode }
$timeout = if ($Mode -eq 'live') { 120 } else { 60 }
$r = Invoke-AhkTests -Exe $ahk.Exe -Root $root -Mode $testMode -TimeoutSec $timeout
$r.Lines | ForEach-Object { Write-Host $_ }
$r.Errors | ForEach-Object { Write-Host $_ -ForegroundColor Red }
if ($r.Fails -eq 0) { exit 0 }
exit 1
