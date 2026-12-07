; open-punto-switcher: Pause converts the last word typed in the wrong keyboard layout (Latin <-> a non-Latin layout:
; Russian, Ukrainian, Greek, Hebrew, Arabic, Georgian...), or the selection.
; Library part: layout tables, keystroke buffer, conversion. open-punto-switcher.ahk starts it; tests\test.ahk drives it.
;
; Terminals (Windows Terminal and other consoles): the selection is replaced in place in two cases.
; - The terminal's own selection (read through UI Automation) is the end of what was just typed: the end is retyped.
; - claude-code in full-screen mode: its selection is not the terminal's. It copies the selection when the mouse is
;   released, and Delete with a selection inside the prompt removes exactly that range and leaves the caret there,
;   so Delete + the converted text replaces it. Done only when every word of the selection was typed in this window
;   since the last Enter, so a selection outside the prompt is never "deleted" into the prompt.
; Otherwise the converted text goes to the clipboard and a tooltip says so.
#Requires AutoHotkey v2.0

; Conversion tables between a Latin keyboard layout and a non-Latin one (Cyrillic, Greek, Hebrew, Arabic, Georgian,
; Armenian...), built from the layouts themselves (ToUnicodeEx per scan code), so every physical key maps to the
; character it gives in the other layout.
class LayoutPair {
    __New(latin, other) {
        this.Latin := latin, this.Other := other
        this.ToOther := Map(), this.ToLatin := Map()
        state := Buffer(256, 0), out := Buffer(32, 0)
        scs := []
        loop 0x35 - 0x02 + 1
            scs.Push(0x01 + A_Index)
        scs.Push(0x56)
        for shift in [0, 0x80] {
            NumPut("uchar", shift, state, 0x10)  ; VK_SHIFT
            for sc in scs {
                a := LayoutPair.CharOf(sc, state, latin, out)
                b := LayoutPair.CharOf(sc, state, other, out)
                if (a = "" || b = "" || a == b)
                    continue
                if !this.ToOther.Has(a)
                    this.ToOther[a] := b
                if !this.ToLatin.Has(b)
                    this.ToLatin[b] := a
            }
        }
    }

    static CharOf(sc, state, hkl, out) {
        vk := DllCall("MapVirtualKeyExW", "uint", sc, "uint", 1, "ptr", hkl, "uint")  ; MAPVK_VSC_TO_VK
        if !vk
            return ""
        ; flag 4: do not change the keyboard state (no dead-key side effects)
        n := DllCall("ToUnicodeEx", "uint", vk, "uint", sc, "ptr", state, "ptr", out, "int", 16, "uint", 4, "ptr", hkl, "int")
        if n != 1
            return ""
        ch := StrGet(out, 1, "UTF-16")
        return Ord(ch) < 0x20 ? "" : ch
    }

    ; What the 26 letter keys give without Shift: {latin, other} counts of Latin and of non-Latin letters.
    static Letters(hkl) {
        state := Buffer(256, 0), out := Buffer(32, 0), latin := 0, other := 0
        for range in [[0x10, 0x19], [0x1E, 0x26], [0x2C, 0x32]]
            loop range[2] - range[1] + 1 {
                ch := LayoutPair.CharOf(range[1] + A_Index - 1, state, hkl, out)
                if ch = ""
                    continue
                o := Ord(ch)
                if ((o >= 0x41 && o <= 0x5A) || (o >= 0x61 && o <= 0x7A))
                    latin++
                else if (o > 0x7F && IsLetter(ch))
                    other++
            }
        return {latin: latin, other: other}
    }
}

IsLetter(ch) => DllCall("IsCharAlphaW", "ushort", Ord(ch), "int") != 0

; The installed layouts this works with: one Latin layout (the first English one, else the first Latin one) and every
; non-Latin one. Chinese, Japanese and Korean input methods have Latin letter keys (the IME composes): they count as Latin. Text typed in a non-Latin layout converts to the Latin one; text typed in the Latin layout converts to
; the non-Latin layout typed in last (Remember), so with English, Russian and Ukrainian a word goes to the one in use.
class LayoutSet {
    __New(latin, others) {
        this.Latin := latin, this.Others := others, this.LastOther := others[1], this.Pairs := Map()
        for h in others
            this.Pairs[h] := LayoutPair(latin, h)
    }

