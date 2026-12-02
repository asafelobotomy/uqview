//! "Open pictures (and PDFs) with uQview": the types uqview's desktop entry lists, and the
//! `xdg-mime` commands that check and set it as their default app.

pub const DESKTOP_ID: &str = "io.github.asafelobotomy.uqview.desktop";

/// Every type in the desktop entry's MimeType (packaging/desktop), in that order. The first
/// two decide whether uqview counts as the default.
pub const MIMES: &[&str] = &[
    "image/png",
    "image/jpeg",
    "image/gif",
    "image/webp",
    "image/bmp",
    "image/tiff",
    "image/svg+xml",
    "image/avif",
    "image/heif",
    "image/heic",
    "image/jxl",
    "image/apng",
    "image/x-icon",
    "image/vnd.microsoft.icon",
    "image/x-tga",
    "image/x-portable-anymap",
    "image/x-portable-bitmap",
    "image/x-portable-graymap",
    "image/x-portable-pixmap",
    "image/x-xbitmap",
    "image/x-xpixmap",
    "image/x-exr",
    "image/x-dds",
    "image/qoi",
    "image/jp2",
    "image/vnd.adobe.photoshop",
    "image/x-xcf",
];

/// PDF documents, listed after the pictures in the desktop entry.
pub const PDF_MIMES: &[&str] = &["application/pdf"];

/// Which types `uqview default set` claims.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kinds {
    Pictures,
    Pdf,
    Both,
}

/// `xdg-mime default <uqview> <the types of kinds>`.
pub fn set_argv(kinds: Kinds) -> Vec<String> {
    let mut v = vec!["xdg-mime".to_string(), "default".into(), DESKTOP_ID.into()];
    if kinds != Kinds::Pdf {
        v.extend(MIMES.iter().map(|m| m.to_string()));
    }
    if kinds != Kinds::Pictures {
        v.extend(PDF_MIMES.iter().map(|m| m.to_string()));
    }
    v
}

/// Whether the answers of `xdg-mime query default` for PNG and JPEG name uqview.
pub fn is_default(png: &str, jpeg: &str) -> bool {
    png.trim() == DESKTOP_ID && jpeg.trim() == DESKTOP_ID
}

/// Whether the answer of `xdg-mime query default application/pdf` names uqview.
pub fn is_pdf_default(pdf: &str) -> bool {
    pdf.trim() == DESKTOP_ID
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn desktop_entry_lists_every_type() {
        let entry =
            include_str!("../../../packaging/desktop/io.github.asafelobotomy.uqview.desktop");
        let line = entry.lines().find(|l| l.starts_with("MimeType=")).unwrap();
        let listed: Vec<&str> = line["MimeType=".len()..]
            .split(';')
            .filter(|s| !s.is_empty())
            .collect();
        let all: Vec<&str> = MIMES.iter().chain(PDF_MIMES).copied().collect();
        assert_eq!(listed, all);
        assert_eq!(
            &set_argv(Kinds::Both)[..3],
            ["xdg-mime", "default", DESKTOP_ID]
        );
        assert_eq!(set_argv(Kinds::Both).len(), 3 + all.len());
        assert_eq!(set_argv(Kinds::Pdf)[3..], ["application/pdf"]);
        assert!(
            !set_argv(Kinds::Pictures)
                .iter()
                .any(|m| m == "application/pdf")
        );
        assert!(is_pdf_default(&format!("{DESKTOP_ID}\n")));
        assert!(!is_pdf_default("okularApplication_pdf.desktop"));
        assert!(is_default(&format!("{DESKTOP_ID}\n"), DESKTOP_ID));
        assert!(!is_default("org.kde.gwenview.desktop", DESKTOP_ID));
    }
}
