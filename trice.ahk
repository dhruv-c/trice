#Requires AutoHotkey v2.0
#SingleInstance Force

; Trice: drag a rectangle, then copy it or save it as a PNG.
; ("In a trice" means in an instant.)
;
;   Win + right-drag    select a region
;   Left-click          copy the region to the clipboard
;   Save                save the region as a PNG
;   X, Esc, right-click cancel
;
; Tray icon > "Copy on release" (off as shipped) copies as soon as the drag
; ends, with no click and no bar. The "Copied" note then has a Save part.
;
; Win + right-click without a drag still reaches the program under the mouse.
; Plain right-click and right-drag are never touched.
;
; The trigger is the one line marked TRIGGER below. Choices:
;   #RButton   Win + right-drag (as shipped; nothing else is known to use it)
;   ^RButton   Ctrl + right-drag (clashes: Blender lasso select, crouch-and-aim
;              in games, zoom or pan in some 3D and CAD programs)
;   XButton1   drag with a side button, mouse only (XButton2 is the other one)
;   RButton    plain right-drag, mouse only. This takes right-drag away from
;              every program, so list the ones that need it (3D and CAD
;              viewports, games) under "TriceOff" below.
; To switch the script off inside a program, add a GroupAdd line for it.

;@Ahk2Exe-SetName Trice
;@Ahk2Exe-SetDescription Trice screenshot tool
;@Ahk2Exe-SetVersion 0.1.0
;@Ahk2Exe-SetCopyright MIT licence

CoordMode "Mouse", "Screen"
DetectHiddenWindows True
; Per-monitor DPI awareness, so mouse and capture coordinates are true pixels.
try DllCall("SetThreadDpiAwarenessContext", "ptr", -3, "ptr")

; Programs where the script should stay out of the way. None are needed for
; Win + right-drag. To add one, copy this line without the semicolon:
; GroupAdd "TriceOff", "ahk_exe blender.exe"

global APP_NAME := "Trice"
global VERSION  := "0.1.0"
global STARTUP_DIR := A_Startup   ; where the "Start with Windows" shortcut goes
global SETTINGS_FILE := A_AppData "\Trice\settings.ini"   ; exists only while "Copy on release" is ticked

; ---------- look ----------
; The selection follows macOS: a neutral grey shade with a hairline border,
; and a crosshair pointer while dragging.
global FRAME_COLOR := "FFFFFF"    ; selection outline
global FRAME_PX    := 1           ; its thickness at 100% scaling
global FILL_COLOR  := "808080"    ; shade inside the selection
global FILL_ALPHA  := 64          ; how strong the shade is: 0 = none, 255 = solid
global CROSSHAIR   := true        ; crosshair pointer while dragging
global BAR_BG      := "1F1F1F"    ; bar and confirmation background
global BAR_EDGE    := 0x3D3D3D    ; their 1 px edge (Windows 11)
global TEXT_MAIN   := "F2F2F2"
global TEXT_SOFT   := "ABABAB"
global DIVIDER     := "3D3D3D"
global HINT_TEXT   := "Click to copy"
global CORNERS     := 2           ; 2 = round, 3 = slightly round with a lighter shadow
global SHOW_IN_RECORDINGS := false   ; true lets screen recorders see the outline, bar and notes (for a demo video);
                                    ; Trice's own screenshots leave them out either way

global copyOnRelease := ReadCopyOnRelease()
global state := "idle"   ; "idle" | "pending"
global sel := {x: 0, y: 0, w: 0, h: 0}
; The outline's four thin windows, the shade and the bar are built once, at startup,
; and then only moved, shown and hidden. Nothing is rebuilt per drag.
global edges := []
global edgesRaised := false
global coverGui := ""
global barGui := ""
global barW := 0
global barH := 0
global barClickables := Map()
global toastGui := ""
global noteBmp := 0        ; the picture the note's Save part would write; the note owns it
global noteSaveHwnd := 0