    ; From the layouts installed for the user (or the given list of HKLs); 0 without a Latin and a non-Latin one.
    static Installed(list := 0) {
        if !list {
            n := DllCall("GetKeyboardLayoutList", "int", 0, "ptr", 0, "int")
            buf := Buffer(n * A_PtrSize, 0)
            DllCall("GetKeyboardLayoutList", "int", n, "ptr", buf, "int")
            list := []
            loop n
                list.Push(NumGet(buf, (A_Index - 1) * A_PtrSize, "ptr"))
        }
        latin := 0, english := 0, others := []
        for hkl in list {
            k := LayoutPair.Letters(hkl)
            if k.latin >= 20 {
                if !latin
                    latin := hkl
                if (!english && (hkl & 0x3FF) = 0x09)
                    english := hkl
            } else if k.other >= 10  ; Devanagari: 14, its vowel signs are not letters
                others.Push(hkl)
        }
        if english
            latin := english
        return (latin && others.Length) ? LayoutSet(latin, others) : 0
    }

    ; The layout of this set a window layout stands for: the same HKL, else the same language; 0 if none.
    Find(hkl) {
        if hkl = this.Latin
            return hkl
        for h in this.Others
            if h = hkl
                return h
        if (hkl & 0xFFFF) = (this.Latin & 0xFFFF)
            return this.Latin
        for h in this.Others
            if (h & 0xFFFF) = (hkl & 0xFFFF)
                return h
        return 0
    }

    IsOther(hkl) => (f := this.Find(hkl)) && f != this.Latin

    Remember(hkl) {
        if this.IsOther(hkl)
            this.LastOther := this.Find(hkl)
    }

    ; The layout a text typed in `hkl` was meant for. A layout outside the set counts as Latin.
    Partner(hkl) => this.IsOther(hkl) ? this.Latin : this.LastOther

    Char(ch, from, to) {
        if this.IsOther(from) {
            m := this.Pairs[this.Find(from)].ToLatin
        } else
            m := this.Pairs[this.Find(to) || this.LastOther].ToOther
        return m.Has(ch) ? m[ch] : ch
    }

    Text(text, from, to) {
        out := ""
        loop parse text
            out .= this.Char(A_LoopField, from, to)
        return out
    }

    ; A selection: the layout it was typed in, by its letters. More Latin letters: the Latin layout; more other letters:
    ; the non-Latin layout whose keys give most of them; no letters: the layout of the window.
    Source(text, windowHkl) {
        lat := 0, oth := 0
        loop parse text {
            o := Ord(A_LoopField)
            if ((o >= 0x41 && o <= 0x5A) || (o >= 0x61 && o <= 0x7A))
                lat++
            else if (o > 0x7F && IsLetter(A_LoopField))
                oth++
        }
        if lat > oth
            return this.Latin
        if oth > lat {
            ; a tie (letters several layouts share): the window's layout, else the one typed in last
            win := this.Find(windowHkl), best := 0, bestN := -1
            for h in this.Others {
                n := 0, m := this.Pairs[h].ToLatin
                loop parse text
                    n += m.Has(A_LoopField)
                if (n > bestN || (n = bestN && (h = win || (h = this.LastOther && best != win))))
                    best := h, bestN := n
            }
            return best
        }
        return this.IsOther(windowHkl) ? this.Find(windowHkl) : this.Latin
    }

    ; Where a selection typed in `from` goes: the Latin layout, or the window's non-Latin layout, else the last one.
    Target(from, windowHkl) {
        if this.IsOther(from)
            return this.Latin
        return this.IsOther(windowHkl) ? this.Find(windowHkl) : this.LastOther
    }

    static Name(hkl) {
        buf := Buffer(170, 0)
        if DllCall("LCIDToLocaleName", "uint", hkl & 0xFFFF, "ptr", buf, "int", 85, "uint", 0, "int")
            return StrGet(buf, "UTF-16")
        return Format("{:04x}", hkl & 0xFFFF)
    }

    Describe() {
        s := "latin=" LayoutSet.Name(this.Latin) " other="
        for h in this.Others
            s .= (A_Index > 1 ? "," : "") LayoutSet.Name(h) "(" this.Pairs[h].ToOther.Count ")"
        return s
    }
}

