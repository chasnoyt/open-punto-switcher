; Tests for open-punto-switcher. Usage: AutoHotkey64.exe test.ahk <result file> [live|uia] (or tests\run-tests.ps1)
; Without "live": tables and buffer logic only. With "live": also opens a window of its own (test-target.ahk, a
; standard Edit control in a separate process), waits for a click on it and types there for about five seconds
; (the clipboard is saved and put back, its content is never written out). Exit the running open-punto-switcher
; before "live": both would react to Pause.
#Requires AutoHotkey v2.0
#SingleInstance Force
#Include %A_ScriptDir%\..\lib\switcher.ahk

global Out := A_Args.Length ? A_Args[1] : A_ScriptDir "\test-result.txt"
global Live := A_Args.Length > 1 && A_Args[2] = "live"
global Fails := 0
try FileDelete(Out)

Check(name, ok, detail := "") {
    global Fails
    if !ok
        Fails++
    FileAppend((ok ? "ok   " : "FAIL ") name (detail != "" ? "  [" detail "]" : "") "`n", Out, "UTF-8")
}

Codes(s) {
    r := ""
    loop parse s
        r .= Format("{:04X} ", Ord(A_LoopField))
    return Trim(r)
}

pair := LayoutPair.Installed()
Check("EN+RU layouts installed", IsObject(pair))
if !IsObject(pair) {
    FileAppend("fails=" Fails "`n", Out, "UTF-8")
    ExitApp 1
}
Check("map size", pair.ToRu.Count >= 60 && pair.ToEn.Count >= 60, pair.ToRu.Count "/" pair.ToEn.Count)
for en, ru in Map("g", "п", "G", "П", ";", "ж", "'", "э", "[", "х", "]", "ъ", ",", "б", ".", "ю", "``", "ё", "/", ".", "?", ",", "@", '"', "#", "№", "$", ";", "^", ":", "&", "?")
    Check("EN " en " -> RU " ru, pair.Char(en, false) == ru, Codes(pair.Char(en, false)))
; the comma of RU is Shift+/ ("?" in EN); the comma key of EN gives "б"
Check("text EN->RU", pair.Text("ghbdtn? vbh!", false) == "привет, мир!", Codes(pair.Text("ghbdtn? vbh!", false)))
Check("EN comma is RU б", pair.Text("ghbdtn,", false) == "приветб")
Check("text RU->EN", pair.Text("руддщ цщкдв", true) == "hello world", Codes(pair.Text("руддщ цщкдв", true)))
roundTrip := true
for en, ru in pair.ToRu
    if pair.Char(ru, true) != en
        roundTrip := false
Check("every key converts back", roundTrip)

B(s, ru := false) {
    b := []
    loop parse s
        b.Push([A_LoopField, ru])
    return b
}
s := LastWordSpan(B("abc def"))
Check("last word", s && s.start = 5 && s.word = 3 && s.trail = 0)
s := LastWordSpan(B("abc def  "))
Check("last word + trailing spaces", s && s.start = 5 && s.word = 3 && s.trail = 2)
Check("no word", !LastWordSpan(B("   ")) && !LastWordSpan([]))
Check("selection mostly latin -> typed EN", SelectionTypedRu("ghbdtn мир", true) = false)
Check("selection mostly cyrillic -> typed RU", SelectionTypedRu("руддщ w", false) = true)
Check("selection without letters -> window layout", SelectionTypedRu("123", true) = true)

t := TailSpan(B("cd ghbdtn vbh"), "vbh")
Check("tail: last word", t && t.from = 11 && t.to = 13)
t := TailSpan(B("cd ghbdtn vbh  "), "ghbdtn vbh")
Check("tail: two words, typed trailing spaces", t && t.from = 4 && t.to = 13)
t := TailSpan(B("cd ghbdtn vbh"), "vbh ")
Check("tail: selected trailing space", t && t.from = 11 && t.to = 13)
Check("tail: not at the end", !TailSpan(B("cd ghbdtn vbh"), "ghbdtn"))
Check("tail: longer than typed", !TailSpan(B("vbh"), "x vbh"))
Check("tail: case matters", !TailSpan(B("cd VBH"), "vbh"))
Check("tail: nothing typed", !TailSpan([], "vbh"))
Check("typed covers whole words", TypedCovers("ghbdtn vbh", "ok ghbdtn vbh"))
Check("typed covers cut words", TypedCovers("bdtn vb", "ghbdtn vbh"))
Check("typed covers: foreign word", !TypedCovers("ghbdtn > vbh", "ghbdtn vbh"))
Check("typed covers: prompt marker", !TypedCovers("> ghbdtn", "ghbdtn"))
Check("typed covers: only spaces", !TypedCovers("  ", "  "))
Check("typed covers: case matters", !TypedCovers("Ghbdtn", "ghbdtn"))
; claude-code copies the cell after a word as U+00A0 (2026-12-05: "руддщ" + U+00A0 was refused)
Check("nbsp without PlainSpaces is refused", !TypedCovers("руддщ" Chr(0xA0), "руддщ"))
Check("nbsp after PlainSpaces", TypedCovers(PlainSpaces("руддщ" Chr(0xA0)), "руддщ"))
Check("nbsp between words", PlainSpaces("ghbdtn" Chr(0xA0) "vbh" Chr(0x202F)) == "ghbdtn vbh ")
Check("missing words counted", MissingWords("ghbdtn x vbh y", "ghbdtn vbh") = 2)