; Tray icon: the logo, when the assets folder sits beside this file.
; Without it the tool still works and shows AutoHotkey's own icon.
SplitPath A_LineFile, , &scriptFolder
if FileExist(scriptFolder "\assets\trice.ico")
    TraySetIcon scriptFolder "\assets\trice.ico"

; Tray: one line of instruction, two tick-boxes and a way out.
A_IconTip := APP_NAME " " VERSION " - Win + right-drag"
A_TrayMenu.Delete()
A_TrayMenu.Add("Win + right-drag to capture", (*) => 0)
A_TrayMenu.Disable("Win + right-drag to capture")
A_TrayMenu.Add()
A_TrayMenu.Add("Copy on release", ToggleCopyOnRelease)
A_TrayMenu.Add("Start with Windows", ToggleStartup)
A_TrayMenu.Add("Exit", (*) => ExitApp())
UpdateCopyOnReleaseTick()
UpdateStartupTick()

; Hand cursor over the bar's clickable parts.
OnMessage 0x0020, OnSetCursor

; Build the outline and the bar now, hidden, so even the first drag is instant.
BuildEdges()
BuildCover()
BuildBar()

; These come first so that, while a selection is waiting, they win over the
; trigger even when the trigger is plain RButton.
;
; A left-click anywhere except on the bar copies the selection.
; Clicks on the bar are left alone, so its own parts work normally.
#HotIf state = "pending" && !MouseOverBar()
LButton::CopySelection()

#HotIf state = "pending"
RButton::ClearSelection()
Esc::ClearSelection()

#HotIf !WinActive("ahk_group TriceOff")
#RButton::BeginSelection()   ; TRIGGER
#HotIf

BeginSelection() {
    global state, sel
    static clickNames := Map("LButton", "Left", "RButton", "Right", "MButton", "Middle",
        "XButton1", "X1", "XButton2", "X2")
    ; The mouse button in the trigger, without its modifiers: "#RButton" -> "RButton"
    button := RegExReplace(A_ThisHotkey, "^[~*$^!+#<>]+")

    if (state = "pending")
        ClearSelection()

    MouseGetPos &x1, &y1
    dragged := false
    lastX := x1, lastY := y1

    ; "finally" makes sure the pointer cover is taken away whatever happens.
    try {
        while GetKeyState(button, "P") {
            MouseGetPos &x2, &y2
            if (!dragged && Sqrt((x2 - x1)**2 + (y2 - y1)**2) >= 8) {
                dragged := true
                HideToast()
                ShowCover()
            }
            ; Redraw only when the mouse has actually moved.
            if (dragged && (x2 != lastX || y2 != lastY)) {
                lastX := x2, lastY := y2
                sel.x := Min(x1, x2)
                sel.y := Min(y1, y2)
                sel.w := Abs(x2 - x1)
                sel.h := Abs(y2 - y1)
                ShowSelection(sel.x, sel.y, sel.w, sel.h)
            }
            Sleep 10
        }
    } finally {
        HideCover()
    }

    if (dragged && sel.w >= 4 && sel.h >= 4) {
        FinishSelection()
    } else {
        ClearSelection()
        ; Not a drag: hand the click on. Any modifier is still held, so the
        ; program under the mouse gets the click it would have had anyway.
        if (!dragged && clickNames.Has(button))
            Click clickNames[button]
    }
}

; The drag is over: wait for a click, or copy at once if that is switched on.
FinishSelection() {
    global state, sel
    if (copyOnRelease) {
        CopySelection()
        return
    }
    state := "pending"
    ShowBar(sel.x, sel.y, sel.w, sel.h)
}

MouseOverBar() {
    global barGui
    if !IsObject(barGui)
        return false
    MouseGetPos , , &hwnd
    return hwnd = barGui.Hwnd
}

