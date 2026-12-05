# Shared by install.ps1, uninstall.ps1 and tests\run-tests.ps1. Windows PowerShell 5.1 and PowerShell 7; ASCII only.

function ConvertTo-LooseVersion([string]$Text) {
    $v = $null
    if ([version]::TryParse(($Text -replace '[^0-9.].*$', ''), [ref]$v)) { return $v }
    return [version]'0.0'
}

# AutoHotkey v2 as its setup installs it: the folder from the registry (machine, then user), then v2\AutoHotkey64.exe
# or the newest v2.x folder. AutoHotkey64_UIA.exe next to it exists only after an administrator install to a trusted
# folder such as Program Files (the setup makes and signs it then); without it there is no UI Access.
function Find-AutoHotkey {
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($key in 'HKLM:\SOFTWARE\AutoHotkey', 'HKCU:\Software\AutoHotkey') {
        $dir = $null
        try { $dir = (Get-ItemProperty -LiteralPath $key -ErrorAction Stop).InstallDir } catch { }
        if ($dir) { $roots.Add($dir) }
    }
    $roots.Add((Join-Path $env:ProgramFiles 'AutoHotkey'))
    $roots.Add((Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey'))
    foreach ($root in ($roots | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $candidates = @(Join-Path $root 'v2\AutoHotkey64.exe')
        $candidates += @(Get-ChildItem -LiteralPath $root -Directory -Filter 'v2.*' -ErrorAction SilentlyContinue |
            Sort-Object { ConvertTo-LooseVersion $_.Name.Substring(1) } -Descending |
            ForEach-Object { Join-Path $_.FullName 'AutoHotkey64.exe' })
        foreach ($exe in $candidates) {
            if (-not (Test-Path -LiteralPath $exe)) { continue }
            $ver = (Get-Item -LiteralPath $exe).VersionInfo.FileVersion
            if ($ver -notlike '2.*') { continue }
            $uia = $exe -replace '\.exe$', '_UIA.exe'
            if (-not (Test-Path -LiteralPath $uia)) { $uia = $null }
            return [pscustomobject]@{ Exe = $exe; Uia = $uia; Version = $ver }
        }
    }
    return $null
}

# Runs tests\test.ahk and returns its result lines and the number of failed checks (-1: no result, see Errors).
# Mode: '' (logic tests), 'uia' or 'live' (see tests\test.ahk).
function Invoke-AhkTests([string]$Exe, [string]$Root, [string]$Mode = '', [int]$TimeoutSec = 60) {
    $tmp = [IO.Path]::GetTempPath()
    $id = [guid]::NewGuid().ToString('N')
    $out = Join-Path $tmp "open-punto-switcher-test-$id.txt"
    $err = Join-Path $tmp "open-punto-switcher-test-$id.err"
    $argLine = '/ErrorStdOut "' + (Join-Path $Root 'tests\test.ahk') + '" "' + $out + '"'
    if ($Mode) { $argLine += ' ' + $Mode }
    $p = Start-Process -FilePath $Exe -ArgumentList $argLine -PassThru -RedirectStandardError $err
    $null = $p.Handle
    $timedOut = -not $p.WaitForExit($TimeoutSec * 1000)
    if ($timedOut) { try { $p.Kill() } catch { } }
    $lines = @()
    if (Test-Path -LiteralPath $out) {
        $lines = @(Get-Content -LiteralPath $out -Encoding UTF8)
        Remove-Item -LiteralPath $out -Force
    }
    $errors = @()
    if (Test-Path -LiteralPath $err) {
        $errors = @(Get-Content -LiteralPath $err -Encoding UTF8)
        Remove-Item -LiteralPath $err -Force
    }
    if ($timedOut) { $errors += "the test did not finish in $TimeoutSec s" }
    $last = @($lines | Where-Object { $_ -like 'fails=*' }) | Select-Object -Last 1
    $fails = -1
    if ($last) { $fails = [int]$last.Substring(6) }
    return [pscustomobject]@{ Fails = $fails; Lines = $lines; Errors = $errors }
}
