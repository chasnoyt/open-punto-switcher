; Tests for open-punto-switcher. Usage: AutoHotkey64.exe test.ahk <result file> [live|uia|layouts] (or tests\run-tests.ps1)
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

; Layouts by KLID: loaded for the "layouts" mode, compared with what LayoutSet makes of them.
KLID(id) => DllCall("LoadKeyboardLayoutW", "str", id, "uint", 0x80, "ptr")  ; KLF_NOTELLSHELL
LayoutList() {
    n := DllCall("GetKeyboardLayoutList", "int", 0, "ptr", 0, "int")
    buf := Buffer(n * A_PtrSize, 0)
    DllCall("GetKeyboardLayoutList", "int", n, "ptr", buf, "int")
    list := []
    loop n
        list.Push(NumGet(buf, (A_Index - 1) * A_PtrSize, "ptr"))
    return list
}
LangOf(list, lang) {
    for h in list
        if (h & 0xFFFF) = lang
            return h
    return 0
}

L := LayoutSet.Installed()
Check("Latin + non-Latin layouts installed", IsObject(L))
if !IsObject(L) {
    FileAppend("fails=" Fails "`n", Out, "UTF-8")
    ExitApp 1
}
FileAppend("info " L.Describe() "`n", Out, "UTF-8")
for h in L.Others {
    p := L.Pairs[h], name := LayoutSet.Name(h)
    letters := 0
    loop 26
        letters += p.ToOther.Has(Chr(0x60 + A_Index))
    Check(name ": letter keys mapped", letters >= 20, letters "/26, map " p.ToOther.Count "/" p.ToLatin.Count)
    ; Where two keys give one character (Belarusian ] and Shift+], Georgian legacy keys with and without Shift), it
    ; goes back to the first of them: back and forth again must give the same character.
    roundTrip := true, bad := ""
    for lat, oth in p.ToOther
        if L.Char(L.Char(oth, h, L.Latin), L.Latin, h) !== oth
            roundTrip := false, bad .= Codes(lat) ">" Codes(oth) " "
    Check(name ": every key converts back", roundTrip, bad)
}
ru := LangOf(L.Others, 0x0419)
if ru {
    L.LastOther := ru
    for en, r in Map("g", "п", "G", "П", ";", "ж", "'", "э", "[", "х", "]", "ъ", ",", "б", ".", "ю", "``", "ё", "/", ".", "?", ",", "@", '"', "#", "№", "$", ";", "^", ":", "&", "?")
        Check("EN " en " -> RU " r, L.Char(en, L.Latin, ru) == r, Codes(L.Char(en, L.Latin, ru)))
    ; the comma of RU is Shift+/ ("?" in EN); the comma key of EN gives "б"
    Check("text EN->RU", L.Text("ghbdtn? vbh!", L.Latin, ru) == "привет, мир!", Codes(L.Text("ghbdtn? vbh!", L.Latin, ru)))
    Check("EN comma is RU б", L.Text("ghbdtn,", L.Latin, ru) == "приветб")
    Check("text RU->EN", L.Text("руддщ цщкдв", ru, L.Latin) == "hello world", Codes(L.Text("руддщ цщкдв", ru, L.Latin)))
    Check("selection mostly latin -> typed in Latin", L.Source("ghbdtn мир", ru) = L.Latin)
    Check("selection mostly cyrillic -> typed in RU", L.Source("руддщ w", L.Latin) = ru)
    Check("selection without letters -> window layout", L.Source("123", ru) = ru && L.Source("123", L.Latin) = L.Latin)
    Check("Latin selection goes to the window's layout", L.Target(L.Latin, ru) = ru)
    Check("RU selection goes to Latin", L.Target(ru, ru) = L.Latin)
} else
    FileAppend("info no Russian layout: Russian samples skipped`n", Out, "UTF-8")

