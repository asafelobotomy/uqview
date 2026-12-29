# Changelog

## 0.9.1 — 2026-12-29

- **A picture that can't be read yet no longer freezes the window.** With oysterAV's real-time protection, a new download is checked for viruses when it is opened, and uQview stood still until that was done: no window, or an open window that stopped answering. The file is now read in the background. The window works meanwhile, says what it is waiting for, and shows the picture as soon as it can.
- **Closing the window always ends uQview.** Closed while a picture was still held back, it kept running without a window, took the next picture you opened and showed nothing.
- CI: `tests/gui/held.sh` holds a picture's file back and checks both.

## 0.9.0 — 2026-12-26

- **Print.** Ctrl+P, or the printer button in the bar, opens the desktop's print window (on uQ, uQportal's): choose the printer, the paper, which way up and, for a PDF, which pages. A picture goes on one page, as large as fits and turned the way you see it; a small picture stays its screen size instead of being blown up. A PDF goes to the printer as it is, so its text stays sharp; when you ask for some pages only, or the PDF needed its password, those pages are drawn at 300 dots to the inch. With no printer set up, the print window prints to a PDF file.
- CI: `tests/gui/print.sh` prints a picture and a PDF with a stand-in print window and checks the pages, the paper and that Cancel prints nothing.

## 0.8.0 — 2026-12-26

- **A turned picture can be saved.** After R or Shift+R, a **Save** button shows in the bar, and Ctrl+S does the same. It writes a copy beside the picture, or over it, whichever "Save marked-up pictures as" says in the settings. Before, a turn only lasted until the next picture. Animated pictures are left alone.
- **A picture saved over itself is shown as it is now.** After a mark-up or a turn was saved over the file, the view could keep the old picture and its old size.
- **The trash shows the right time.** A picture deleted here was stamped in world time (UTC), so file managers showed it hours off. It is local time now, as the trash's rules ask.
- **A list of keyboard shortcuts.** F1, or More › Keyboard shortcuts.
- **Ctrl+comma opens the settings**, uQview's page in uQ Settings. More › Settings… does the same.

## 0.7.0 — 2026-12-23

- **Every button can be reached with the keyboard.** Tab goes through the toolbar, Mark up's tools and the buttons over a PDF, and a ring shows where you are. Enter or Space presses one; Escape, or a click on the picture, gives it the keyboard back. In full screen the bar stays in sight while you are on it.

## 0.6.1 — 2026-12-22

- **Text from outside, such as a file name or a PDF bookmark, is shown as plain text.** Before, text written like a web page could make the app load a picture from the internet.

## 0.6.0 — 2026-12-22

- **Copy the text in a picture**: a new button beside Copy, or **T**, puts the words in the picture on the clipboard, or what a QR code in it says, and uQ's card shows what was read. Any format uQview opens works, turned the way it is shown. It is done on this computer by uQ's own reader (`uqctl read`, in the uQ release that brings Copy text, with `tesseract`), so the button only shows where uQ is.

## 0.5.3 — 2026-12-22

- **Scroll bars are thin and stay where you can see them.** Every list shows a thin scroll bar while there is more than fits, in uQ's colours and with room of its own, so it never covers a row. Settings › Look and layouts › Windows in uQ sets how wide it is and whether it hides until you scroll (uQ 0.3.112 or newer).

## 0.5.2 — 2026-12-22

- Every problem this app can report has a way out in uQ's Settings › Problems: a button that fixes it, a page to open or a command to copy. A crash record can be read only by you.

## 0.5.1 — 2026-12-22

- **Changed settings stand out.** On the app's page in uQ Settings, a setting that isn't at its default is tinted, and a button beside it says what the default is and puts it back.

## 0.5.0 — 2026-12-14

- **Links inside a PDF page by keyboard** (and so by controller): **L** picks the page's next link and **Shift+L** the one before, with uQ's focus ring and the link's address shown; **Return** follows it (a page in the document, or a web or mail address), **Escape** drops the pick. Nothing in uQview is pointer-only any more.

## 0.4.0 — 2026-12-14

