# Trice

![Trice](assets/wordmark-light.png)

*In a trice: in an instant, without effort.*

A tiny screenshot tool for Windows. Hold **Win**, drag with the **right mouse button**, click, and paste. It is made for getting a piece of your screen into a chat with an AI assistant, or any other app, without reaching for a three-key shortcut.

- A 1 MB program, or one 24 KB script; about 3 MB of memory, idle until you use it
- No network access, no account, no history: no picture is saved unless you press Save
- The selection, bar and notes never appear in the screenshot

## Use

| Do this | What happens |
|---|---|
| **Win + right-drag** | Select a region |
| **Left-click** anywhere, or click **Click to copy** | Copy it to the clipboard |
| Click **Save** | Save it as a PNG where you choose |
| **✕**, **Esc** or **right-click** | Cancel |

Nothing reaches the clipboard until you click, so a stray drag can't wipe what you copied earlier. If you would rather skip the click, right-click the tray icon and tick **Copy on release**: every finished drag is then copied at once, without the bar, and the "Copied" note has a **Save** button for a few seconds.

Win + right-click without a drag still reaches the program under the mouse. Plain right-click and right-drag are never touched.

## Install

1. Download `Trice.exe` from [Releases](https://github.com/dhruv-c/trice/releases) and put it in a folder you will keep.
2. Double-click it. An icon appears in the system tray.
3. To have it start when you sign in, right-click the tray icon and tick **Start with Windows**.

Trice.exe is not code-signed, so Windows may show "Windows protected your PC" the first time. Choose **More info**, then **Run anyway**. If you would rather not, run the script instead; it is the same tool. GitHub builds Trice.exe from this repository ([build.yml](.github/workflows/build.yml)), and each release lists its SHA-256.

**Or run the script:** install [AutoHotkey v2](https://www.autohotkey.com/), download this folder and double-click `trice.ahk`. (It also runs on its own; without the `assets` folder it shows AutoHotkey's icon.)

To remove it: untick **Copy on release** and **Start with Windows**, choose **Exit** from the tray icon and delete the file or folder.

## Change it

Everything adjustable is at the top of `trice.ahk` (the script version, not the .exe):

- **Trigger:** the line marked `TRIGGER`. `#RButton` is Win + right-drag; the comments list Ctrl, side-button and plain right-drag alternatives and what each clashes with.
- **Look:** outline colour and thickness, shade colour and strength, bar colours, the hint text, corner style.
- **Crosshair:** set `CROSSHAIR` to `false` to keep the normal pointer while dragging.
- **Switch it off inside a program:** add a `GroupAdd "TriceOff", "ahk_exe name.exe"` line.

## How it behaves

- **Crosshair.** Windows lets only the window under the pointer choose its shape, so during a drag an invisible window covers the desktop and asks for a crosshair. The program underneath stops seeing the mouse for that moment, so a hover highlight or tooltip may disappear before the capture.
- **Start with Windows** is a shortcut in your own Startup folder. It needs no admin rights and writes nothing to the registry.
- **Copy on release** is off as shipped. While it is ticked, Trice keeps one small file, `%APPDATA%\Trice\settings.ini`; unticking deletes it.
- **Elevated windows.** Windows does not pass the gesture to a script while a program running as administrator is in front, unless the script is run as administrator too.

## Tested on

Windows 11, one 2560 × 1440 monitor at 100% scaling. `test\trice-test.ahk` runs about 60 checks against the tool's own functions, and GitHub runs them on Windows Server before every build is offered.

Not yet tested: display scaling above 100%, more than one monitor, and Windows 10. On Windows 10 the rounded corners are skipped; hiding the selection from the capture needs Windows 10 version 2004 or later.

## Licence

MIT, see `LICENSE`.

The tool runs on [AutoHotkey](https://www.autohotkey.com/), which is separate software under the GNU GPL v2. `Trice.exe` contains the AutoHotkey 2.0.35 program; its source is at [AutoHotkey/AutoHotkey](https://github.com/AutoHotkey/AutoHotkey/tree/v2.0.35).

Not affiliated with Anthropic or Microsoft.

Not related to [rokath/Trice](https://github.com/rokath/Trice), a logging tool for embedded C that shares the name.