; The last word of a keystroke buffer (Array of [char, hkl typed in]): trailing spaces, then the run of non-spaces before
; them. Returns {start, word, trail} (1-based) or 0.
LastWordSpan(buf) {
    i := buf.Length, trail := 0
    while (i >= 1 && buf[i][1] = " ")
        i--, trail++
    last := i
    while (i >= 1 && buf[i][1] != " ")
        i--
    return last > i ? {start: i + 1, word: last - i, trail: trail} : 0
}

; A selection that ends where the typed text ends (trailing spaces of either side aside): {from, to} positions of the
; selected part in the buffer, or 0.
TailSpan(buf, sel) {
    s := ""
    for e in buf
        s .= e[1]
    core := RTrim(s, " "), body := RTrim(sel, " ")
    n := StrLen(body), len := StrLen(core)
    if (n = 0 || n > len || SubStr(core, len - n + 1) !== body)
        return 0
    return {from: len - n + 1, to: len}
}

; Every word of the selection was typed (it may be cut at either end): the selection is text the user typed.
TypedCovers(sel, typed) => MissingWords(sel, typed) = 0 && Trim(sel, " ") != ""

; Number of words of the selection not found in the typed text.
MissingWords(sel, typed) {
    n := 0
    for tok in StrSplit(sel, " ")
        if (tok != "" && !InStr(typed, tok, true))
            n++
    return n
}

; claude-code copies a space of its screen (a typed one or the cell after the text) as U+00A0: plain spaces again.
PlainSpaces(s) => StrReplace(StrReplace(s, Chr(0xA0), " "), Chr(0x202F), " ")

class LayoutFix {
    ; Layouts: the LayoutSet. Buf: keystrokes typed at the caret (Array of [char, hkl typed in]) in window Hwnd.
    ; Span: {from, to} of Buf converted last as a whole (a selection); Pause converts it back while nothing is typed.
    ; Saved: Buf as it was when a mouse button went down (the selection is made after typing).
    ; Typed: everything typed in TypedHwnd since the last Enter, only to recognise a selection as typed text.
    ; Down/Up: the last left button press and release; LastKey: tick of the last non-modifier key.
    static Layouts := 0, Buf := [], Hwnd := 0, Span := 0, Saved := [], SavedHwnd := 0, Typed := "", TypedHwnd := 0
    static Down := 0, Up := 0, LastKey := 0, OwnSeq := 0, Ih := 0, Uia := 0, LogPath := "", Pending := "", Renders := []
    ; Keys that move the caret or edit around it: the buffer no longer ends at the caret.
    static ResetVks := LayoutFix.VkSet([0x09, 0x0D, 0x1B, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x2D, 0x2E, 0x5D]
        , 0x70, 0x87)
    static ModVks := LayoutFix.VkSet([0x03, 0x10, 0x11, 0x12, 0x13, 0x14, 0x5B, 0x5C, 0x90, 0x91, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5])
    static TerminalClasses := Map("CASCADIA_HOSTING_WINDOW_CLASS", 1, "ConsoleWindowClass", 1, "mintty", 1
        , "VirtualConsoleClass", 1, "PuTTY", 1)

    static VkSet(list, from := 0, to := -1) {
        m := Map()
        for vk in list
            m[vk] := 1
        loop to - from + 1
            m[from + A_Index - 1] := 1
        return m
    }

    static Start(logPath) {
        LayoutFix.LogPath := logPath
        SplitPath(logPath, , &dir)
        DirCreate(dir)
        LayoutFix.Layouts := LayoutSet.Installed()
        if !LayoutFix.Layouts {
            LayoutFix.Log("no Latin + non-Latin layout pair installed: exit")
            return false
        }
        ih := InputHook("V I1 L0")  ; visible, ignores what this script sends, no text collection
        ih.KeyOpt("{All}", "N")
        ih.OnKeyDown := (ih, vk, sc) => LayoutFix.OnKeyDown(vk)
        ih.OnChar := (ih, ch) => LayoutFix.OnChar(ch)
        ih.Start()
        LayoutFix.Ih := ih
        Hotkey("*Pause", (*) => LayoutFix.OnPause())
        Hotkey("~*LButton", (*) => LayoutFix.OnMouseDown())
        Hotkey("~*LButton Up", (*) => LayoutFix.OnMouseUp())
        for key in ["~*RButton", "~*MButton", "~*XButton1", "~*XButton2"]
            Hotkey(key, (*) => LayoutFix.Reset())
        OnMessage(0x0305, (w, l, msg, hwnd) => LayoutFix.OnRenderFormat(w, hwnd))  ; WM_RENDERFORMAT
        OnMessage(0x0306, (w, l, msg, hwnd) => LayoutFix.OnRenderAll(hwnd))        ; WM_RENDERALLFORMATS
        LayoutFix.Log("start: " LayoutFix.Layouts.Describe())
        return true
    }

