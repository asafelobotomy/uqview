# Agent notes for uQview

| Path | What |
|---|---|
| `crates/uqview-core` | pure: `folder` (listing, natural sort), `config`, `trash` (freedesktop home trash + undo), `markup` (copy names), `defaults` (MIME types, xdg-mime), `wallpaper` (uqctl command), `args` |
| `crates/uqview` | the `uqview` binary: cxx-qt `Backend` (`src/backend.rs`, one per tab), C++ picture work (`cpp/`: clipboard, image info, mark-up renderer `paint.cpp` shared by the preview `MarkupCanvas` and the saved file), QML in `qml/` (`logic.js` holds the pure rules) |
| PDFs | `cpp/pdf.cpp` (`PdfDocument`: loads in the background, page sizes, details, contents, links, text, search) and `cpp/pdfpage.cpp` (`PdfPage`: one page rendered on the shared render threads, one poppler document per thread, `pdfshared.h`); QML `PdfView` (pages in a Flickable, only those near the view loaded), `PdfBar`, `PdfFind`, `PdfSide`; pure rules in `qml/pdf.js` (tests/gui/pdf.test.mjs). AppView shows PdfView in place of the picture when the file is a PDF; a PDF opens on its own, never among a folder's pictures |
| Print | `cpp/portalprint.{h,cpp}` (the portal's PreparePrint and Print calls, no printer code; the same file is in uQword) and `cpp/printer.{h,cpp}` (`Printer` for QML: the PDF of a picture, or of the pages asked for); `qml/PrintJob.qml`. Test: `sh tests/gui/print.sh target/debug/uqview` (needs python-gobject, poppler) |
| `uq/pages/uqview` | the uQ Settings page (`uq_api` 3), everything through `uqview config` / `uqview default` |

Rules: keep `uqview-core` pure (no Qt, no processes); the window starts fast, so no Kirigami;
marks are stored in picture pixels and drawn by `cpp/paint.cpp` only; keep every file within 400
lines of code (`scripts/check-loc.sh`). Never open a picture on the window's thread before `details` has come (an open can block for minutes:
`tests/gui/held.sh`). Never touch a poppler document from two threads at once.
Verify: `cargo fmt --all --check && cargo clippy --all-targets -- -D warnings && cargo test`,
`node --test tests/*/*.test.mjs`, and on Arch `cargo clippy -p uqview -- -D warnings` (needs
`poppler-qt6`) and `sh tests/gui/turn.sh target/debug/uqview` (Xvfb, xdotool). A new key goes in
`qml/KeysHelp.qml` too.

Releasing: bump `version` in Cargo.toml (and CHANGELOG) in a PR; merging it makes
`tag-release.yml` tag it and start `release.yml`, whose `aur` job uploads the AUR files.
