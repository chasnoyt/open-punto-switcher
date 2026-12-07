@echo off
rem Double-click to install open-punto-switcher: runs install.ps1 and keeps this window open to show the result.
rem Parameters are passed on, for example: install.cmd -Autostart None
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
echo.
pause