    static Reset() {
        LayoutFix.Buf := [], LayoutFix.Hwnd := 0, LayoutFix.Span := 0, LayoutFix.Saved := [], LayoutFix.SavedHwnd := 0
    }

    static OnMouseDown() {
        CoordMode("Mouse", "Screen")
        MouseGetPos(&x, &y, &win)
        if (LayoutFix.Buf.Length && win = LayoutFix.Hwnd)
            LayoutFix.Saved := LayoutFix.Buf, LayoutFix.SavedHwnd := LayoutFix.Hwnd
        LayoutFix.Buf := [], LayoutFix.Hwnd := 0, LayoutFix.Span := 0
        LayoutFix.Down := {tick: A_TickCount, x: x, y: y, win: win, shift: GetKeyState("Shift")
            , seq: DllCall("GetClipboardSequenceNumber", "uint")}
        LayoutFix.Up := 0
    }

    static OnMouseUp() {
        if !(d := LayoutFix.Down)
            return
        CoordMode("Mouse", "Screen")
        MouseGetPos(&x, &y)
        drag := Abs(x - d.x) > 3 || Abs(y - d.y) > 3
        LayoutFix.Up := {tick: A_TickCount, drag: drag}
        ; A plain click may move the caret (claude-code puts it where the prompt is clicked): the saved keystrokes no
        ; longer end at the caret. A drag or a Shift+click only selects.
        if (!drag && !d.shift)
            LayoutFix.Saved := [], LayoutFix.SavedHwnd := 0
    }

    static OnKeyDown(vk) {
        if LayoutFix.ModVks.Has(vk)
            return
        LayoutFix.LastKey := A_TickCount, LayoutFix.Span := 0, LayoutFix.Saved := []
        if vk = 0x0D
            LayoutFix.Typed := ""
        if vk = 0x08 {  ; Backspace
            if (GetKeyState("Ctrl") || GetKeyState("Alt"))
                LayoutFix.Reset()
            else {
                if LayoutFix.Buf.Length
                    LayoutFix.Buf.Pop()
                LayoutFix.Typed := SubStr(LayoutFix.Typed, 1, -1)
            }
            return
        }
        if (GetKeyState("Ctrl") || GetKeyState("Alt") || GetKeyState("LWin") || GetKeyState("RWin")
            || LayoutFix.ResetVks.Has(vk))
            LayoutFix.Reset()
    }

    static OnChar(chars) {
        hwnd := WinExist("A")
        LayoutFix.LastKey := A_TickCount, LayoutFix.Span := 0, LayoutFix.Saved := []
        if hwnd != LayoutFix.Hwnd
            LayoutFix.Buf := [], LayoutFix.Hwnd := hwnd
        if hwnd != LayoutFix.TypedHwnd
            LayoutFix.Typed := "", LayoutFix.TypedHwnd := hwnd
        hkl := LayoutFix.LayoutOf(hwnd)
        LayoutFix.Layouts.Remember(hkl)
        loop parse chars {
            if Ord(A_LoopField) < 0x20 {
                LayoutFix.Reset()
                return
            }
            LayoutFix.Buf.Push([A_LoopField, hkl])
            LayoutFix.Typed .= A_LoopField
        }
        if LayoutFix.Buf.Length > 300
            LayoutFix.Buf.RemoveAt(1, LayoutFix.Buf.Length - 300)
        if StrLen(LayoutFix.Typed) > 4000
            LayoutFix.Typed := SubStr(LayoutFix.Typed, -2000)
    }

    static LayoutOf(hwnd) {
        tid := DllCall("GetWindowThreadProcessId", "ptr", hwnd, "ptr", 0, "uint")
        return DllCall("GetKeyboardLayout", "uint", tid, "ptr")
    }