OnSetCursor(wParam, lParam, msg, hwnd) {
    global barClickables, coverGui
    if (IsObject(coverGui) && hwnd = coverGui.Hwnd) {
        ; IDC_CROSS
        DllCall("user32\SetCursor", "ptr", DllCall("user32\LoadCursorW", "ptr", 0, "ptr", 32515, "ptr"))
        return true
    }
    if (barClickables.Has(wParam) || (noteSaveHwnd && wParam = noteSaveHwnd)) {
        ; IDC_HAND
        DllCall("user32\SetCursor", "ptr", DllCall("user32\LoadCursorW", "ptr", 0, "ptr", 32649, "ptr"))
        return true
    }
}

; ---------- selection: a thin outline with a light shade inside ----------
; The outline is four thin windows just outside the selection, and the shade
; is one see-through window over it. Neither appears in the capture.

ShowSelection(x, y, w, h) {
    global edges, edgesRaised
    if (edges.Length = 0)
        BuildEdges()
    w := Max(w, 1)
    h := Max(h, 1)
    t := Max(1, Round(FRAME_PX * A_ScreenDPI / 96))
    ; top, bottom, left, right, then the shade
    rects := [[x - t, y - t, w + 2 * t, t], [x - t, y + h, w + 2 * t, t], [x - t, y, t, h], [x + w, y, t, h]]
    if (FILL_ALPHA > 0)
        rects.Push([x, y, w, h])

    ; 0x250: don't activate, show. On the first move of a selection the
    ; outline is also raised above every other always-on-top window (-1);
    ; after that it only moves (0x4: keep z-order).
    flags := edgesRaised ? 0x254 : 0x250
    edgesRaised := true

    ; Move them in one batch so the outline and shade never tear apart.
    batch := DllCall("user32\BeginDeferWindowPos", "int", rects.Length, "ptr")
    for i, r in rects {
        if (!batch)
            break
        batch := DllCall("user32\DeferWindowPos", "ptr", batch, "ptr", edges[i].Hwnd, "ptr", -1,
            "int", r[1], "int", r[2], "int", r[3], "int", r[4], "uint", flags, "ptr")
    }
    if (batch && DllCall("user32\EndDeferWindowPos", "ptr", batch))
        return
    for i, r in rects
        DllCall("user32\SetWindowPos", "ptr", edges[i].Hwnd, "ptr", -1,
            "int", r[1], "int", r[2], "int", r[3], "int", r[4], "uint", flags)
}

BuildEdges() {
    global edges
    ; Windows 1-4 are the outline, window 5 is the shade.
    Loop 5 {
        isShade := (A_Index = 5)
        ; -DPIScale: sizes are true pixels, so the outline matches the
        ; capture at any display scaling. E0x08000020: click-through, and
        ; never takes focus from the program being captured.
        edge := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000020 -DPIScale")
        edge.BackColor := isShade ? FILL_COLOR : FRAME_COLOR
        WinSetTransparent isShade ? FILL_ALPHA : 255, edge
        HideFromCapture(edge.Hwnd)
        edge.Show("Hide NA x0 y0 w2 h2")
        edges.Push(edge)
    }
}

; ---------- start with Windows ----------
; A shortcut in the user's own Startup folder: no admin rights, no registry,
; and deleting the shortcut undoes it.

StartupLink() {
    return STARTUP_DIR "\" APP_NAME ".lnk"
}

ToggleStartup(*) {
    link := StartupLink()
    try {
        if FileExist(link)
            FileDelete link
        else if A_IsCompiled
            FileCreateShortcut A_ScriptFullPath, link, A_ScriptDir, , APP_NAME
        else
            FileCreateShortcut A_AhkPath, link, A_ScriptDir, '"' A_ScriptFullPath '"', APP_NAME
    } catch as err {
        MsgBox("Could not change the start-up setting:`n" err.Message, APP_NAME, "Icon!")
    }
    UpdateStartupTick()
}

UpdateStartupTick() {
    if FileExist(StartupLink())
        A_TrayMenu.Check("Start with Windows")
    else
        A_TrayMenu.Uncheck("Start with Windows")
}

; ---------- copy on release ----------
; Off unless ticked in the tray menu: with it on, every finished drag replaces
; what is on the clipboard. The settings file is there only while it is on.

