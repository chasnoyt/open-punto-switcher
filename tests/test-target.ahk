; Target window for test.ahk: a separate process with a standard Edit control. Closes itself after 60 s.
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
g := Gui("+AlwaysOnTop", "open-punto-switcher test target")
g.SetFont("s11")
g.AddText("w420", "Click this window: the test types into the field below for about 5 seconds; hands off the keyboard until it closes.")
g.AddEdit("w420 h80 vText")
g.Show()
SetTimer(() => ExitApp(), -60000)