    static OnPause() {
        hwnd := WinExist("A")
        cls := "", exe := ""
        try cls := WinGetClass(hwnd)
        try exe := WinGetProcessName(hwnd)
        where := "(" exe " " cls ")"
        if (LayoutFix.Span && hwnd = LayoutFix.Hwnd) {
            LayoutFix.Retype(LayoutFix.Span.from, LayoutFix.Span.to, hwnd, "again", where)
            return
        }
        if (LayoutFix.Buf.Length && hwnd = LayoutFix.Hwnd && (span := LastWordSpan(LayoutFix.Buf))) {
            LayoutFix.Retype(span.start, span.start + span.word - 1, hwnd, "word", where)
            return
        }
        if LayoutFix.TerminalClasses.Has(cls) {
            LayoutFix.ConvertInTerminal(hwnd, where)
            return
        }
        LayoutFix.ConvertSelection(hwnd, where)
    }

    ; The caret is at the end of Buf: retype Buf from position `from` on, converting positions from..to.
    static Retype(from, to, hwnd, what, where) {
        buf := LayoutFix.Buf, L := LayoutFix.Layouts
        src := buf[to][2], dst := L.Partner(src), text := "", conv := ""
        loop buf.Length - from + 1 {
            i := from + A_Index - 1, e := buf[i]
            if i <= to {
                to2 := L.Partner(e[2]), c := L.Char(e[1], e[2], to2)
                buf[i] := [c, to2]
                text .= c, conv .= c
            } else
                text .= e[1]
        }
        SendInput("{BS " (buf.Length - from + 1) "}")
        SendText(text)
        if LayoutFix.TypedHwnd = hwnd
            LayoutFix.Typed .= " " conv
        LayoutFix.SwitchLayout(hwnd, dst)
        LayoutFix.Log(Format("{}: {} chars {} {}", what, to - from + 1, LayoutFix.Direction(src, dst), where))
    }

    ; A selection: the layout it was typed in, the one it was meant for, and the converted text.
    static Direct(text, hwnd) {
        L := LayoutFix.Layouts, win := LayoutFix.LayoutOf(hwnd)
        src := L.Source(text, win), dst := L.Target(src, win)
        L.Remember(src)
        return {src: src, dst: dst, conv: L.Text(text, src, dst)}
    }

    static Direction(src, dst) => LayoutSet.Name(src) "->" LayoutSet.Name(dst)

    static ConvertInTerminal(hwnd, where) {
        own := "", uiaOk := true
        try own := PlainSpaces(RTrim(LayoutFix.TerminalSelection(), "`r`n"))
        catch as e {
            uiaOk := false
            LayoutFix.Log("terminal: selection not readable through UI Automation: " e.Message " " where)
        }
        if own != "" {
            ; the terminal's own selection: in place only when it is the end of what was typed just before
            if (LayoutFix.SavedHwnd = hwnd && (t := TailSpan(LayoutFix.Saved, own))) {
                LayoutFix.Buf := LayoutFix.Saved, LayoutFix.Hwnd := hwnd, LayoutFix.Saved := []
                LayoutFix.Retype(t.from, t.to, hwnd, "terminal selection", where)
                LayoutFix.Span := {from: t.from, to: t.to}
                return
            }
            LayoutFix.ToClipboard(own, hwnd, "the terminal selection is not the end of the text typed just before it"
                , "выделение не в конце только что набранного", where)
            return
        }
        sel := PlainSpaces(LayoutFix.FreshCopy(hwnd))
        if sel = "" {
            LayoutFix.Log("pause: nothing typed and nothing selected " where)
            return
        }
        if !uiaOk {
            LayoutFix.ToClipboard(sel, hwnd, "cannot tell whose selection it is", "не удалось прочитать выделение терминала", where)
            return
        }
        if InStr(sel, "`n") || InStr(sel, "`r") {
            LayoutFix.ToClipboard(sel, hwnd, "the selection spans lines", "выделено несколько строк", where)
            return
        }
        typed := LayoutFix.TypedHwnd = hwnd ? LayoutFix.Typed : ""
        if !TypedCovers(sel, typed) {
            words := 0
            for tok in StrSplit(sel, " ")
                words += tok != ""
            LayoutFix.ToClipboard(sel, hwnd, Format("the selection is not text typed in this prompt (words={} missing={}"
                . " typed={} chars, same window={})", words, MissingWords(sel, typed), StrLen(LayoutFix.Typed)
                , LayoutFix.TypedHwnd = hwnd ? "yes" : "no"), "выделен не набранный в этой строке текст", where)
            return
        }
        d := LayoutFix.Direct(sel, hwnd), conv := d.conv
        if conv == sel {
            LayoutFix.Log(Format("cli selection: nothing to convert, {} chars {}", StrLen(sel), where))
            return
        }
        SendInput("{Delete}")  ; claude-code removes the selection inside the prompt and leaves the caret there
        SendText(conv)
        LayoutFix.Buf := [], LayoutFix.Hwnd := hwnd
        loop parse conv
            LayoutFix.Buf.Push([A_LoopField, d.dst])
        LayoutFix.Span := {from: 1, to: LayoutFix.Buf.Length}
        LayoutFix.Typed .= " " conv
        LayoutFix.SwitchLayout(hwnd, d.dst)
        LayoutFix.Log(Format("cli selection: {} chars {} {}", StrLen(sel), LayoutFix.Direction(d.src, d.dst), where))
    }

