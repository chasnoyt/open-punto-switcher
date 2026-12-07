; open-punto-switcher supervisor (the daemon): keeps open-punto-switcher.ahk running. install.ps1 starts it at logon
; from a shortcut in the user's Startup folder. It runs the script with AutoHotkey64_UIA.exe next to its own
; interpreter when the AutoHotkey installation has one (UI Access: elevated windows too), else with its own interpreter.
; What it does on the exit code of the script:
;   0      closed on purpose (tray menu Exit, uninstall.ps1, replaced by another copy): the supervisor exits as well,
;          so Exit in the tray menu means "off until the next logon";
;   2      no Latin + non-Latin layout pair: started again every minute (a layout can be added later);
;   other  (a crash) started again after 1, 2, 4 ... 60 s; the delay starts over after 10 minutes of running.
; Argument (tests): the script to keep running instead of open-punto-switcher.ahk next to this file.
; Log: %LOCALAPPDATA%\open-punto-switcher\supervisor.log
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

script := A_Args.Length ? A_Args[1] : A_ScriptDir "\open-punto-switcher.ahk"
uia := RegExReplace(A_AhkPath, "i)(_UIA)?\.exe$", "_UIA.exe")
exe := FileExist(uia) ? uia : A_AhkPath
logPath := EnvGet("LOCALAPPDATA") "\open-punto-switcher\supervisor.log"
DirCreate(EnvGet("LOCALAPPDATA") "\open-punto-switcher")

Log(msg) {
    global logPath
    try {
        if (FileExist(logPath) && FileGetSize(logPath) > 256 * 1024)
            FileMove(logPath, logPath ".1", true)
        FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") " " msg "`n", logPath, "UTF-8")
    }
}

Log("supervisor start: " exe " " script)
delay := 1, noLayouts := false
loop {
    t0 := A_TickCount
    try code := RunWait('"' exe '" "' script '"')
    catch as e {
        Log("cannot start the script: " e.Message)
        code := -1
    }
    ran := (A_TickCount - t0) // 1000
    if code = 0 {
        Log("the script was closed on purpose after " ran " s: supervisor exits")
        ExitApp 0
    }
    if code = 2 {
        if !noLayouts
            Log("no Latin + non-Latin layout pair: trying again every minute")
        noLayouts := true
        Sleep(60000)
        continue
    }
    noLayouts := false
    if ran > 600
        delay := 1
    Log(Format("the script exited with code {:#x} after {} s: starting it again in {} s", code & 0xFFFFFFFF, ran, delay))
    Sleep(delay * 1000)
    delay := Min(delay * 2, 60)
}
