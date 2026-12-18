# ClipHistory - Free & Open-Source Clipboard Manager for macOS

**ClipHistory** is a lightweight, native **clipboard history manager for macOS** that lives in your menu bar. Everything you copy is saved, searchable, and one global shortcut away. Built with Swift, SwiftUI and AppKit - no Electron, no tracking, no network access.

> Looking for a free alternative to Paste, Maccy, or Alfred's clipboard history? ClipHistory is a small, fast, MIT-licensed macOS clipboard manager you can read, build and modify yourself.

<table>
  <tr>
    <td width="50%" valign="top"><img src="docs/cliphistory-popup.png" alt="ClipHistory clipboard history popup with search, text and image items" width="100%"></td>
    <td width="50%" valign="top"><img src="docs/cliphistory-settings.png" alt="ClipHistory settings window with customizable global keyboard shortcut" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Search and paste anything you copied</sub></td>
    <td align="center"><sub>Customize the global shortcut</sub></td>
  </tr>
</table>

## Features

- **Clipboard history** - automatically records everything you copy (text and images)
- **Global keyboard shortcut** - open your history from any app (default `⌘⇧V`), fully **customizable** in Settings
- **Instant search** - type to filter your clipboard history
- **Keyboard-first** - `↑` `↓` to navigate, `Return` to paste, `Esc` to close
- **Auto-paste** - the selected item is pasted straight into the app you were using
- **Pin items** - keep important snippets at the top and safe from clean-up
- **Privacy-friendly** - 100% local; data never leaves your Mac. Items marked as concealed by password managers are **not** recorded
- **Menu bar app** - no Dock icon, no clutter
- **Launch at login** - optional
- **Configurable history size** - keep from 20 up to 2000 items

## Requirements

- macOS 14 (Sonoma) or later
- Apple Silicon (arm64)
- Xcode or Xcode Command Line Tools (to build from source)

## Install (build from source)

```bash
git clone https://github.com/Alif-Fikri/cliphistory-macos-clipboard-manager.git
cd cliphistory-macos-clipboard-manager
./build.sh install
```

This compiles the app with `swiftc`, signs it ad-hoc, copies it to `/Applications/ClipHistory.app` and launches it. To only build (output in `./build`), run `./build.sh`.

## Usage

1. Launch **ClipHistory** - a clipboard icon appears in the menu bar.
2. Copy things as usual.
3. Press **`⌘⇧V`** anywhere to open the history, search, and press `Return` to paste.
4. Right-click an item to **pin** or **delete** it.

### Change the shortcut

Menu bar icon → **Settings…** → click the shortcut button → press your new key combination (it must include at least one of `⌘`, `⌃` or `⌥`).

### Enable auto-paste

For ClipHistory to paste into the active app automatically, grant it permission in **System Settings → Privacy & Security → Accessibility**. Without it, the chosen item is still copied to your clipboard and you just press `⌘V`.

## Where is my data stored?

`~/Library/Application Support/ClipHistory/` (a JSON file plus an `images/` folder). Nothing is sent anywhere. Delete that folder to wipe everything.

## Project structure

```
Sources/
  App.swift      # app lifecycle, menu bar item, floating panel, auto-paste
  Store.swift    # clipboard polling, history model, persistence
  HotKey.swift   # global hotkey (Carbon) and shortcut preferences
  Views.swift    # SwiftUI popup and settings UI
build.sh         # builds, signs and (optionally) installs the .app
```

## Contributing

Issues and pull requests are welcome. Ideas: app icon, notarized release builds, rich-text/file support, Intel (x86_64) build, localization.

## License

[MIT](LICENSE)

---

**Keywords:** macOS clipboard manager, clipboard history macOS, menu bar app, Swift, SwiftUI, AppKit, pasteboard, global shortcut, open source, productivity tool, Maccy alternative, Paste alternative.