    ; Text the application copied on its own when a selection was made with the mouse in this window (claude-code
    ; copies on release, through PowerShell, so it may come a second or so later); "" if there is none.
    static FreshCopy(hwnd) {
        d := LayoutFix.Down, u := LayoutFix.Up
        if (!d || !u || d.win != hwnd || LayoutFix.LastKey > d.tick)
            return ""
        while (DllCall("GetClipboardSequenceNumber", "uint") = d.seq && A_TickCount - u.tick < 2500)
            Sleep(20)
        seq := DllCall("GetClipboardSequenceNumber", "uint")
        if (seq = d.seq || seq = LayoutFix.OwnSeq)  ; unchanged, or the last change was this script's own
            return ""
        t0 := A_TickCount
        while (DllCall("GetOpenClipboardWindow", "ptr") && A_TickCount - t0 < 500)
            Sleep(10)
        text := ""
        try text := A_Clipboard
        return text
    }

    ; Not replaceable in place: the converted text goes to the clipboard.
    static ToClipboard(text, hwnd, reason, reasonRu, where) {
        d := LayoutFix.Direct(text, hwnd), conv := d.conv
        if conv == text {
            LayoutFix.Log(Format("terminal: nothing to convert, {} chars {}", StrLen(text), where))
            return
        }
        A_Clipboard := conv
        LayoutFix.OwnSeq := DllCall("GetClipboardSequenceNumber", "uint")
        ToolTip("open-punto-switcher: " reasonRu ".`nИсправленный текст в буфере обмена (Ctrl+V).")
        SetTimer(() => ToolTip(), -4000)
        LayoutFix.SwitchLayout(hwnd, d.dst)  ; to type on after pasting it
        LayoutFix.Log(Format("terminal: {}; {} chars {} put on the clipboard {}", reason, StrLen(text)
            , LayoutFix.Direction(d.src, d.dst), where))
    }

    static UiaObject() {
        if !LayoutFix.Uia
            LayoutFix.Uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
        return LayoutFix.Uia
    }

