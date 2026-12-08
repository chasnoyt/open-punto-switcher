# open-punto-switcher

**English** · [Русский](README.ru.md)

**Open source Punto Switcher alternative for Windows: a wrong keyboard layout fixer.** Typed `ghbdtn` instead of
`привет`, or `руддщ` instead of `hello`? Press **Pause**: the text is retyped in the right layout and the keyboard
layout is switched. English (or another Latin layout) paired with any non-Latin layout: Russian, Ukrainian,
Belarusian, Greek, Hebrew, Arabic, Georgian and others. No auto-switching, no network access, nothing typed is written
to disk. Works in browsers, messengers, editors and terminals (Windows Terminal).

![A line typed in the English layout is selected with Shift+Home and turns into Russian text on Pause](docs/demo.gif)

[![install](https://github.com/chasnoyt/open-punto-switcher/actions/workflows/install.yml/badge.svg)](https://github.com/chasnoyt/open-punto-switcher/actions/workflows/install.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Windows 10/11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6)
![AutoHotkey v2](https://img.shields.io/badge/AutoHotkey-v2-334455)

[Install](#install) · [FAQ](#faq)

## Why open-punto-switcher

Typed half a sentence in the English layout instead of Russian, Ukrainian or Greek (or the other way round)? Press
Pause: the text is retyped in the right layout, the caret is left at its end and the layout is switched, so you can
keep typing.

- **Native.** Conversion tables are built from the layouts installed in Windows itself (`ToUnicodeEx` for every key),
  so any installed layout converts correctly: Russian, Ukrainian, Belarusian, Bulgarian, Serbian, Kazakh, Greek,
  Hebrew, Arabic, Persian, Georgian, Armenian, Hindi, Thai. The layout is switched with the standard Windows message;
  pasting goes through the system clipboard, marked so that Windows clipboard history does not keep it. Works in
  elevated windows (UI Access) and in terminals.
- **Lightweight and fast.** About 840 lines of code, about 3.5 MB of memory. The fix happens in place, with no network
  and no background processing of everything typed: only when Pause is pressed.
- **Open.** MIT license; the whole code can be read in an evening. Tests, including a live run in a test window, are
  in `tests\`.
- **Private.** No network access. Typed text is never written to disk; the log holds events only (length, direction,
  process name). Memory holds only recent typing (300 characters; in a terminal up to 4000 since the last Enter).
  Nothing changes on its own: no auto-switching and no false triggers.

## What it does

- **Pause right after typing** replaces the last word in place (`ghbdtn` → `привет`) and switches the layout. Pause
  again turns everything back.
- **Pause after the caret moved** (mouse, arrows) fixes the selected text. The program copies the selection, pastes
  the fixed text, leaves the caret at its end and switches the layout. Pause again right after that turns the text
  back (for a single line). The previous clipboard content is restored, and the fixed text is marked so that Windows
  clipboard history does not keep it.
- **Terminals** (Windows Terminal, Windows console, mintty, PuTTY, ConEmu):
  - the terminal's own selection is fixed in place when it is the end of the text just typed;
  - a mouse selection in the claude-code prompt in full-screen mode is replaced in place when all of the selected text
    was typed in this window since the last Enter (experimental: it relies on claude-code's behaviour, where Delete
    removes the selection in the prompt);
  - otherwise the fixed text goes to the clipboard, a tooltip appears next to the cursor, and the layout switches to
    the language of the fixed text.
- **Layouts.** One Latin layout (English, if installed) and every non-Latin layout installed. Text typed in a
  non-Latin layout converts to the Latin one. Latin text converts to the non-Latin layout you typed in last: with
  English, Russian and Ukrainian, a word goes to whichever of the two you are using. For a selection the layout is
  guessed by its letters: `привіт` is Ukrainian, `съешь` is Russian; letters they share go by the window's layout.

## Install

Requires Windows 10/11 x64 and two keyboard layouts: a Latin one (English) and a non-Latin one (Russian, Ukrainian,
Greek...). The installer sets up AutoHotkey v2 itself.

**One command.** Press Win+R, type `powershell` and paste:

```powershell
powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/chasnoyt/open-punto-switcher/main/get.ps1 | iex"
```

[`get.ps1`](get.ps1) downloads the archive from GitHub to a temporary folder, runs `install.ps1` from it and removes
the temporary folder. The same line updates the program.

**Without a command line.** Download the [ZIP](https://github.com/chasnoyt/open-punto-switcher/archive/refs/heads/main.zip),
unpack it and double-click `install.cmd`. If Windows asks about a file from the internet, choose "Run".

**With git:**

```powershell
git clone https://github.com/chasnoyt/open-punto-switcher
cd open-punto-switcher
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

What `install.ps1` does:

1. Looks for AutoHotkey v2. If it is missing, offers to install it through `winget` and asks for administrator rights
   once. Only an installation as administrator into Program Files provides `AutoHotkey64_UIA.exe` (UI Access); without
   it the program cannot reach windows run as administrator.
2. Runs the tests, which also check that a Latin and a non-Latin layout are installed.
3. Copies the program to `%LOCALAPPDATA%\Programs\open-punto-switcher`.
4. Puts a shortcut to the supervisor into the current user's Startup folder. No service and no administrator rights
   are needed for that.
5. Starts the program and waits for its start line in the log.

Parameters: `-Autostart None` (no shortcut), `-InstallAutoHotkey` (install AutoHotkey without asking), `-NoStart`,
`-InstallDir <folder>`.

If Punto Switcher is running, exit it and turn off its autostart: both programs react to Pause.

## How it keeps running

`supervisor.ahk` is a small "daemon". The Startup shortcut runs it, it runs `open-punto-switcher.ahk` and acts on its
exit code:

| Exit code | Meaning | What the supervisor does |
|---|---|---|
| 0 | closed on purpose: Exit in the tray menu, `uninstall.ps1`, or replaced by a new copy | exits too; the program stays off until the next Windows sign-in |
| 2 | no Latin + non-Latin layout pair | tries again every minute: a layout can be added later |
| other | a crash | restarts after 1, 2, 4 ... 60 s; after 10 minutes of normal running the delay starts over |

To stop it until the next sign-in, use Exit in the tray icon menu. To remove it, run `uninstall.ps1`. If you prefer
your own scheduler, install with `-Autostart None` and run
`AutoHotkey64.exe "%LOCALAPPDATA%\Programs\open-punto-switcher\supervisor.ahk"` any way you like.

## Update and uninstall

Update: the same `get.ps1` line (or `git pull` and `install.ps1` again). The files are replaced and the running copy
restarts.

Uninstall:

```powershell
powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\open-punto-switcher\uninstall.ps1"
```

The script removes the shortcut, stops the supervisor and the program, and deletes only the files the installer put
there. Logs stay; add `-RemoveLogs` to delete them too.

## Logs and privacy

Logs are in `%LOCALAPPDATA%\open-punto-switcher`:

- `events.log`: program events: lengths, direction (`ru-RU->en-US`), window class and process name;
- `supervisor.log`: starts and restarts.

Typed and selected text is never written to the logs. In memory the program keeps the last 300 typed characters (to
fix a word) and up to 4000 characters typed in one window since the last Enter (to recognise its own text in a
terminal). They never reach the disk. There are no network calls. More, and how to report a problem:
[SECURITY.md](SECURITY.md).

## Tests

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1               # layout tables and buffer logic
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode layouts # loads 15 layouts for a moment and checks each
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode uia     # reads the Windows Terminal selection through UI Automation
powershell -ExecutionPolicy Bypass -File .\tests\run-tests.ps1 -Mode live    # types into a test window of its own; exit the running program first
```

## Known limitations

- Windows run as administrator are handled only under `AutoHotkey64_UIA.exe`.
- Windows Terminal may freeze for a few seconds on any layout switch, Alt+Shift included. That is the terminal's own
  behaviour; the program switches the layout after a fix as well.
- A word is tracked while the caret has not moved. After a click, arrows, Home or End only the selection can be fixed.
- Chinese, Japanese and Korean are typed through an IME and their keys are Latin: the program counts such layouts as
  Latin and does not convert them.
- There is one Latin layout: with English and German installed, conversion goes through English.

## How it is built

```
open-punto-switcher.ahk   entry point: hotkey, log, restart under UI Access
lib\switcher.ahk          layout tables (from the layouts themselves through ToUnicodeEx), keystroke buffer, conversion
supervisor.ahk            the "daemon": keeps the program running
install.ps1, uninstall.ps1  install and uninstall; install.cmd does the same on a double click, get.ps1 in one command
lib\ahk.ps1               finds AutoHotkey and runs the tests (shared by the PowerShell scripts)
tests\                    test.ahk, test-target.ahk, run-tests.ps1
docs\demo.gif             the demo on this page
```

## FAQ

**How do I fix text typed in the wrong keyboard layout?** Press Pause right after the word: the last word is fixed.
For a phrase, select it and press Pause.

**How is it different from Punto Switcher?** No auto-switching, dictionaries or network: only a fix on Pause. The code
is open, and the program installs into the user's folder without administrator rights (except for installing
AutoHotkey itself).

**Does it work in a terminal (Windows Terminal, console)?** Yes: the terminal's own selection is fixed in place when
it is the end of what was just typed; otherwise the fixed text goes to the clipboard.

**Isn't it a keylogger?** It sees keystrokes, otherwise it could not know the last word, but it keeps only recent
typing in memory, writes no text to disk and makes no network calls; all of this can be checked in the code.

**Is there a version for macOS or Linux?** No, Windows 10/11 only.

**Other languages: Ukrainian, Belarusian, Greek, Hebrew?** Yes, any non-Latin Windows layout paired with a Latin one.
Checked: Ukrainian, Belarusian, Bulgarian, Serbian, Kazakh, Greek, Hebrew, Arabic, Persian, Georgian, Armenian, Hindi
and Thai (`tests\run-tests.ps1 -Mode layouts`).

## Contributing

Bugs and wishes go to [issues](https://github.com/chasnoyt/open-punto-switcher/issues) (the template says which log
lines to attach). Code layout, test commands and rules for changes are in [AGENTS.md](AGENTS.md), the version history
in [CHANGELOG.md](CHANGELOG.md). If the program helped you, star it: that makes it easier for others to find.

## License

MIT, see [LICENSE](LICENSE). Punto Switcher is a Yandex product; this project is not affiliated with Yandex.
