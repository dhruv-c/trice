# Trice

![Trice](assets/wordmark-light.png)

*In a trice: in an instant, without effort.*

A tiny screenshot tool for Windows. Hold **Win**, drag with the **right mouse button**, click, and paste. It is made for getting a piece of your screen into a chat with an AI assistant, or any other app, without reaching for a three-key shortcut.

- One script under 20 KB, about 3 MB of memory, idle until you use it
- No network access, no account, no history: nothing is saved unless you press Save
- The selection, bar and notes never appear in the screenshot

## Use

| Do this | What happens |
|---|---|
| **Win + right-drag** | Select a region |
| **Left-click** anywhere, or click **Click to copy** | Copy it to the clipboard |
| Click **Save** | Save it as a PNG where you choose |
| **✕**, **Esc** or **right-click** | Cancel |

Win + right-click without a drag still reaches the program under the mouse. Plain right-click and right-drag are never touched.

## Install

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Download this folder and double-click `trice.ahk`. An icon appears in the system tray. (The script also runs on its own; without the `assets` folder it shows AutoHotkey's icon.)
3. To have it start when you sign in, right-click the tray icon and tick **Start with Windows**.

To remove it: untick **Start with Windows**, choose **Exit** from the tray icon and delete the folder.

## Change it

Everything adjustable is at the top of `trice.ahk`:

- **Trigger:** the line marked `TRIGGER`. `#RButton` is Win + right-drag; the comments list Ctrl, side-button and plain right-drag alternatives and what each clashes with.
- **Look:** outline colour and thickness, shade colour and strength, bar colours, the hint text, corner style.
- **Crosshair:** set `CROSSHAIR` to `false` to keep the normal pointer while dragging.
- **Switch it off inside a program:** add a `GroupAdd "TriceOff", "ahk_exe name.exe"` line.

## How it behaves

- **Crosshair.** Windows lets only the window under the pointer choose its shape, so during a drag an invisible window covers the desktop and asks for a crosshair. The program underneath stops seeing the mouse for that moment, so a hover highlight or tooltip may disappear before the capture.
- **Start with Windows** is a shortcut in your own Startup folder. It needs no admin rights and writes nothing to the registry.
- **Elevated windows.** Windows does not pass the gesture to a script while a program running as administrator is in front, unless the script is run as administrator too.

## Tested on

Windows 11, one 2560 × 1440 monitor at 100% scaling. `test\trice-test.ahk` runs 53 checks against the tool's own functions.

Not yet tested: display scaling above 100%, more than one monitor, and Windows 10. On Windows 10 the rounded corners are skipped; hiding the selection from the capture needs Windows 10 version 2004 or later.

## Licence

MIT, see `LICENSE`.

The tool runs on [AutoHotkey](https://www.autohotkey.com/), which is separate software under the GNU GPL v2.

Not related to [rokath/Trice](https://github.com/rokath/Trice), a logging tool for embedded C that shares the name.