    ; The selection of the focused terminal control (UI Automation TextPattern): "" when there is none (Windows Terminal
    ; then returns an empty range at the cursor). Throws if the element has no text pattern. `element`: an
    ; IUIAutomationElement pointer to read instead of the focused one (tests), left to the caller to release.
    static TerminalSelection(element := 0) {
        uia := LayoutFix.UiaObject()
        iid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "str", "{32EBA289-3583-42C9-9C59-3B6D9A1E9B6A}", "ptr", iid)  ; IUIAutomationTextPattern
        el := element, pat := 0, arr := 0
        try {
            if !el
                ComCall(8, uia, "ptr*", &el)                           ; GetFocusedElement
            if !el
                throw Error("no focused element")
            ComCall(14, el, "int", 10014, "ptr", iid, "ptr*", &pat)    ; GetCurrentPatternAs(UIA_TextPatternId)
            if !pat
                throw Error("the focused element has no text pattern")
            ComCall(5, pat, "ptr*", &arr)                              ; GetSelection
            n := 0, text := ""
            ComCall(3, arr, "int*", &n)                                ; get_Length
            loop n {
                rng := 0, bstr := 0
                ComCall(4, arr, "int", A_Index - 1, "ptr*", &rng)      ; GetElement
                try {
                    ComCall(12, rng, "int", -1, "ptr*", &bstr)         ; GetText
                    if bstr
                        text .= StrGet(bstr, "UTF-16")
                } finally {
                    if bstr
                        DllCall("oleaut32\SysFreeString", "ptr", bstr)
                    if rng
                        ObjRelease(rng)
                }
            }
            return text
        } finally {
            for p in [arr, pat, el != element ? el : 0]
                if p
                    ObjRelease(p)
        }
    }

    static ConvertSelection(hwnd, where) {
        saved := ClipboardAll()
        seq := DllCall("GetClipboardSequenceNumber", "uint")
        SendInput("^{Insert}")
        t0 := A_TickCount
        while (DllCall("GetClipboardSequenceNumber", "uint") = seq && A_TickCount - t0 < 600)
            Sleep(10)
        if DllCall("GetClipboardSequenceNumber", "uint") = seq {
            LayoutFix.Log("pause: no selection " where)
            return
        }
        while (DllCall("GetOpenClipboardWindow", "ptr") && A_TickCount - t0 < 1000)
            Sleep(10)
        text := ""
        try text := A_Clipboard
        if (text = "" || LayoutFix.IsEmptySelectionCopy()) {
            LayoutFix.Restore(saved)
            LayoutFix.Log(Format("pause: no selection, the copy held {} {}", text = "" ? "no text" : "a whole line", where))
            return
        }
        d := LayoutFix.Direct(text, hwnd), conv := d.conv
        if conv == text {
            LayoutFix.Restore(saved)
            LayoutFix.Log(Format("selection: nothing to convert, {} chars {}", StrLen(text), where))
            return
        }
        pasted := LayoutFix.Paste(conv, hwnd)
        LayoutFix.Restore(saved)
        if pasted {
            ; The caret stays at the end of the pasted text. A single line is remembered as typed in the other layout:
            ; Pause right away converts it back (Backspace over it and retype), typing on extends it.
            if !(InStr(conv, "`n") || InStr(conv, "`r")) {
                LayoutFix.Buf := [], LayoutFix.Hwnd := hwnd
                loop parse conv
                    LayoutFix.Buf.Push([A_LoopField, d.dst])
                LayoutFix.Span := {from: 1, to: LayoutFix.Buf.Length}
            }
            LayoutFix.SwitchLayout(hwnd, d.dst)
        }
        readers := ""
        for pid in LayoutFix.Renders
            readers .= (readers = "" ? "" : ",") LayoutFix.ProcName(pid)
        LayoutFix.Log(Format("selection: {} chars {} pasted={} read by={} {}", StrLen(text), LayoutFix.Direction(d.src, d.dst)
            , pasted ? "yes" : "TIMEOUT", readers = "" ? "-" : readers, where))
    }

    static ProcName(pid) {
        if !pid
            return "pid0"
        try return ProcessGetName(pid)
        return "pid" pid
    }

    ; VS Code copies the whole line when nothing is selected and marks it isFromEmptySelection.
    static IsEmptySelectionCopy() {
        found := false
        for name in ["vscode-editor-data", "Chromium Web Custom MIME Data Format"] {
            fmt := DllCall("RegisterClipboardFormatW", "str", name, "uint")
            if !DllCall("IsClipboardFormatAvailable", "uint", fmt)
                continue
            if !DllCall("OpenClipboard", "ptr", A_ScriptHwnd)
                return false
            h := DllCall("GetClipboardData", "uint", fmt, "ptr")
            if h && (p := DllCall("GlobalLock", "ptr", h, "ptr")) {
                size := DllCall("GlobalSize", "ptr", h, "uptr")
                s8 := StrGet(p, size, "UTF-8"), s16 := StrGet(p, size // 2, "UTF-16")
                found := InStr(s8, '"isFromEmptySelection":true') || InStr(s16, '"isFromEmptySelection":true')
                DllCall("GlobalUnlock", "ptr", h)
            }
            DllCall("CloseClipboard")
            if found
                return true
        }
        return false
    }

    ; Paste through the clipboard with delayed rendering: the text is handed over when an application asks for it,
    ; so the old clipboard is put back only after the target has read the new text. Marked so that the Windows
    ; clipboard history and clipboard managers skip it.
    static Paste(text, hwnd) {
        LayoutFix.Pending := text, LayoutFix.Renders := []
        if !DllCall("OpenClipboard", "ptr", A_ScriptHwnd)
            return false
        DllCall("EmptyClipboard")
        DllCall("SetClipboardData", "uint", 13, "ptr", 0)  ; CF_UNICODETEXT, rendered on request
        for name, value in Map("ExcludeClipboardContentFromMonitorProcessing", 0, "Clipboard Viewer Ignore", 0
            , "CanIncludeInClipboardHistory", 0, "CanUploadToCloudClipboard", 0)
            DllCall("SetClipboardData", "uint", DllCall("RegisterClipboardFormatW", "str", name, "uint")
                , "ptr", LayoutFix.DwordGlobal(value))
        DllCall("CloseClipboard")
        targetPid := WinGetPID(hwnd)
        SendInput("+{Insert}")
        t0 := A_TickCount
        while A_TickCount - t0 < 2000 {
            for pid in LayoutFix.Renders
                if (pid = targetPid || pid = 0) {
                    Sleep(30)
                    return true
                }
            Sleep(10)
        }
        return false
    }

    static OnRenderFormat(fmt, hwnd) {
        if (hwnd != A_ScriptHwnd || fmt != 13)
            return
        pid := 0
        if (opener := DllCall("GetOpenClipboardWindow", "ptr"))
            DllCall("GetWindowThreadProcessId", "ptr", opener, "uint*", &pid)
        DllCall("SetClipboardData", "uint", 13, "ptr", LayoutFix.TextGlobal(LayoutFix.Pending))
        LayoutFix.Renders.Push(pid)
        return 0
    }

    static OnRenderAll(hwnd) {
        if hwnd != A_ScriptHwnd
            return
        if DllCall("OpenClipboard", "ptr", A_ScriptHwnd) {
            DllCall("SetClipboardData", "uint", 13, "ptr", LayoutFix.TextGlobal(LayoutFix.Pending))
            DllCall("CloseClipboard")
        }
        return 0
    }

    static TextGlobal(text) {
        bytes := (StrLen(text) + 1) * 2
        h := DllCall("GlobalAlloc", "uint", 0x42, "uptr", bytes, "ptr")
        p := DllCall("GlobalLock", "ptr", h, "ptr")
        StrPut(text, p, "UTF-16")
        DllCall("GlobalUnlock", "ptr", h)
        return h
    }

    static DwordGlobal(value) {
        h := DllCall("GlobalAlloc", "uint", 0x42, "uptr", 4, "ptr")
        p := DllCall("GlobalLock", "ptr", h, "ptr")
        NumPut("uint", value, p)
        DllCall("GlobalUnlock", "ptr", h)
        return h
    }

    static Restore(saved) {
        try {
            if saved.Size
                A_Clipboard := saved
            else
                A_Clipboard := ""
        } catch as e
            LayoutFix.Log("clipboard restore failed: " e.Message)
    }

    ; WM_INPUTLANGCHANGEREQUEST to the focused control (or the window): the layout of that window's thread, which is
    ; the system layout while the window is in the foreground. Checked: not switched within 500 ms, the request goes
    ; to the top-level window too, and a failure is logged.
    static SwitchLayout(hwnd, hkl) {
        target := hwnd
        try {
            if (focus := ControlGetFocus(hwnd))
                target := focus
        }
        targets := target = hwnd ? [hwnd] : [target, hwnd]
        for t in targets {
            DllCall("PostMessageW", "ptr", t, "uint", 0x50, "ptr", 0, "ptr", hkl)
            t0 := A_TickCount
            while A_TickCount - t0 < 500 {
                if (LayoutFix.LayoutOf(hwnd) & 0xFFFF) = (hkl & 0xFFFF)
                    return true
                Sleep(15)
            }
        }
        LayoutFix.Log(Format("layout: switch to {:#x} not confirmed, still {:#x}", hkl, LayoutFix.LayoutOf(hwnd)))
        return false
    }

    ; Events only: lengths, direction, window and process names, never the text itself.
    static Log(msg) {
        if LayoutFix.LogPath = ""
            return
        try {
            if (FileExist(LayoutFix.LogPath) && FileGetSize(LayoutFix.LogPath) > 512 * 1024)
                FileMove(LayoutFix.LogPath, LayoutFix.LogPath ".1", true)
            FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") " " msg "`n", LayoutFix.LogPath, "UTF-8")
        }
    }
}