; "layouts": load more layouts for a moment and check each one (the list is put back as it was).
if (A_Args.Length > 1 && A_Args[2] = "layouts") {
    before := LayoutList()
    samples := [
        ["00000409", "en"],
        ["00000422", "uk", "s", "і", "]", "ї", "'", "є"],
        ["00000423", "be", "o", "ў", "s", "ы"],
        ["00000402", "bg"],
        ["00000C1A", "sr", "q", "љ", "w", "њ"],
        ["0000043F", "kk"],
        ["00000408", "el", "a", "α", "s", "σ", "b", "β"],
        ["0000040D", "he", "t", "א", "c", "ב"],
        ["00000401", "ar", "h", "ا", "f", "ب"],
        ["00000429", "fa"],
        ["00000437", "ka-legacy", "a", "ფ"],
        ["00010437", "ka", "a", "ა", "b", "ბ"],
        ["0000042B", "hy"],
        ["0000041E", "th"],
        ["00000439", "hi", "k", "क"],
        ["00000419", "ru", "q", "й", "``", "ё"]]
    loaded := [], hkls := []
    for s in samples {
        h := KLID(s[1])
        Check("load " s[2], h != 0)
        hkls.Push(h)
    }
    for h in LayoutList() {
        isNew := true
        for old in before
            if old = h
                isNew := false
        if isNew
            loaded.Push(h)
    }
    try {
        LS := LayoutSet.Installed(hkls)
        Check("set built", IsObject(LS))
        Check("Latin is English", IsObject(LS) && LS.Latin = hkls[1])
        for s in samples {
            if A_Index = 1
                continue
            h := hkls[A_Index]
            Check(s[2] ": non-Latin", IsObject(LS) && LS.IsOther(h), Format("{:#x}", h))
            if !(IsObject(LS) && LS.IsOther(h))
                continue
            p := LS.Pairs[h]
            letters := 0
            loop 26
                letters += p.ToOther.Has(Chr(0x60 + A_Index))
            Check(s[2] ": letter keys mapped", letters >= 20, letters "/26, map " p.ToOther.Count "/" p.ToLatin.Count)
            roundTrip := true, bad := ""
            for lat, oth in p.ToOther
                if LS.Char(LS.Char(oth, h, LS.Latin), LS.Latin, h) !== oth
                    roundTrip := false, bad .= Codes(lat) ">" Codes(oth) " "
            Check(s[2] ": every key converts back", roundTrip, bad)
            i := 3
            while i < s.Length {
                c := LS.Char(s[i], LS.Latin, h)
                Check(s[2] ": " s[i] " -> " s[i + 1], c == s[i + 1], Codes(c))
                Check(s[2] ": " s[i + 1] " -> " s[i], LS.Char(s[i + 1], h, LS.Latin) == s[i])
                i += 2
            }
            word := "", src := ""
            for k in ["q", "w", "e", "r", "t", "y"] {
                src .= k, word .= LS.Char(k, LS.Latin, h)
            }
            Check(s[2] ": word back to Latin", LS.Text(word, h, LS.Latin) == src, Codes(word))
            two := LayoutSet.Installed([hkls[1], h])
            Check(s[2] ": selection source", two.Source(word, two.Latin) = h)
            ; with all of them: letters several layouts share go by the window's layout
            Check(s[2] ": shared letters go by the window", LS.Text(word, LS.Source(word, h), LS.Latin) == src)
        }
        uk := hkls[2], ru2 := hkls[hkls.Length]
        LU := LayoutSet.Installed([hkls[1], ru2, uk])
        Check("RU+UK: Ukrainian word by its letters", LU.Source("привіт", LU.Latin) = uk)
        Check("RU+UK: Russian word by its letters", LU.Source("съешь", LU.Latin) = ru2)
        LU.Remember(uk)
        Check("RU+UK: Latin goes to the last one typed in", LU.Partner(LU.Latin) = uk)
        LU.Remember(ru2)
        Check("RU+UK: Latin goes to the last one typed in (2)", LU.Partner(LU.Latin) = ru2)
        Check("unknown layout counts as Latin", LU.Partner(0x04070407) = ru2)
    } catch as e
        Check("layouts run", false, e.Message)
    for h in loaded
        DllCall("UnloadKeyboardLayout", "ptr", h)
    after := LayoutList()
    same := after.Length = before.Length
    for h in before {
        found := false
        for a in after
            found := found || a = h
        same := same && found
    }
    Check("layout list put back", same, before.Length " -> " after.Length)
    FileAppend("fails=" Fails "`n", Out, "UTF-8")
    ExitApp Fails ? 1 : 0
}

B(s, hkl := 0) {
    b := []
    loop parse s
        b.Push([A_LoopField, hkl])
    return b
}
s := LastWordSpan(B("abc def"))
Check("last word", s && s.start = 5 && s.word = 3 && s.trail = 0)
s := LastWordSpan(B("abc def  "))
Check("last word + trailing spaces", s && s.start = 5 && s.word = 3 && s.trail = 2)
Check("no word", !LastWordSpan(B("   ")) && !LastWordSpan([]))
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
    L := LayoutFix.Layouts, en := L.Latin, ru := LangOf(L.Others, 0x0419)
    if !ru {
        Check("live: a Russian layout installed", false)
        return Finish(0)
    }
    L.LastOther := ru
    IsRu(h) => L.Find(h) = ru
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
    DllCall("PostMessageW", "ptr", edit, "uint", 0x50, "ptr", 0, "ptr", en)
    Sleep(200)
    Check("notepad in EN", !IsRu(LayoutFix.LayoutOf(hwnd)))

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
        Check("layout switched to RU", IsRu(LayoutFix.LayoutOf(hwnd)))
        Pause1()
        Check("Pause again: back to EN", Text() == "ghbdtn", Codes(Text()))
        Check("layout back to EN", !IsRu(LayoutFix.LayoutOf(hwnd)))

        Clear()
        Type("ghbdtn ")
        Pause1()
        Check("trailing space kept", Text() == "привет ", Codes(Text()))

        Clear()
        DllCall("PostMessageW", "ptr", edit, "uint", 0x50, "ptr", 0, "ptr", en)
        Sleep(150)
        Type("ghbx{BS}dtn")
        Pause1()
        Check("backspace inside the word", Text() == "привет", Codes(Text()))

        Clear()
        DllCall("PostMessageW", "ptr", edit, "uint", 0x50, "ptr", 0, "ptr", en)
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
        Check("selection: layout switched to RU", IsRu(LayoutFix.LayoutOf(hwnd)))
        Pause1()
        Sleep(300)
        Check("selection back", Text() == "ghbdtn vbh", Codes(Text()))
        Check("selection back: layout EN", !IsRu(LayoutFix.LayoutOf(hwnd)))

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