ReadCopyOnRelease() {
    try return IniRead(SETTINGS_FILE, "Trice", "CopyOnRelease", "0") = "1"
    return false
}

ToggleCopyOnRelease(*) {
    global copyOnRelease
    SplitPath SETTINGS_FILE, , &folder
    try {
        if (copyOnRelease) {
            if FileExist(SETTINGS_FILE)
                FileDelete SETTINGS_FILE
            try DirDelete folder   ; only succeeds when the folder is empty
        } else {
            DirCreate folder
            IniWrite "1", SETTINGS_FILE, "Trice", "CopyOnRelease"
        }
        copyOnRelease := !copyOnRelease
    } catch as err {
        MsgBox("Could not change the copy setting:`n" err.Message, APP_NAME, "Icon!")
    }
    UpdateCopyOnReleaseTick()
}

UpdateCopyOnReleaseTick() {
    if (copyOnRelease)
        A_TrayMenu.Check("Copy on release")
    else
        A_TrayMenu.Uncheck("Copy on release")
}

; ---------- crosshair pointer while dragging ----------
; The pointer's shape belongs to whichever window is under it, so for the
; length of the drag an invisible window covers the desktop and asks for a
; crosshair. It is one fixed window: it is not redrawn as the mouse moves.

BuildCover() {
    global coverGui
    if (!CROSSHAIR)
        return
    coverGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale")
    coverGui.BackColor := "000000"
    WinSetTransparent 1, coverGui   ; as good as invisible, but still under the pointer
    HideFromCapture(coverGui.Hwnd)
    coverGui.Show("Hide NA x0 y0 w2 h2")
}

ShowCover() {
    global coverGui
    if !IsObject(coverGui)
        return
    ; The whole desktop, across all monitors; raised to the front, not activated.
    DllCall("user32\SetWindowPos", "ptr", coverGui.Hwnd, "ptr", -1,
        "int", SysGet(76), "int", SysGet(77), "int", SysGet(78), "int", SysGet(79), "uint", 0x250)
}

HideCover() {
    global coverGui
    if IsObject(coverGui)
        coverGui.Hide()
}

; ---------- bar: "Click to copy | Save  X" ----------

BuildBar() {
    global barGui, barW, barH, barClickables
    scale := A_ScreenDPI / 96
    barH := Round(32 * scale)
    pad := Round(12 * scale)
    lineW := Max(1, Round(scale))
    lineInset := Round(9 * scale)

    ; E0x08000000: clicking the bar never takes focus from the program
    ; being captured, so it is captured exactly as it looked.
    barGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale")
    barGui.BackColor := BAR_BG
    barGui.MarginX := 0
    barGui.MarginY := 0

    ; 0x200 centres the text vertically; each part is then stretched to the
    ; full height of the bar so it is easy to hit.
    barGui.SetFont("s9 q5 c" TEXT_SOFT, "Segoe UI")
    hintPart := barGui.Add("Text", "x0 y0 Center 0x200", HINT_TEXT)
    barGui.SetFont("c" TEXT_MAIN)
    savePart := barGui.Add("Text", "x0 y0 Center 0x200", "Save")
    barGui.SetFont("s8 q4 c" TEXT_SOFT, "Segoe MDL2 Assets")   ; q4: plain grey smoothing, no colour fringe
    closePart := barGui.Add("Text", "x0 y0 Center 0x200", Chr(0xE711))   ; close glyph

    cx := PlacePart(hintPart, 0, pad, barH)
    barGui.Add("Text", "x" cx " y" lineInset " w" lineW " h" (barH - 2 * lineInset) " Background" DIVIDER)
    cx += lineW
    cx := PlacePart(savePart, cx, pad, barH)
    cx := PlacePart(closePart, cx - Round(4 * scale), pad, barH)
    barW := cx

    hintPart.OnEvent("Click", (*) => CopySelection())
    savePart.OnEvent("Click", SaveSelection)
    closePart.OnEvent("Click", (*) => ClearSelection())
    barClickables := Map(hintPart.Hwnd, 1, savePart.Hwnd, 1, closePart.Hwnd, 1)

    RoundWindow(barGui.Hwnd)
    HideFromCapture(barGui.Hwnd)
}

