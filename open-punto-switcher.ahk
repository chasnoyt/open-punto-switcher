; open-punto-switcher: Pause converts the last word typed in the wrong keyboard layout (Latin <-> non-Latin, e.g. EN <-> RU) and switches the
; layout; with nothing typed since the caret moved, it converts the selection instead. See README.md.
; Normally started by supervisor.ahk, which keeps it running, under AutoHotkey64_UIA.exe (UI Access: elevated windows
; too). Started without UI Access (a double click), it restarts itself under AutoHotkey64_UIA.exe when there is one.
; Argument --exit: closes the running copy of this script and exits (uninstall.ps1).
; Log, events only (lengths, directions, window classes; never the text): %LOCALAPPDATA%\open-punto-switcher\events.log
; Exit codes: 0 closed on purpose, 2 no Latin + non-Latin layout pair (supervisor.ahk acts on them).
#Requires AutoHotkey v2.0
#SingleInstance Force
#UseHook true
#Include %A_ScriptDir%\lib\switcher.ahk

; #SingleInstance Force has already closed the running copy.
if (A_Args.Length && A_Args[1] = "--exit")
    ExitApp 0
if (!InStr(A_AhkPath, "_UIA") && !A_IsAdmin && FileExist(uia := RegExReplace(A_AhkPath, "i)\.exe$", "_UIA.exe"))) {
    try {
        Run('"' uia '" "' A_ScriptFullPath '"')
        ExitApp 0
    }
}

KeyHistory 0
ListLines false
; Low-level keyboard hooks that answer late are skipped and then dropped by Windows: under full CPU load the hook
; thread has to get the processor first.
ProcessSetPriority "High"
; With another script's keyboard hook present, SendInput falls back to key events: no delay between them.
SetKeyDelay -1, -1
A_IconTip := "open-punto-switcher: Pause converts the last word or the selection"
OnError((e, mode) => (LayoutFix.Log("error: " e.Message " at line " e.Line), true))
OnExit((reason, code) => LayoutFix.Log("exit: " reason " code " code))

if !LayoutFix.Start(EnvGet("LOCALAPPDATA") "\open-punto-switcher\events.log")
    ExitApp 2
LayoutFix.Log("running " A_AhkPath " " A_AhkVersion (InStr(A_AhkPath, "_UIA") ? " (UI Access)" : " (no UI Access: elevated windows are out of reach)"))
if ProcessExist("punto.exe") {
    LayoutFix.Log("Punto Switcher is running: both react to Pause; exit it and turn off its autostart")
    TrayTip "Punto Switcher is running: exit it, open-punto-switcher handles Pause now", "open-punto-switcher"
}
