# Pastely

A clipboard history manager for macOS. It lives in the menu bar, keeps a
running record of what you copy, and puts any of it back with a keystroke.

Everything is stored locally. There is no account, no sync, and no server.

---

## Features

**Captures what you copy, not just that you copied**

| Type | Preview |
| --- | --- |
| Text | Plain text, with a character count |
| Rich text / HTML | Rendered, keeping the source's own styling and background |
| Links | OpenGraph title and artwork where the site provides them |
| Images | Full resolution, with file size |
| Colours | Parsed from hex and colour strings, shown as a swatch |
| Files | Icon, name, and size, with the path kept intact |
| PDFs | Kept whole |

Every item also records the app it came from, so you can find things by
where you were as well as by what you copied.

**Recall**

- A global shortcut — `⌘⇧V` by default, and re-recordable in Settings —
  opens the panel from anywhere in macOS.
- Type to filter across content, file names, links, and source app.
- Arrow keys and return; the item is pasted straight into whatever app
  you were already in.
- Escape dismisses.

**Appearance**

- **Position** — the panel can sit against any screen edge: bottom, top,
  left, or right.
- **Contained** — the panel is its own surface. On macOS 26 there's an
  optional *Clear Liquid Glass* material; otherwise it uses the standard
  window material.
- **Ambient** — no container at all. A variable blur behind the cards
  dissolves into the desktop, weighted so it fades out towards the free
  edge and runs to the screen edge behind the cards.
- **Translucent cards** — cards pick up a little of what's behind them.
  Colours, images, and link previews with artwork always stay solid,
  since there the content *is* the visual.
- **Motion** — the panel scales or slides on open and close.

**Housekeeping**

- Cap the history between 50 and 10,000 items.
- Auto-delete after 1–365 days, or never.
- See how much space the history is using, and clear it in one go.
- Launch at login.
- Optionally remember the search query and scroll position between
  openings.

---

## Requirements

- macOS 14.0 or later
- Universal binary — Apple silicon and Intel

Pasting into the frontmost app uses the Accessibility permission; macOS
will prompt for it the first time.

---

## Building

Open `Pastely.xcodeproj` in Xcode and run, or from the command line:

```bash
xcodebuild -project Pastely.xcodeproj -scheme Pastely -configuration Release build
```

### Disk image

```bash
./scripts/dmg/build-dmg.sh
```

Builds Release as a universal binary and packages it into a styled disk
image on your Desktop. The installer background is generated from
`scripts/dmg/MakeBackground.swift` at both 1x and 2x and paired into a
single HiDPI TIFF, so it stays sharp on Retina.

Icon positions are defined in two places that must agree — `ICON_CENTER_Y`
in `MakeBackground.swift` and the AppleScript coordinates in
`build-dmg.sh`. Change one and you must change the other.


## How it's put together

```
App/            NSApplicationDelegate — activation policy, services
PastelyApp.swift  Scene graph
Models/         ClipboardItem (SwiftData), preferences, shortcut
Services/       Clipboard monitoring, pasting, cleanup, colour parsing,
                link metadata, global hotkey, status bar item
Views/          History panel, cards, settings
Windows/        The history panel's NSWindow and its manager
```

A few decisions that aren't obvious from the file names:

**The scene graph.** The app declares a `MenuBarExtra` that is
deliberately *not inserted*, plus a `Window` for settings. macOS presents
a scene at launch, and a lone `Window` would be that scene — the
`MenuBarExtra` presents itself without a window, so settings stays closed
until asked for. It isn't inserted because the real status bar item is
`StatusBarManager`, which distinguishes a left click (toggle history)
from a right click (menu), something `MenuBarExtra` can't express.

Settings is a `Window` rather than a `Settings` scene because settings
windows can't miniaturize and place the sidebar toggle in the middle of
the sidebar instead of at its trailing edge.

**The ambient blur** (`Views/History/CardsListBackdrop.swift`) uses
`CABackdropLayer` and `CAFilter`'s `variableBlur` — both private
CoreAnimation API — to get a blur with no material tint, masked so it
fades directionally. If either becomes unavailable the view falls back to
a public `NSVisualEffectView` masked with the same falloff, so the effect
degrades rather than disappearing.

> Note: that private API use is fine for a directly distributed app, but
> would not pass App Store review.

**Storage** is SwiftData, on device. `ClipboardMonitor` polls the
pasteboard's change count; `ClipboardCleanupService` enforces the item cap
and the age limit.

---

## Licence

MIT Licence.