ShowBar(x, y, w, h) {
    global barGui, barW, barH
    if !IsObject(barGui)
        BuildBar()
    PlaceUnder(x, y, w, h, barW, barH, &bx, &by)
    barGui.Show("NA x" bx " y" by " w" barW " h" barH)
}

; Stretches a text part to the bar's height with padding either side.
; Returns the x where the next part starts.
PlacePart(ctrl, x, pad, barH) {
    ctrl.GetPos(, , &textW)
    ctrl.Move(x, 0, textW + 2 * pad, barH)
    return x + textW + 2 * pad
}

; Where a bar of bw x bh goes: under the selection's bottom-right corner,
; inside it when there is no room below, and always on the same monitor.
PlaceUnder(x, y, w, h, bw, bh, &bx, &by) {
    gap := Round(8 * A_ScreenDPI / 96)
    GetWorkAreaAt(x + w - 1, y + h - 1, &waL, &waT, &waR, &waB)
    bx := x + w - bw
    by := y + h + gap
    if (by + bh > waB)
        by := y + h - bh - gap
    bx := Max(waL, Min(bx, waR - bw))
    by := Max(waT, Min(by, waB - bh))
}

GetWorkAreaAt(px, py, &L, &T, &R, &B) {
    Loop MonitorGetCount() {
        MonitorGet A_Index, &mL, &mT, &mR, &mB
        if (px >= mL && px < mR && py >= mT && py < mB) {
            MonitorGetWorkArea A_Index, &L, &T, &R, &B
            return
        }
    }
    MonitorGetWorkArea , &L, &T, &R, &B
}

; Rounded corners and a quiet edge (Windows 11; ignored on older Windows).
RoundWindow(hwnd) {
    try {
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "uint", 33, "int*", CORNERS, "uint", 4)    ; corner style
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "uint", 34, "uint*", BgrOf(BAR_EDGE), "uint", 4)   ; edge colour
    }
}

BgrOf(rgb) {
    return ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | ((rgb >> 16) & 0xFF)
}

; ---------- confirmation: a small note where the bar was, gone in a second ----------
; Given a picture (saveBmp), the note also has a Save part and stays for a few
; seconds, or for as long as the pointer is on it. The note then owns the
; picture and frees it.

Notify(text, x, y, w, h, saveBmp := 0) {
    global toastGui, noteBmp, noteSaveHwnd
    HideToast()
    noteBmp := saveBmp

    scale := A_ScreenDPI / 96
    noteH := Round(32 * scale)
    pad := Round(14 * scale)

    toastGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale")
    toastGui.BackColor := BAR_BG
    toastGui.MarginX := 0
    toastGui.MarginY := 0
    toastGui.SetFont("s9 q5 c" (saveBmp ? TEXT_SOFT : TEXT_MAIN), "Segoe UI")
    part := toastGui.Add("Text", "x0 y0 Center 0x200", text)
    noteW := PlacePart(part, 0, pad, noteH)
    if (saveBmp) {
        lineW := Max(1, Round(scale))
        lineInset := Round(9 * scale)
        toastGui.SetFont("c" TEXT_MAIN)
        savePart := toastGui.Add("Text", "x0 y0 Center 0x200", "Save")
        toastGui.Add("Text", "x" noteW " y" lineInset " w" lineW " h" (noteH - 2 * lineInset) " Background" DIVIDER)
        noteW := PlacePart(savePart, noteW + lineW, pad, noteH)
        savePart.OnEvent("Click", SaveFromNote)
        noteSaveHwnd := savePart.Hwnd
    }

    RoundWindow(toastGui.Hwnd)
    HideFromCapture(toastGui.Hwnd)
    PlaceUnder(x, y, w, h, noteW, noteH, &nx, &ny)
    toastGui.Show("NA x" nx " y" ny " w" noteW " h" noteH)
    SetTimer NoteTimeout, saveBmp ? -4000 : -900
}

