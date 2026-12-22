#Include "..\trice.ahk"

; Test harness for trice.ahk. Run it with AutoHotkey v2; it calls the tool's
; functions directly, flashes a few windows for about half a minute, and
; writes out\result.txt (one PASS or FAIL per line) plus pictures of the look.
; It cannot press a physical mouse button, so the drag loop itself is not covered.

global outDir := A_ScriptDir "\out"
DirCreate outDir
global logPath := outDir "\result.txt"
global fails := 0
global dialogStage := 0
global dialogTicks := 0
global dialogDefault := ""
global tw := ""
try FileDelete logPath

SetTimer Watchdog, -90000
OnError LogError

savedClip := ClipboardAll()

; The test's own settings file, and the option off, whatever this PC uses.
SETTINGS_FILE := outDir "\settings\settings.ini"
try DirDelete outDir "\settings", true
copyOnRelease := false

X0 := 220, Y0 := 220, W0 := 100, H0 := 100

; ---------- T1: plain capture of a red test window ----------
tw := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale")
tw.BackColor := "FF0000"
tw.Show("NA x200 y200 w300 h200")
WaitForRepaint()
Sleep 400
hb := CaptureRegionHBitmap(X0, Y0, W0, H0)
base := hb ? RgbOfColorref(PixelAt(hb, 50, 50)) : "none"
Check("T1 capture returns a bitmap", hb != 0)
Check("T1 captured pixel is the red test window", base = "255,0,0", "rgb " base)
if hb
    DllCall("gdi32\DeleteObject", "ptr", hb)

; ---------- T2: selection = a thin outline with a light shade, nothing dimmed ----------
EDGE := "255,255,255"
ShowSelection(X0, Y0, W0, H0)
WaitForRepaint()
Sleep 400
WinGetPos &ex, &ey, &ew, &eh, edges[1]
Check("T2 top edge sits 1 px outside the selection", ex = X0 - 1 && ey = Y0 - 1 && ew = W0 + 2 && eh = 1, ex "," ey " " ew "x" eh)
WinGetPos &ex, &ey, &ew, &eh, edges[4]
Check("T2 right edge sits just outside the selection", ex = X0 + W0 && ey = Y0 && ew = 1 && eh = H0, ex "," ey " " ew "x" eh)
Check("T2 outline is excluded from capture", ScreenRgb(X0 - 1, Y0 + 30) = base && ScreenRgb(X0 + 30, Y0 + H0) = base, "left " ScreenRgb(X0 - 1, Y0 + 30) " bottom " ScreenRgb(X0 + 30, Y0 + H0))
WinGetPos &ex, &ey, &ew, &eh, edges[5]
Check("T2 shade covers exactly the selection", ex = X0 && ey = Y0 && ew = W0 && eh = H0, ex "," ey " " ew "x" eh)
Check("T2 shade is excluded from capture", ScreenRgb(X0 + 50, Y0 + 50) = base, "rgb " ScreenRgb(X0 + 50, Y0 + 50))
; made visible to capture, to see what is really drawn
ShowToCapture(true)
WaitForRepaint()
Sleep 300
Check("T2 outline is drawn on all four sides",
    ScreenRgb(X0 - 1, Y0 + 30) = EDGE && ScreenRgb(X0 + W0, Y0 + 30) = EDGE
    && ScreenRgb(X0 + 30, Y0 - 1) = EDGE && ScreenRgb(X0 + 30, Y0 + H0) = EDGE,
    "left " ScreenRgb(X0 - 1, Y0 + 30) " right " ScreenRgb(X0 + W0, Y0 + 30) " top " ScreenRgb(X0 + 30, Y0 - 1) " bottom " ScreenRgb(X0 + 30, Y0 + H0))
