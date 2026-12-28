# Halo

A lightweight macOS launcher for apps, files, settings, and quick calculations.

[Download Halo for Mac](https://github.com/sztephen/Halo/releases/download/v1.1.0/Halo-1.1.0-macOS.zip) · [Build from source](#build-from-source) · [Free for noncommercial use](#license)

Press **⌘ Space**, type part of a name, and press **Return**. Halo opens the highlighted result and clears the search bar.

<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/sztephen/Halo@8cfbfd54d1754f96ca23fde8caf39639dd85136b/docs/screenshots/search.png" width="560" alt="Halo showing Notes as the first result, followed by a folder, a PDF, an audio recording, and a text file.">
</p>

The path under each name shows where Halo found it. In this example, **Return** opens the Notes app. Press **↓** once to select the Notes folder in Documents instead.

You can also open Finder destinations directly. Type **AirDrop** or **air drop** and press **Return** to open AirDrop in Finder. Try **Recents**, **iCloud Drive**, **Computer**, or **Network** too.

To jump to a **System Settings** page, type **wifi**, **bluetooth**, or **bt** and press **Return**. Try **brightness** for Displays, **volume** for Sound, or **dark mode** for Appearance. Halo only opens the page. You decide what to change. For Network, type **network settings** to distinguish it from Finder’s Network view.

## Calculate in Halo

Type math into the search bar to see the answer as you type. Press **Return** or click the answer to copy it and close Halo. To keep the calculation open, press **⌘ C** with no text selected.

<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/sztephen/Halo@108d5e94802ad5a61e142954fc561096ae6d1386/docs/screenshots/calculator.png" width="560" alt="Halo shows 5 as the square root of 3 squared plus 4 squared, with a Copy button.">
</p>

| Try typing | Answer |
| --- | --- |
| `8x3`, `8*3`, or `8 × 3` | 24 |
| `(12 + 8 - 2) / 3` | 6 |
| `2^8` or `2**8` | 256 |
| `7²` or `7 squared` | 49 |
| `sqrt(81)` or `√81` | 9 |
| `15% * 200` | 30 |

Calculations run on your Mac. Halo uses standard arithmetic precedence and rounds long decimal answers for display.

## Get started

[Download the app](https://github.com/sztephen/Halo/releases/download/v1.1.0/Halo-1.1.0-macOS.zip) for macOS 13 or later on Apple silicon or Intel. Unzip it, move **Halo.app** to Applications, and open it. Quit any older copy of Halo first.

The download is ad hoc signed and hasn't been notarized by Apple. If macOS blocks it, you can build Halo locally.

### Build from source

You'll need Apple's Command Line Tools. If you don't have the tools, run `xcode-select --install` first.

1. Choose **Code → Download ZIP** on GitHub and unzip the file.
2. Open Terminal, type `cd ` with a space after it, drag the unzipped folder into Terminal, and press Return.
3. Run the following commands.

```sh
./build.sh
open Halo.app
```

You can move **Halo.app** to Applications. Click the tilted ring in the menu bar to turn on **Open at Login** or quit Halo.

## Search from the keyboard

<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/sztephen/Halo@8cfbfd54d1754f96ca23fde8caf39639dd85136b/docs/screenshots/bar.png" width="560" alt="Halo's empty search bar with a magnifying glass and no extra buttons.">
</p>

| Shortcut | What it does |
| --- | --- |
| ⌘ Space | Show or hide Halo |
| ↑ or ↓ | Move through results |
| Return | Open the selection or copy a calculation and close Halo |
| ⌘ C | Copy selected text or the answer if no text is selected |
| ⌘ Return | Show the selection in Finder |
| Esc | Close the search bar |

Halo uses Spotlight's usual **⌘ Space** shortcut while running. Quitting Halo normally restores it. If another launcher has the shortcut, check the Halo menu for **⌃ ⌥ Space**.

## Put Halo where you want it

Drag the magnifying glass or a blank part of the bar. Halo snaps to the center, edges, and corners, and remembers the position on each display.

<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/sztephen/Halo@8cfbfd54d1754f96ca23fde8caf39639dd85136b/docs/screenshots/side.png" width="382" alt="Compact side view with Trip map.png selected and matching items from Pictures, Downloads, Documents, Music, and Movies.">
</p>

- **Drag to either side** for a narrower list with up to ten visible results. Drag away to return to full width.
- **Move near the bottom** to show results above the search bar.
- **Hold Option while dragging** to skip snapping.
- **Double-click the magnifying glass** to reset the position.

## How search works

Halo matches app names in memory and uses the macOS index to look up filenames. Searches stay on your Mac. If a file is missing, check whether Spotlight indexes its folder.

<details>
<summary>Search limits, shortcut recovery, and tests</summary>

Halo searches your home folder, Shared, Applications, and indexed mounted volumes. It skips hidden paths, app contents, and most of the user Library except iCloud and CloudStorage. It considers up to 500 metadata matches and lists up to 60 results.

The temporary Spotlight override uses optional, undocumented macOS functions. If a forced quit leaves the shortcut unavailable, toggle **Show Spotlight Search** in **System Settings → Keyboard → Keyboard Shortcuts → Spotlight**.

Run `./build.sh test` for calculator, search, and window placement tests. Run `./build.sh universal` to build for Apple silicon and Intel or `./build.sh icon` to rebuild the app icon.

</details>

*Screenshots show Halo with sample filenames.*

## License

You can download, use, modify, and share Halo for free for noncommercial purposes. Keep the [license](LICENSE) and copyright notice with any copies you share, and mark modified versions.

Selling Halo, bundling it with a paid product, or monetizing a modified version requires separate written permission from the copyright holder. See the [Halo Noncommercial License 1.0](LICENSE) for the full terms.