; "uia": read the selection of the terminal controls of every Windows Terminal window this process may read (the
; elevated one is not readable without UI Access) through UI Automation; only lengths are written out.
if (A_Args.Length > 1 && A_Args[2] = "uia") {
    uia := LayoutFix.UiaObject()
    v := Buffer(24, 0)
    NumPut("ushort", 11, v, 0), NumPut("short", -1, v, 8)  ; VARIANT VT_BOOL VARIANT_TRUE
    cond := 0
    ComCall(23, uia, "int", 30040, "ptr", v, "ptr*", &cond)  ; CreatePropertyCondition(IsTextPatternAvailable)
    read := 0
    for hwnd in WinGetList("ahk_class CASCADIA_HOSTING_WINDOW_CLASS") {
        root := 0, el := 0
        try {
            ComCall(6, uia, "ptr", hwnd, "ptr*", &root)              ; ElementFromHandle
            ComCall(5, root, "int", 4, "ptr", cond, "ptr*", &el)     ; FindFirst(TreeScope_Descendants)
            if el {
                sel := LayoutFix.TerminalSelection(el)
                Check("UI Automation: selection in WT window " A_Index, true, "length " StrLen(sel))
                read++
            }
        } catch as e
            FileAppend("info WT window " A_Index ": " e.Message "`n", Out, "UTF-8")
        if el
            ObjRelease(el)
        if root
            ObjRelease(root)
    }
    ObjRelease(cond)
    Check("a terminal control was read", read > 0, read " read")
    FileAppend("fails=" Fails "`n", Out, "UTF-8")
    ExitApp Fails ? 1 : 0
}

if !Live {
    FileAppend("fails=" Fails "`n", Out, "UTF-8")
    ExitApp Fails ? 1 : 0
}

; ---- live: Notepad of our own ----
LayoutFix.Start(A_Temp "\open-punto-switcher-test.log")
SetTimer(LiveTest, -10)
return

LiveTest() {
    global Fails
    pair := LayoutFix.Pair
    clipBefore := "", hadText := false
    try clipBefore := A_Clipboard, hadText := clipBefore != ""
    Run('"' A_AhkPath '" "' A_ScriptDir '\test-target.ahk"', , , &pid)
    hwnd := WinWait("open-punto-switcher test target ahk_pid " pid, , 15)
    if !hwnd {
        Check("notepad window", false)
        return Finish(pid)
    }
    edit := ControlGetHwnd("Edit1", hwnd)
    ; A background process may not take the foreground: the window waits for a click.
    WinActivate(hwnd)
    if !WinWaitActive(hwnd, , 45) {
        Check("target window clicked within 45 s", false)
        return Finish(pid)
    }
    Sleep(300)
    DllCall("PostMessageW", "ptr", edit, "uint", 0x50, "ptr", 0, "ptr", pair.En)
    Sleep(200)
    Check("notepad in EN", !pair.IsRu(LayoutFix.LayoutOf(hwnd)))

    Type(keys) {
        if !WinActive(hwnd)
            throw Error("notepad lost focus")
        SendLevel 1
        SendEvent(keys)
        SendLevel 0
        Sleep(150)
    }
    Pause1() {
        Type("{Pause}")
        Sleep(400)
    }
    Text() => ControlGetText(edit)
    Clear() {
        ControlSetText("", edit)
        LayoutFix.Reset()
        Sleep(50)
    }

    try {
        Type("ghbdtn")
        Check("typed", Text() == "ghbdtn", Codes(Text()))
        Pause1()
        Check("Pause: word EN->RU", Text() == "привет", Codes(Text()))
        Check("layout switched to RU", pair.IsRu(LayoutFix.LayoutOf(hwnd)))
        Pause1()
        Check("Pause again: back to EN", Text() == "ghbdtn", Codes(Text()))
        Check("layout back to EN", !pair.IsRu(LayoutFix.LayoutOf(hwnd)))

        Clear()
        Type("ghbdtn ")
        Pause1()
        Check("trailing space kept", Text() == "привет ", Codes(Text()))

        Clear()
        DllCall("PostMessageW", "ptr", edit, "uint", 0x50, "ptr", 0, "ptr", pair.En)
        Sleep(150)
        Type("ghbx{BS}dtn")
        Pause1()
        Check("backspace inside the word", Text() == "привет", Codes(Text()))

        Clear()
        DllCall("PostMessageW", "ptr", edit, "uint", 0x50, "ptr", 0, "ptr", pair.En)
        Sleep(150)
        Type("ghbdtn{Left}")
        Pause1()
        Check("caret moved: word not touched", Text() == "ghbdtn", Codes(Text()))

        ControlSetText("ghbdtn vbh", edit)
        LayoutFix.Reset()
        Type("^a")
        Pause1()
        Sleep(300)
        Check("selection EN->RU", Text() == "привет мир", Codes(Text()))
        sel := SendMessage(0xB0, 0, 0, edit)  ; EM_GETSEL
        Check("caret at the end of the converted text", (sel & 0xFFFF) = 10 && (sel >> 16) = 10, Format("{:#x}", sel))
        Check("selection: layout switched to RU", pair.IsRu(LayoutFix.LayoutOf(hwnd)))
        Pause1()
        Sleep(300)
        Check("selection back", Text() == "ghbdtn vbh", Codes(Text()))
        Check("selection back: layout EN", !pair.IsRu(LayoutFix.LayoutOf(hwnd)))

        ControlSetText("ab", edit)
        LayoutFix.Reset()
        Type("{End}")
        Pause1()
        Check("no selection: text untouched", Text() == "ab", Codes(Text()))
    } catch as e {
        Check("live run", false, e.Message)
    }
    clipAfter := ""
    try clipAfter := A_Clipboard
    Check("clipboard put back", clipAfter == clipBefore, hadText ? "had text" : "was empty or not text")
    Finish(pid)
}

Finish(pid) {
    try ProcessClose(pid)
    FileAppend("fails=" Fails "`n", Out, "UTF-8")
    ExitApp Fails ? 1 : 0
}