Check("T2 outline is 1 px thick, corners joined", ScreenRgb(X0 - 1, Y0 - 1) = EDGE && ScreenRgb(X0 + W0, Y0 + H0) = EDGE && ScreenRgb(X0 - 2, Y0 + 30) = base, "corner " ScreenRgb(X0 - 1, Y0 - 1) " / " ScreenRgb(X0 + W0, Y0 + H0) " beyond " ScreenRgb(X0 - 2, Y0 + 30))
shade := ScreenRgb(X0 + 50, Y0 + 50)
Check("T2 inside the selection is lightly shaded grey, edge to edge", shade = "223,32,32" && ScreenRgb(X0, Y0) = shade && ScreenRgb(X0 + W0 - 1, Y0 + H0 - 1) = shade, "centre " shade " corners " ScreenRgb(X0, Y0) " / " ScreenRgb(X0 + W0 - 1, Y0 + H0 - 1))
Check("T2 nothing is dimmed outside the selection", ScreenRgb(X0 + W0 + 30, Y0 + 30) = base && ScreenRgb(X0 - 10, Y0 + 30) = base, "right " ScreenRgb(X0 + W0 + 30, Y0 + 30) " left " ScreenRgb(X0 - 10, Y0 + 30))
; resize, as during a drag
ShowSelection(X0, Y0, W0 + 60, H0 + 40)
WaitForRepaint()
Sleep 300
Check("T2 outline and shade follow a resize", ScreenRgb(X0 + W0 + 30, Y0 + 30) = shade && ScreenRgb(X0 + W0 + 60, Y0 + 30) = EDGE && ScreenRgb(X0 + W0, Y0 + 30) = shade && ScreenRgb(X0 + W0 + 70, Y0 + 30) = base, "inside " ScreenRgb(X0 + W0 + 30, Y0 + 30) " new edge " ScreenRgb(X0 + W0 + 60, Y0 + 30) " old edge " ScreenRgb(X0 + W0, Y0 + 30))
ShowToCapture(false)
ClearSelection()
Check("T2 ClearSelection hides the outline", !SelVisible())

; ---------- T13: tray icon ----------
Check("T13 tray icon is the logo", InStr(A_IconFile, "\assets\trice.ico") && FileExist(A_IconFile), A_IconFile)

