# AGENTS.md

Notes for coding agents and contributors working on open-punto-switcher.

## What it is

An open source Punto Switcher alternative for Windows 10/11, written in AutoHotkey v2. Pause retypes the last word
(or the selection) typed in the wrong keyboard layout and switches the layout: a Latin layout (English first) <-> any
non-Latin layout installed (Russian, Ukrainian, Greek, Hebrew, Arabic, Georgian, Hindi...). No auto-switching, no
network, nothing typed is written to disk.

## Layout

- `open-punto-switcher.ahk`: entry point (hotkey, log, restart under UI Access).
- `lib/switcher.ahk`: layout tables built from the installed layouts (`ToUnicodeEx`), keystroke buffer, conversion,
  clipboard paste with delayed rendering, terminal handling (UI Automation).
- `supervisor.ahk`: keeps the script running, acts on its exit code (0 closed on purpose, 2 no Latin + non-Latin
  layout pair).
- `install.ps1`, `uninstall.ps1`, `lib/ahk.ps1`: install for the current user, no administrator rights.
- `get.ps1`: one-command install (`irm ... | iex`): downloads the main archive, runs `install.ps1` from it.
- `install.cmd`: the same for a double click, keeps the window open.
- `.github/workflows/install.yml`: fresh install on clean windows-2022 and windows-2025 runners.
- `tests/`: `test.ahk` (logic, `layouts`, `uia`, `live` modes), `test-target.ahk`, `run-tests.ps1`.

## Commands

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1            # logic: tables and buffer
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode layouts # loads 15 layouts for a moment, checks each
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode live # types into a test window of its own
powershell -ExecutionPolicy Bypass -File .\install.ps1                    # runs the tests, installs, restarts
```

Before `-Mode live`, close the running copy with the interpreter it runs under (UI Access):
`AutoHotkey64_UIA.exe open-punto-switcher.ahk --exit`; plain `AutoHotkey64.exe` cannot close it.

## Rules

- Privacy is the product: never log or persist typed or selected text. The log holds events only (lengths,
  direction, window class, process name). No network calls.
- `.ps1` files stay ASCII (Windows PowerShell 5.1 reads them without a BOM).
- Code comments and log messages in English; README.md is English, README.ru.md is the same text in Russian: change both together.
- A behaviour change needs a test in `tests/test.ahk` (the live mode covers caret, selection and layout switching).
- Keep it small: one hotkey, one Latin layout plus the non-Latin ones installed, no settings UI.