NoteTimeout() {
    if (noteBmp && IsObject(toastGui)) {
        MouseGetPos , , &hwnd
        if (hwnd = toastGui.Hwnd) {
            SetTimer NoteTimeout, -500
            return
        }
    }
    HideToast()
}

HideToast() {
    global toastGui, noteBmp, noteSaveHwnd
    SetTimer NoteTimeout, 0
    noteSaveHwnd := 0
    if IsObject(toastGui) {
        toastGui.Destroy()
        toastGui := ""
    }
    if (noteBmp) {
        DllCall("gdi32\DeleteObject", "ptr", noteBmp)
        noteBmp := 0
    }
}

; Save on the "Copied" note: writes the very picture that was copied.
SaveFromNote(*) {
    global noteBmp
    if (!noteBmp || !IsObject(toastGui))
        return
    hBmp := noteBmp
    noteBmp := 0   ; taken over from the note, so hiding it doesn't free the picture
    toastGui.GetPos(&nx, &ny, &nw, &nh)
    HideToast()
    gap := Round(8 * A_ScreenDPI / 96)
    SaveBitmap(hBmp, nx, ny - gap - 1, nw, 1)   ; so "Saved" appears where this note was
}

; ---------- actions ----------

CopySelection() {
    global sel
    x := sel.x, y := sel.y, w := sel.w, h := sel.h
    ClearSelection()
    WaitForRepaint()
    hBmp := CaptureRegionHBitmap(x, y, w, h)
    if (!hBmp) {
        Notify("Capture failed", x, y, w, h)
        return
    }
    ; Windows owns the picture once it is on the clipboard, so Save needs its own copy.
    spare := copyOnRelease ? DllCall("user32\CopyImage", "ptr", hBmp, "uint", 0, "int", 0, "int", 0, "uint", 0, "ptr") : 0
    if CopyHBitmapToClipboard(hBmp) {
        Notify("Copied", x, y, w, h, spare)
        return
    }
    if (spare)
        DllCall("gdi32\DeleteObject", "ptr", spare)
    Notify("Clipboard busy, not copied", x, y, w, h)
}

SaveSelection(*) {
    global sel
    x := sel.x, y := sel.y, w := sel.w, h := sel.h
    ClearSelection()
    WaitForRepaint()
    ; Capture before the Save dialog opens, so the dialog can't change or
    ; cover what was selected.
    hBmp := CaptureRegionHBitmap(x, y, w, h)
    if (!hBmp) {
        Notify("Capture failed", x, y, w, h)
        return
    }
    SaveBitmap(hBmp, x, y, w, h)
}

; Asks where to save the picture, writes it and frees it. The note goes under x, y, w, h.
SaveBitmap(hBmp, x, y, w, h) {
    defaultName := "screenshot " FormatTime(, "yyyy-MM-dd HHmmss") ".png"
    outPath := FileSelect("S16", defaultName, "Save screenshot", "PNG image (*.png)")
    if (outPath != "") {
        if !RegExMatch(outPath, "i)\.png$")
            outPath .= ".png"
        if SaveHBitmapAsPng(hBmp, outPath)
            Notify("Saved", x, y, w, h)
        else
            MsgBox("Could not save the screenshot to:`n" outPath, APP_NAME, "Icon!")
    }
    DllCall("gdi32\DeleteObject", "ptr", hBmp)
}

; Hides the outline and the bar. They are kept for the next selection.
ClearSelection() {
    global state, sel, edges, edgesRaised, barGui
    state := "idle"
    edgesRaised := false
    HideCover()
    sel.w := 0
    sel.h := 0
    if IsObject(barGui)
        barGui.Hide()
    for edge in edges
        edge.Hide()
}

