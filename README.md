# uQview

A fast picture and PDF viewer for [uQ](https://github.com/asafelobotomy/uq), in the family of uQ's
native apps. It replaces Gwenview as uQ's image viewer and Okular as its PDF viewer, and brings back
marking up screenshots.

- **View**: opens a picture and steps through its folder (arrow keys, Space, the mouse's side
  buttons, the thumbnail strip, or clicking the window's edges). Pictures are decoded at screen
  size first and the next and previous ones are decoded ahead, so stepping is instant; the
  full-size decode only happens when you zoom past it. Animated GIF, WebP and APNG play.
- **Tabs**: pictures opened while uQview is open (from the file manager, uQ's screenshot
  preview, Open… or a drop) open in a new tab of the same window, each with its own folder and
  Mark up. `Ctrl+W` closes a tab, `Ctrl+Tab` switches; a dot marks a tab with unsaved marks, and
  closing it (or the window) asks to save or discard them first.
- **Zoom and pan**: mouse wheel or pinch zooms around the pointer, `+`/`-`, `1` for 100 %,
  `F` or `0` to fit, double-click toggles, drag to pan. `R`/`Shift+R` turn the view.
- **Mark up** (`M`): pen, highlighter, arrow, line, box, ellipse, text, numbered badges,
  pixelate (to hide passwords and tokens) and crop, in seven colours and three sizes, with undo and
  redo. Save as a copy beside the original (`name-marked.png`), over it, or straight to the
  clipboard. What's saved is drawn by the same code as the preview, at the picture's full size.
- **Set as wallpaper** straight into uQ (`uqctl wallpaper set`), so Settings › Wallpaper shows it.
- **Copy the text in a picture** (`T`), or what a QR code in it says, with uQ's own reader
  (`uqctl read`, in the uQ release that brings Copy text; `tesseract` reads the words, on this computer).
- **Copy** (`Ctrl+C`, the picture and its file), **move to the trash** (`Del`) with Undo,
  **details** (`I`), **show in folder**, full screen (`F11`), drag and drop.
- **PDFs**: pages one under another, drawn by poppler off the window's thread (only those in
  view). Zoom to fit the width or the page, automatic or a set size (`Ctrl`+wheel or pinch around
  the pointer, `+`/`-`, `W`, `F`, `0`, `1`), go to a page (`Ctrl+G`), find text with every match
  lit (`Ctrl+F` or `/`, Enter/Shift+Enter or F3), a side panel (`F9`) with thumbnails, the table of
  contents and details, links inside the PDF and to the web (only `http`, `https` and `mailto`
  open), locked PDFs ask for their password, `Ctrl+C` or right-click copies a page's text, and a
  PDF rewritten on disk reloads in place.
- **Keyboard only**: Tab goes through every button, Enter or Space presses one, Escape goes back to
  the picture.
- **uQ theme**: colours, corner radius, fonts and icon theme follow uQ's theme live; elsewhere it
  follows the desktop palette.
- **uQ Settings page** (Apps › uQview): make uQview the default app for pictures and for PDFs, the order of pictures,
  wrap-around, thumbnails, background (theme, black, checkerboard), enlarging small pictures,
  how mark-ups are saved, asking before the trash.

Formats are whatever Qt's image plugins read: PNG, JPEG, GIF, WebP, BMP, TIFF, SVG, ICO, plus
AVIF, HEIF, JPEG XL, EXR, PSD, XCF and more through `qt6-imageformats` and `kimageformats`.

## Command line

```
uqview [FILE|FOLDER]...        view pictures or PDFs (a folder opens at its first picture); with uQview
                               already open, they open in a new tab there
uqview --markup FILE           open FILE straight in Mark up (uQ's screenshot preview uses it)
uqview --new-window FILE       open a separate window instead of a tab
uqview config show|set [--json] KEY VALUE
uqview default status [--json]
uqview default set [pictures|pdf] [--json]   (both when neither is named)
```

Settings live in `~/.config/uqview/config.toml`.

## Building

Needs Rust, Qt 6 (base, declarative, svg) and poppler-qt6. On Arch:

```
cargo build --release --workspace
sudo scripts/install-files.sh
```

Or install `uqview` from the AUR.

On other distributions: each release has `uqview.flatpak` (Flathub's KDE runtime, with poppler built in for PDFs). Install it with `flatpak install --user uqview.flatpak`. It follows uQ's theme when uQ is there; "Set as wallpaper" needs uQ's `uqctl`, which the sandbox cannot reach. `packaging/flatpak/` holds the manifest (`prepare.sh` writes the crate list from `Cargo.lock`); CI builds it and checks that it opens a window.

Or the AppImage: each release also has `uqview-x86_64.AppImage`, one file that runs on any x86_64 distribution (built on Arch with every library it needs, the C library included). Make it executable and run it. It follows uQ's theme too, but it doesn't add itself to the app menu or the file associations; an AppImage manager such as Gear Lever does that. PDFs work (poppler is inside). `packaging/appimage/` holds the build; CI builds it on Arch and checks that it opens a window on Ubuntu.

## Testing

`cargo test` (the rules in `uqview-core`), `node --test tests/*/*.test.mjs` (the window's and
the Settings page's pure logic), and `qmltestrunner -import tests/uq/stub -input tests/uq/tst_page.qml`
(the Settings page with a fake uQ). CI also starts the window offscreen and fails on any QML error.

## Licence

GPL-3.0-or-later.
