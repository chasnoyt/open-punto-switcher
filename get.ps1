# One-command install of open-punto-switcher: downloads the latest code from GitHub into a temporary folder, runs
# install.ps1 from it (tests, copy to %LOCALAPPDATA%\Programs, autostart, start) and removes the temporary folder.
#   powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/chasnoyt/open-punto-switcher/main/get.ps1 | iex"
# Run the same line again to update. OPEN_PUNTO_SWITCHER_ZIP: another archive (URL or local path) instead of main.
# ASCII only (Windows PowerShell 5.1).
& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'  # Windows PowerShell 5.1 downloads many times slower with the progress bar
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $url = 'https://github.com/chasnoyt/open-punto-switcher/archive/refs/heads/main.zip'
    if ($env:OPEN_PUNTO_SWITCHER_ZIP) { $url = $env:OPEN_PUNTO_SWITCHER_ZIP }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('open-punto-switcher-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zip = Join-Path $tmp 'source.zip'
        Write-Host "== Download $url" -ForegroundColor Cyan
        if ($url -match '^https?://') {
            Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
        } else {
            Copy-Item -LiteralPath $url -Destination $zip
        }
        Expand-Archive -LiteralPath $zip -DestinationPath $tmp
        $src = Get-ChildItem -LiteralPath $tmp -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'install.ps1') } |
            Select-Object -First 1
        if (-not $src) { throw 'install.ps1 not found in the downloaded archive' }
        # a separate process: install.ps1 ends with exit, which would close the window of whoever ran this line
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $src.FullName 'install.ps1')
        if ($LASTEXITCODE -ne 0) { Write-Host "install.ps1 exit code $LASTEXITCODE" -ForegroundColor Red }
    } catch {
        Write-Host "FAILED: $($_.Exception.Message)" -ForegroundColor Red
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