; ---------- T12: Start with Windows (in the test's own folder, not the real one) ----------
STARTUP_DIR := outDir
try FileDelete StartupLink()
ToggleStartup()
lt := "", la := ""
if FileExist(StartupLink())
    FileGetShortcut StartupLink(), &lt, , &la
Check("T12 ticking Start with Windows makes a shortcut that runs this script", lt = A_AhkPath && InStr(la, A_ScriptFullPath), lt " " la)
ToggleStartup()
Check("T12 unticking removes the shortcut", !FileExist(StartupLink()))

; ---------- T11: crosshair cover ----------
ShowCover()
Sleep 200
WinGetPos &cvx, &cvy, &cvw, &cvh, coverGui
Check("T11 pointer cover spans the whole desktop while dragging", Vis(coverGui) && cvx = SysGet(76) && cvy = SysGet(77) && cvw = SysGet(78) && cvh = SysGet(79), cvx "," cvy " " cvw "x" cvh)
Check("T11 cover leaves the screen looking the same", ScreenRgb(X0 + 50, Y0 + 50) = base, "rgb " ScreenRgb(X0 + 50, Y0 + 50))
asked := SendMessage(0x20, coverGui.Hwnd, 1 | (0x200 << 16), , coverGui)
Check("T11 cover asks for the crosshair pointer", asked = 1 && DllCall("user32\GetCursor", "ptr") = DllCall("user32\LoadCursorW", "ptr", 0, "ptr", 32515, "ptr"), "handled " asked)
HideCover()
Check("T11 cover goes away", !Vis(coverGui))
ShowCover()
ClearSelection()
Check("T11 ClearSelection also removes the cover", !Vis(coverGui))

; how long one drag update takes inside the script (not the screen redraw)
freq := 0, c0 := 0, c1 := 0
DllCall("QueryPerformanceFrequency", "int64*", &freq)
DllCall("QueryPerformanceCounter", "int64*", &c0)
Loop 300
    ShowSelection(X0, Y0, 100 + A_Index * 5, 100 + A_Index * 3)
DllCall("QueryPerformanceCounter", "int64*", &c1)
newMs := (c1 - c0) * 1000 / freq / 300
ClearSelection()
firstLook := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale")
firstLook.BackColor := "2B7DE9"
WinSetTransparent 75, firstLook
DllCall("QueryPerformanceCounter", "int64*", &c0)
Loop 300
    firstLook.Show("NA x" X0 " y" Y0 " w" (100 + A_Index * 5) " h" (100 + A_Index * 3))
DllCall("QueryPerformanceCounter", "int64*", &c1)
oldMs := (c1 - c0) * 1000 / freq / 300
firstLook.Destroy()
Report("INFO  one drag update: outline and shade " Round(newMs, 3) " ms; the first version's tinted rectangle " Round(oldMs, 3) " ms")
DllCall("QueryPerformanceCounter", "int64*", &c0)
Loop 50 {
    ShowBar(X0, Y0, W0, H0)
    ClearSelection()
}
DllCall("QueryPerformanceCounter", "int64*", &c1)
Report("INFO  showing the bar: " Round((c1 - c0) * 1000 / freq / 50, 3) " ms")
WaitForRepaint()
Sleep 200

; ---------- T3: bar placement and contents ----------
ShowBar(X0, Y0, W0, H0)
Sleep 200
WinGetPos &bx, &by, &bw, &bh, barGui
Check("T3 bar right edge lines up with the selection", Abs((bx + bw) - (X0 + W0)) <= 2 || bx = 0, "bar " bx "," by " " bw "x" bh)
Check("T3 bar sits 8 px under the selection", by = Y0 + H0 + 8, "by " by)
t1 := ControlGetText("Static1", barGui), t2 := ControlGetText("Static2", barGui)
Check("T3 bar reads: Click to copy | Save | close", t1 = "Click to copy" && t2 = "Save" && Ord(ControlGetText("Static3", barGui)) = 0xE711, t1 " / " t2)
ControlGetPos &p1x, , &p1w, &p1h, "Static1", barGui
ControlGetPos &p2x, , &p2w, , "Static2", barGui
ControlGetPos &p3x, , &p3w, , "Static3", barGui
Check("T3 parts fill the bar left to right without overlap", p1x = 0 && p2x >= p1x + p1w && p3x + p3w = bw && p1h = bh,
    "hint " p1x "+" p1w ", save " p2x "+" p2w ", close " p3x "+" p3w ", bar " bw "x" bh)
MonitorGetWorkArea , &waL, &waT, &waR, &waB
ShowBar(waR - 100, waB - 100, 100, 100)
Sleep 200
WinGetPos &bx, &by, &bw, &bh, barGui
Check("T3 bar stays on screen for a selection in the bottom-right corner",
    bx >= waL && bx + bw <= waR && by >= waT && by + bh <= waB,
    "bar " bx "," by " " bw "x" bh " work area " waL "," waT "-" waR "," waB)

; ---------- T7: MouseOverBar ----------
MouseGetPos &mx, &my
ShowBar(mx - 100 + bw // 2, my - 108 - bh // 2, 100, 100)
Sleep 200
Check("T7 MouseOverBar is true when the bar is under the pointer", MouseOverBar())
ClearSelection()
Check("T7 MouseOverBar is false with no bar", !MouseOverBar())

; ---------- T8: close (X) ----------
sel := {x: X0, y: Y0, w: W0, h: H0}
ShowSelection(X0, Y0, W0, H0)
ShowBar(X0, Y0, W0, H0)
Sleep 200
clipBefore := DllCall("user32\GetClipboardSequenceNumber", "uint")
state := "pending"
ClickPart("Static3")
Loop 20 {
    if (state = "idle")
        break
    Sleep 100
}
Check("T8 X clears the selection", state = "idle" && !SelVisible() && !Vis(barGui))
Sleep 200
Check("T8 X leaves the clipboard alone", DllCall("user32\GetClipboardSequenceNumber", "uint") = clipBefore)

; ---------- T9: clicking the hint copies, then a note confirms ----------
sel := {x: X0, y: Y0, w: W0, h: H0}
ShowSelection(X0, Y0, W0, H0)
ShowBar(X0, Y0, W0, H0)
Sleep 200
clipBefore := DllCall("user32\GetClipboardSequenceNumber", "uint")
state := "pending"
ClickPart("Static1")
Loop 20 {
    if (state = "idle")
        break
    Sleep 100
}
Sleep 150
Check("T9 clicking the hint copies", state = "idle" && DllCall("user32\GetClipboardSequenceNumber", "uint") != clipBefore
    && DllCall("user32\IsClipboardFormatAvailable", "uint", 2) != 0)
noteText := IsObject(toastGui) ? ControlGetText("Static1", toastGui) : "(no note)"
Check("T9 a 'Copied' note appears", noteText = "Copied", noteText)
if IsObject(toastGui) {
    WinGetPos &nx, &ny, &nw, &nh, toastGui
    Check("T9 note sits where the bar was", nx + nw = X0 + W0 && ny = Y0 + H0 + 8, "note " nx "," ny " " nw "x" nh)
}
Sleep 1300
Check("T9 note goes away by itself", !IsObject(toastGui))

; ---------- T4: copy to clipboard (the left-click path) ----------
sel := {x: X0, y: Y0, w: W0, h: H0}
ShowSelection(X0, Y0, W0, H0)
ShowBar(X0, Y0, W0, H0)
state := "pending"
CopySelection()
Check("T4 state is idle after copy", state = "idle")
Check("T4 selection and bar are gone after copy", !SelVisible() && !Vis(barGui))
Check("T4 clipboard holds a bitmap", DllCall("user32\IsClipboardFormatAvailable", "uint", 2) != 0)
cw := 0, ch := 0, cpix := 0
if ClipBitmapInfo(&cw, &ch, &cpix) {
    Check("T4 clipboard bitmap is 100 x 100", cw = W0 && ch = H0, cw "x" ch)
    Check("T4 clipboard bitmap shows the red window, undimmed", RgbOfColorref(cpix) = base, "rgb " RgbOfColorref(cpix))
} else {
    Check("T4 clipboard bitmap could be read", false)
}

; ---------- T14: copy on release (off as shipped) ----------
Check("T14 with no settings file the option is off", !ReadCopyOnRelease())
clipBefore := DllCall("user32\GetClipboardSequenceNumber", "uint")
sel := {x: X0, y: Y0, w: W0, h: H0}
ShowSelection(X0, Y0, W0, H0)
FinishSelection()
Sleep 200
Check("T14 off: ending a drag shows the bar and waits", state = "pending" && Vis(barGui))
Check("T14 off: ending a drag leaves the clipboard alone", DllCall("user32\GetClipboardSequenceNumber", "uint") = clipBefore)
ClearSelection()
ToggleCopyOnRelease()
Check("T14 ticking it is remembered", copyOnRelease && ReadCopyOnRelease())
sel := {x: X0, y: Y0, w: W0, h: H0}
ShowSelection(X0, Y0, W0, H0)
FinishSelection()
Check("T14 on: ending a drag copies at once, with no bar", state = "idle" && !Vis(barGui) && !SelVisible()
    && DllCall("user32\GetClipboardSequenceNumber", "uint") != clipBefore)
Check("T14 on: the note reads Copied | Save", IsObject(toastGui) && ControlGetText("Static1", toastGui) = "Copied" && ControlGetText("Static2", toastGui) = "Save")
Sleep 1500
Check("T14 on: the note is still there after 1.5 s, long enough to reach Save", IsObject(toastGui) && noteBmp != 0)
HideToast()
Check("T14 on: hiding the note lets go of its picture", !IsObject(toastGui) && noteBmp = 0)
ToggleCopyOnRelease()
Check("T14 unticking it removes the settings file and folder", !copyOnRelease && !ReadCopyOnRelease() && !DirExist(outDir "\settings"))

; ---------- T5: PNG writer ----------
hb := CaptureRegionHBitmap(X0, Y0, W0, H0)
direct := outDir "\direct.png"
try FileDelete direct
Check("T5 SaveHBitmapAsPng reports success", SaveHBitmapAsPng(hb, direct))
pw := 0, ph := 0
Check("T5 PNG file is 100 x 100", PngSize(direct, &pw, &ph) && pw = W0 && ph = H0, pw "x" ph)
Check("T5 PNG pixel is red", RgbOfArgb(PngPixel(direct, 50, 50)) = base, "rgb " RgbOfArgb(PngPixel(direct, 50, 50)))
Check("T5 SaveHBitmapAsPng reports failure for a bad path", !SaveHBitmapAsPng(hb, outDir "\no-such-dir\x.png"))
DllCall("gdi32\DeleteObject", "ptr", hb)

; ---------- T6: Save -> dialog -> PNG, captured before the dialog ----------
global viaDialog := outDir "\via-dialog.png"
try FileDelete viaDialog
sel := {x: X0, y: Y0, w: W0, h: H0}
ShowSelection(X0, Y0, W0, H0)
ShowBar(X0, Y0, W0, H0)
state := "pending"
SetTimer DriveDialog, 250
route := "a click on Save"
ClickPart("Static2")
Loop 30 {
    if (dialogStage > 0)
        break
    Sleep 100
}
if (dialogStage = 0 && state = "pending") {
    route := "direct call (the simulated click on Save did not fire)"
    SaveSelection()
}
Loop 150 {
    if (FileExist(viaDialog) || dialogStage = 99)
        break
    Sleep 100
}
SetTimer DriveDialog, 0
Sleep 300
if !FileExist(viaDialog) {
    ; Say what happened instead: an error box still open, or a picture saved under another name.
    for hwnd in WinGetList("ahk_class #32770 ahk_pid " ProcessExist())
        Report("INFO  open box: " WinGetTitle(hwnd) " | " StrReplace(WinGetText(hwnd), "`r`n", " / "))
    for folder in [outDir, A_ScriptDir, A_WorkingDir, A_MyDocuments, A_MyDocuments "\..\Pictures", A_Desktop]
        Loop Files folder "\*.png"
            if (DateDiff(A_Now, A_LoopFileTimeModified, "Minutes") < 2)
                Report("INFO  recent picture: " A_LoopFileFullPath)
}
Check("T6 Save flow ran via " route, InStr(route, "click on Save") = 3)
Check("T6 Save dialog appeared", dialogStage >= 1, "stage " dialogStage)
; Windows hides ".png" in the box unless "File name extensions" is switched on.
Check("T6 default file name carries date and time", RegExMatch(dialogDefault, "^screenshot \d{4}-\d\d-\d\d \d{6}(\.png)?$"), dialogDefault)
Check("T6 PNG was written through the dialog", FileExist(viaDialog) != "")
if FileExist(viaDialog) {
    pw := 0, ph := 0
    PngSize(viaDialog, &pw, &ph)
    Check("T6 PNG is 100 x 100", pw = W0 && ph = H0, pw "x" ph)
    ; The red window was hidden as soon as the dialog appeared, so a red pixel
    ; means the capture was taken before the dialog.
    Check("T6 capture was taken before the dialog opened", RgbOfArgb(PngPixel(viaDialog, 50, 50)) = base, "rgb " RgbOfArgb(PngPixel(viaDialog, 50, 50)))
}
Check("T6 state is idle after save", state = "idle")
Check("T6 a 'Saved' note appears", IsObject(toastGui) && ControlGetText("Static1", toastGui) = "Saved")
Sleep 1200

; ---------- T15: Save on the "Copied" note writes the picture that was copied ----------
viaDialog := outDir "\via-note.png"
try FileDelete viaDialog
dialogStage := 0, dialogTicks := 0
tw.Show("NA")
WaitForRepaint()
Sleep 300
copyOnRelease := true
sel := {x: X0, y: Y0, w: W0, h: H0}
ShowSelection(X0, Y0, W0, H0)
FinishSelection()
copyOnRelease := false
; Change the screen first: a fresh capture would no longer be red.
tw.Hide()
WaitForRepaint()
Sleep 300
SetTimer DriveDialog, 250
ClickPart("Static2", toastGui)
Loop 80 {
    if (FileExist(viaDialog) || dialogStage = 99)
        break
    Sleep 100
}
SetTimer DriveDialog, 0
Sleep 300
Check("T15 Save on the note wrote a PNG", FileExist(viaDialog) != "")
if FileExist(viaDialog) {
    pw := 0, ph := 0
    PngSize(viaDialog, &pw, &ph)
    Check("T15 it is 100 x 100", pw = W0 && ph = H0, pw "x" ph)
    Check("T15 it is the picture that was copied, not a new one", RgbOfArgb(PngPixel(viaDialog, 50, 50)) = base, "rgb " RgbOfArgb(PngPixel(viaDialog, 50, 50)))
}
Check("T15 a 'Saved' note replaces it, and the picture is let go", IsObject(toastGui) && ControlGetText("Static1", toastGui) = "Saved" && noteBmp = 0)
Sleep 1200

; ---------- pictures of the look, on a light and a dark backdrop ----------
if IsObject(tw)
    tw.Destroy()
lightBg := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale")
lightBg.BackColor := "F3F3F3"
lightBg.SetFont("s11 c333333", "Segoe UI")
lightBg.Add("Text", "x40 y60 w300", "The quick brown fox jumps over the lazy dog. Sample text on a light page, to show how the selection reads.")
lightBg.Show("NA x200 y200 w380 h320")
darkBg := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale")
darkBg.BackColor := "181818"
darkBg.SetFont("s11 cDDDDDD", "Segoe UI")
darkBg.Add("Text", "x40 y60 w300", "The quick brown fox jumps over the lazy dog. Sample text on a dark page, to show how the selection reads.")
darkBg.Show("NA x580 y200 w380 h320")
WaitForRepaint()
Sleep 300

; The backdrops are always-on-top windows opened after the outline was built.
ShowSelection(230, 240, 300, 150)
ShowBar(230, 240, 300, 150)
ShowToCapture(true)
WaitForRepaint()
Sleep 300
Check("T10 outline shows above always-on-top windows opened later", ScreenRgb(229, 300) = EDGE && ScreenRgb(530, 300) = EDGE, "left " ScreenRgb(229, 300) " right " ScreenRgb(530, 300))
WinGetPos &bx, &by, &bw, &bh, barGui
Check("T10 bar shows above them too", ScreenRgb(bx + 4, by + bh // 2) = "31,31,31", "rgb " ScreenRgb(bx + 4, by + bh // 2))
ShowToCapture(false)
ClearSelection()

Shoot("shot-light.png", 230, 240, 300, 150, false)
Shoot("shot-dark.png", 610, 240, 300, 150, false)
Shoot("shot-note.png", 230, 240, 300, 150, true)
Shoot("shot-note-save.png", 230, 240, 300, 150, true, CaptureRegionHBitmap(230, 240, 300, 150))

lightBg.Destroy()
darkBg.Destroy()

; ---------- done ----------
ClearSelection()
A_Clipboard := savedClip
Report("DONE fails=" fails)
ExitApp fails ? 1 : 0

; ================= helpers =================

; A real click on one part of the bar: button down, then button up if the
; bar still exists (a text part acts on button down and may close the bar).
ClickPart(classNN, window := barGui) {
    hwnd := ControlGetHwnd(classNN, window)
    PostMessage 0x201, 1, (5 << 16) | 5, , hwnd
    Sleep 60
    try PostMessage 0x202, 0, (5 << 16) | 5, , hwnd
}

LogError(e, mode) {
    Report("ERROR  " e.Message " | what: " e.What " | extra: " e.Extra " | line " e.Line " | " StrReplace(e.Stack, "`n", " <- "))
    return 1
}

Report(msg) {
    global logPath
    FileAppend msg "`n", logPath, "UTF-8"
}

Check(name, cond, detail := "") {
    global fails
    if !cond
        fails += 1
    Report((cond ? "PASS" : "FAIL") "  " name (detail != "" ? "  [" detail "]" : ""))
}

Watchdog() {
    Report("TIMEOUT")
    ExitApp 3
}

; Shows the selection and bar (or the note) with capture exclusion switched
; off, and saves a picture of the backdrops.
Shoot(name, x, y, w, h, noteOnly, saveBmp := 0) {
    global toastGui
    if (noteOnly) {
        Notify("Copied", x, y, w, h, saveBmp)
        DllCall("user32\SetWindowDisplayAffinity", "ptr", toastGui.Hwnd, "uint", 0)
    } else {
        ShowSelection(x, y, w, h)
        ShowBar(x, y, w, h)
        ShowToCapture(true)
    }
    WaitForRepaint()
    Sleep 350
    hb := CaptureRegionHBitmap(200, 200, 760, 320)
    SaveHBitmapAsPng(hb, outDir "\" name)
    DllCall("gdi32\DeleteObject", "ptr", hb)
    ShowToCapture(false)
    ClearSelection()
    HideToast()
    WaitForRepaint()
    Sleep 150
}

Vis(g) {
    return IsObject(g) && DllCall("user32\IsWindowVisible", "ptr", g.Hwnd) != 0
}

SelVisible() {
    global edges
    for edge in edges
        if DllCall("user32\IsWindowVisible", "ptr", edge.Hwnd)
            return true
    return false
}

; Lets the test's captures see the outline and bar, or hides them again.
ShowToCapture(on) {
    global edges, barGui
    for edge in edges
        DllCall("user32\SetWindowDisplayAffinity", "ptr", edge.Hwnd, "uint", on ? 0 : 0x11)
    if IsObject(barGui)
        DllCall("user32\SetWindowDisplayAffinity", "ptr", barGui.Hwnd, "uint", on ? 0 : 0x11)
}

ScreenRgb(px, py) {
    hb := CaptureRegionHBitmap(px, py, 1, 1)
    c := PixelAt(hb, 0, 0)
    DllCall("gdi32\DeleteObject", "ptr", hb)
    return RgbOfColorref(c)
}

DriveDialog() {
    global dialogStage, dialogTicks, dialogDefault, viaDialog, tw
    dlg := WinExist("Save screenshot ahk_class #32770 ahk_pid " ProcessExist())
    if !dlg
        return
    dialogTicks += 1
    if IsObject(tw)
        tw.Hide()
    if (dialogTicks > 24) {
        ; Give up: keep a picture of what is on screen, then close the dialog
        ; without saving anything.
        try {
            Report("INFO  the Save dialog did not close; stage " dialogStage ", box holds: " ControlGetText("Edit1", dlg))
            hb := CaptureRegionHBitmap(0, 0, A_ScreenWidth, A_ScreenHeight)
            SaveHBitmapAsPng(hb, outDir "\dialog-stuck.png")
            DllCall("gdi32\DeleteObject", "ptr", hb)
        }
        try WinClose dlg
        dialogStage := 99
        return
    }
    if (dialogStage = 0) {
        ; Wait until the dialog's file-name box exists and holds the default
        ; name, then type the test's own path and confirm it took.
        try {
            current := ControlGetText("Edit1", dlg)
            if (current = "")
                return
            if (dialogDefault = "")
                dialogDefault := current
            ; Replace the text the way typing does (EM_SETSEL, then a paste). With
            ; file extensions hidden, the dialog ignores a name set by
            ; ControlSetText and saves under the default name.
            SendMessage 0xB1, 0, -1, "Edit1", dlg
            EditPaste viaDialog, "Edit1", dlg
            if (ControlGetText("Edit1", dlg) = viaDialog)
                dialogStage := 1
        }
    } else if (dialogStage = 1) {
        ; Never press Save unless the box holds the test's own path.
        try {
            if (ControlGetText("Edit1", dlg) = viaDialog) {
                ControlSend "{Enter}", "Edit1", dlg
                dialogStage := 2
            } else {
                dialogStage := 0
            }
        }
    } else if (dialogStage = 2 && dialogTicks > 6) {
        try PostMessage 0x111, 1, 0, , dlg   ; WM_COMMAND IDOK
        dialogStage := 3
    }
}

PixelAt(hBmp, px, py) {
    hdc := DllCall("gdi32\CreateCompatibleDC", "ptr", 0, "ptr")
    old := DllCall("gdi32\SelectObject", "ptr", hdc, "ptr", hBmp, "ptr")
    c := DllCall("gdi32\GetPixel", "ptr", hdc, "int", px, "int", py, "uint")
    DllCall("gdi32\SelectObject", "ptr", hdc, "ptr", old, "ptr")
    DllCall("gdi32\DeleteDC", "ptr", hdc)
    return c
}

RgbOfColorref(c) {
    return (c & 0xFF) "," ((c >> 8) & 0xFF) "," ((c >> 16) & 0xFF)
}

RgbOfArgb(a) {
    return ((a >> 16) & 0xFF) "," ((a >> 8) & 0xFF) "," (a & 0xFF)
}

ClipBitmapInfo(&w, &h, &pix) {
    if !DllCall("user32\OpenClipboard", "ptr", A_ScriptHwnd)
        return false
    ok := false
    hb := DllCall("user32\GetClipboardData", "uint", 2, "ptr")
    if hb {
        bm := Buffer(32, 0)
        DllCall("gdi32\GetObjectW", "ptr", hb, "int", bm.Size, "ptr", bm)
        w := NumGet(bm, 4, "int")
        h := NumGet(bm, 8, "int")
        pix := PixelAt(hb, 50, 50)
        ok := true
    }
    DllCall("user32\CloseClipboard")
    return ok
}

PngSize(path, &w, &h) {
    if !FileExist(path)
        return false
    f := FileOpen(path, "r")
    buf := Buffer(24, 0)
    f.RawRead(buf, 24)
    f.Close()
    w := (NumGet(buf, 16, "uchar") << 24) | (NumGet(buf, 17, "uchar") << 16) | (NumGet(buf, 18, "uchar") << 8) | NumGet(buf, 19, "uchar")
    h := (NumGet(buf, 20, "uchar") << 24) | (NumGet(buf, 21, "uchar") << 16) | (NumGet(buf, 22, "uchar") << 8) | NumGet(buf, 23, "uchar")
    return true
}

PngPixel(path, px, py) {
    hG := DllCall("kernel32\LoadLibrary", "str", "gdiplus", "ptr")
    si := Buffer(24, 0)
    NumPut("uint", 1, si, 0)
    tok := 0
    DllCall("gdiplus\GdiplusStartup", "ptr*", &tok, "ptr", si, "ptr", 0)
    bmp := 0
    argb := 0
    DllCall("gdiplus\GdipCreateBitmapFromFile", "wstr", path, "ptr*", &bmp)
    if bmp {
        DllCall("gdiplus\GdipBitmapGetPixel", "ptr", bmp, "int", px, "int", py, "uint*", &argb)
        DllCall("gdiplus\GdipDisposeImage", "ptr", bmp)
    }
    DllCall("gdiplus\GdiplusShutdown", "ptr", tok)
    return argb
}