; Keeps the script's own windows out of screen captures (Windows 10 2004 and
; later). On older Windows the call fails and WaitForRepaint covers for it.
HideFromCapture(hwnd) {
    if SHOW_IN_RECORDINGS
        return
    try DllCall("user32\SetWindowDisplayAffinity", "ptr", hwnd, "uint", 0x11)
}

; Waits until the screen has been redrawn without the selection.
WaitForRepaint() {
    try {
        DllCall("dwmapi\DwmFlush")
        DllCall("dwmapi\DwmFlush")
    }
    Sleep 30
}

CaptureRegionHBitmap(x, y, w, h) {
    if (w < 1 || h < 1)
        return 0
    hdcScreen := DllCall("user32\GetDC", "ptr", 0, "ptr")
    hdcMem := DllCall("gdi32\CreateCompatibleDC", "ptr", hdcScreen, "ptr")
    hBmp := DllCall("gdi32\CreateCompatibleBitmap", "ptr", hdcScreen, "int", w, "int", h, "ptr")
    if (hBmp) {
        hOld := DllCall("gdi32\SelectObject", "ptr", hdcMem, "ptr", hBmp, "ptr")
        ok := DllCall("gdi32\BitBlt", "ptr", hdcMem, "int", 0, "int", 0, "int", w, "int", h,
            "ptr", hdcScreen, "int", x, "int", y, "uint", 0x00CC0020)
        DllCall("gdi32\SelectObject", "ptr", hdcMem, "ptr", hOld, "ptr")
        if (!ok) {
            DllCall("gdi32\DeleteObject", "ptr", hBmp)
            hBmp := 0
        }
    }
    DllCall("gdi32\DeleteDC", "ptr", hdcMem)
    DllCall("user32\ReleaseDC", "ptr", 0, "ptr", hdcScreen)
    return hBmp
}

; Returns true when the bitmap is on the clipboard. The bitmap is freed here
; on failure; on success Windows owns it.
CopyHBitmapToClipboard(hBmp) {
    opened := false
    Loop 10 {
        ; Open with the script's own window as owner: with no owner,
        ; SetClipboardData is documented as liable to fail.
        if DllCall("user32\OpenClipboard", "ptr", A_ScriptHwnd) {
            opened := true
            break
        }
        Sleep 20
    }
    if (!opened) {
        DllCall("gdi32\DeleteObject", "ptr", hBmp)
        return false
    }
    DllCall("user32\EmptyClipboard")
    ; CF_BITMAP = 2
    ok := DllCall("user32\SetClipboardData", "uint", 2, "ptr", hBmp, "ptr")
    DllCall("user32\CloseClipboard")
    if (!ok)
        DllCall("gdi32\DeleteObject", "ptr", hBmp)
    return ok != 0
}

; Returns true when the PNG was written.
SaveHBitmapAsPng(hBmp, filePath) {
    hGdip := DllCall("kernel32\LoadLibrary", "str", "gdiplus", "ptr")
    si := Buffer(24, 0)
    NumPut("uint", 1, si, 0)
    pToken := 0
    if DllCall("gdiplus\GdiplusStartup", "ptr*", &pToken, "ptr", si, "ptr", 0) {
        DllCall("kernel32\FreeLibrary", "ptr", hGdip)
        return false
    }

    saved := false
    pBitmap := 0
    DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", hBmp, "ptr", 0, "ptr*", &pBitmap)
    if (pBitmap) {
        ; PNG encoder
        clsid := Buffer(16, 0)
        DllCall("ole32\CLSIDFromString", "wstr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", clsid)
        saved := DllCall("gdiplus\GdipSaveImageToFile", "ptr", pBitmap, "wstr", filePath, "ptr", clsid, "ptr", 0) = 0
        DllCall("gdiplus\GdipDisposeImage", "ptr", pBitmap)
    }

    DllCall("gdiplus\GdiplusShutdown", "ptr", pToken)
    DllCall("kernel32\FreeLibrary", "ptr", hGdip)
    return saved
}