- **Every click has a keyboard path**, so a mouse alone, a keyboard alone and a controller alone (which uQ turns into arrows, Return, Escape and Tab) do the same things:
  - In markup, Tab reaches the colour swatches and Return or Space picks one, with uQ's focus ring.
  - In a PDF, the Menu key or Shift+F10 opens the page menu (Copy this page's text, Fit width, Fit page) that a right-click opens.
- CI: uQ's uq-nav kit (`scripts/check-uq-nav.sh`) fails the build on a click target the keyboard can't reach. Links inside a PDF page are still pointer-only.

## 0.3.3 — 2026-12-11

- **Settings page looks like uQ's own.** An icon on every setting row in its uQ Settings page, and the page laid out like uQ's own.

## 0.3.2 — 2026-12-11

- Menu entries come from uQ's shared controls (uq-qml 1.0.0), so they look and behave as in the other uQ apps.

## 0.3.1 — 2026-12-07

- **Security: serde_json 1.0.157.** It fixes two advisories (RUSTSEC-2026-0649, RUSTSEC-2026-0650) in the JSON library uQview uses to read uQ's theme and its own settings.
- uQ's shared kits at 1.2.0. uq-consts 1.2.0 teaches its path helpers about Flatpak; uQview only carries its QML files (`UqThemeBase.qml`, `UqPick.qml`), where just the version line changes, so nothing looks or works differently. CI's shared uQ workflows are pinned at uQ 0.3.85.

## 0.3.0 — 2026-12-05

- **An AppImage for any distribution.** Each release also gets `uqview-x86_64.AppImage`: built on Arch with every library it loads (Qt, the C library and loader included), so the one file runs on old and new distributions alike. CI builds it on every pull request, then launches it on Ubuntu and checks that it opens a window and follows a uQ theme change.
- **A Flatpak for other distributions.** Each release gets `uqview.flatpak`, built on Flathub's KDE runtime (6.11) with poppler built in. CI builds it on every pull request, installs it and checks that it opens a window and follows a uQ theme change. The AUR package stays the way to install on Arch.
- **uq-theme 1.2.0.** Inside a Flatpak the app reads uQ's theme from the host's `~/.local/state/uq`, not its own sandbox folder.

## 0.2.2 — 2026-12-05

- Errors, codes and ids have a Copy to clipboard icon beside them that copies exactly what they say (uQ's uq-copy kit).

## 0.2.1 — 2026-12-04

- **A choice looks the same as everywhere in uQ.** In every menu, the entry in effect (the zoom mode in a PDF) is a solid fill in the accent colour with a frame, and the entry under the pointer or the keyboard is the same fill and frame seen through. The PDF side panel's tabs and table of contents follow it (uQ's `UqPick`, from `uq-consts` 1.1.0).

## 0.2.0 — 2026-12-02

- **PDFs open in uQview**, so Okular is no longer needed on uQ. A PDF opens in its own view with the pages one under another: scroll, zoom (fit width, fit page, automatic, 100 %, `Ctrl`+wheel or pinch around the pointer), type a page number (`Ctrl+G`), find text with every match lit (`Ctrl+F`, Enter and Shift+Enter step, Match case), a side panel (`F9`) with page thumbnails, the table of contents and the document's details, links inside the PDF and to the web, and a password prompt for locked PDFs. Right-click or `Ctrl+C` copies a page's text. A PDF rewritten on disk (a LaTeX build, a download finishing) shows its new pages where you were. Pages are drawn by poppler (`poppler-qt6`, a new dependency) off the window's thread, only those in view, so long documents scroll smoothly.
- **`uqview default set pdf`** makes uQview the app PDFs open in (`default set pictures` for pictures; `default set` does both), `default status` reports both, and uQ Settings › Apps › uQview has an "Open PDFs with uQview" row. The desktop entry lists `application/pdf`.
- The picture view's top bar moved to its own file (`TopBar.qml`), keeping `AppView.qml` within uQ's 400-line limit.

## 0.1.6 — 2026-11-22

- **uQview follows uQ's Reduce motion** and takes its look from uQ's shared theme base. `Theme.qml` is now `UqThemeBase` (vendored unchanged from uQ's `native/uq-consts`, uq-consts 1.0.0), with the desktop's own palette off uQ as before; inner corners use `radiusControl`.
- uq-theme 1.1.0 (reads `tokens.json`'s `motion`). CI checks every vendored kit and the problem codes with one script, `scripts/check-uq-native.sh`, from `uq/native.toml`; it replaces `check-uq-theme.sh`, `check-uq-diag.sh` and `check-diag-codes.sh`.

## 0.1.5 — 2026-11-22

- **uQview's problems show in uQ.** uQview uses uQ's shared uq-diag module (`crates/uqview/src/uq_diag.rs`, uq-diag 1.0.1): a panic leaves a crash record that uQ 0.3.35 lists on Settings › Problems with a report to copy, and a window that can't open logs `UQVIEW-001` in uQ's format, explained by `uqctl explain` and the Problems page from `/usr/share/uq/diag/uqview.toml`. CI checks the vendored copy and that the codes and the list agree.

## 0.1.4 — 2026-11-22

- **Moves like the desktop.** Hover and press colours fade in 100 ms instead of snapping, and fades, slides and toasts use uQ's shell speeds (100, 140 and 220 ms) with an ease-out curve instead of a mix of 70 to 250 ms and linear easing. The speeds are `Theme.motionFast`, `motionBase`, `motionSlow` and `Theme.easing`, matching uQ's `shell/core/Motion.qml`.

## 0.1.3

- Follows uQ's theme with a file watch instead of checking the file once a second (uQ's shared uq-theme module, `crates/uqview/src/uq_theme.rs`); it also catches uQ swapping the whole theme folder.
- AppStream metadata, so software centres show uQview.

## 0.1.2

**Tabs.** One uQview window per session: a picture opened while uQview is open (from the file
manager, uQ's screenshot preview, Open… or a drop) gets its own tab in that window and brings it
forward, instead of starting a second uQview. Each tab keeps its own folder, place and Mark up, so
marks in one tab stay as they are while you look at another; a dot on a tab marks unsaved marks.
A picture already open in a tab is shown there rather than opened twice. `Ctrl+W` closes a tab
(middle-click or × too), `Ctrl+Tab`/`Ctrl+Shift+Tab` or `Ctrl+PgDown`/`Ctrl+PgUp` switch, + opens
pictures in a new tab. The tab row shows once two or more tabs are open.

**Never lose marks.** Closing Mark up, a tab or the window with marks not yet saved asks *Save
your marks?* with Save (Enter), Discard and Cancel (Esc). Save saves as the settings say (a copy
by default) and then carries on closing.

Dialogs, menus and tooltips now use uQ's colours (they were drawn in the default light style).
`uqview --new-window` opens a separate window regardless.

## 0.1.1

Renamed from Qview to uQview: the command, the package, the desktop entry
(`io.github.asafelobotomy.uqview`), the settings file (`~/.config/uqview/config.toml`) and the
uQ Settings page are now `uqview`, because the AUR's `qview` is another app (qView).

## 0.1.0

First release: view, zoom and step through a folder; Mark up (pen, highlighter, arrow, line, box,
ellipse, text, numbers, pixelate, crop) saved as a copy, over the original or to the clipboard;
Set as wallpaper through uQ; copy; trash with undo; details; uQ theme; uQ Settings page.
