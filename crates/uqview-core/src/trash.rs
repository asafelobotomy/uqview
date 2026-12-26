//! Moving a picture to the trash (the freedesktop.org trash in your home, the one file managers
//! show), and putting it back. Only same-filesystem moves are done here; for a picture on
//! another drive [`trash`] says so and the caller falls back to `gio trash`.

use std::io;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

/// A picture in the trash, enough to put it back.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Trashed {
    pub original: PathBuf,
    pub file: PathBuf,
    pub info: PathBuf,
}

#[derive(Debug)]
pub enum TrashError {
    /// The picture is on another filesystem than the home trash.
    OtherDrive,
    Io(io::Error),
}

impl std::fmt::Display for TrashError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::OtherDrive => write!(f, "the picture is on another drive"),
            Self::Io(e) => write!(f, "{e}"),
        }
    }
}

impl std::error::Error for TrashError {}

/// `$XDG_DATA_HOME/Trash`, else `~/.local/share/Trash`.
pub fn home_trash() -> Option<PathBuf> {
    let data = std::env::var_os("XDG_DATA_HOME")
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
        .or_else(|| std::env::var_os("HOME").map(|h| PathBuf::from(h).join(".local/share")))?;
    Some(data.join("Trash"))
}

/// Move `file` into `trash` (a trash folder with `files/` and `info/`).
pub fn trash_into(file: &Path, trash: &Path) -> Result<Trashed, TrashError> {
    let files = trash.join("files");
    let info_dir = trash.join("info");
    std::fs::create_dir_all(&files).map_err(TrashError::Io)?;
    std::fs::create_dir_all(&info_dir).map_err(TrashError::Io)?;
    let name = file
        .file_name()
        .ok_or_else(|| TrashError::Io(io::Error::other("not a file")))?
        .to_string_lossy()
        .into_owned();
    let (stem, ext) = match name.rfind('.') {
        Some(i) if i > 0 => (&name[..i], &name[i..]),
        _ => (name.as_str(), ""),
    };
    // The info file is created first and exclusively, so two trashings never pick one name.
    for n in 1..10_000 {
        let candidate = if n == 1 {
            name.clone()
        } else {
            format!("{stem}.{n}{ext}")
        };
        let info = info_dir.join(format!("{candidate}.trashinfo"));
        let target = files.join(&candidate);
        if target.exists() {
            continue;
        }
        let mut f = match std::fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&info)
        {
            Ok(f) => f,
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => continue,
            Err(e) => return Err(TrashError::Io(e)),
        };
        use std::io::Write;
        let body = format!(
            "[Trash Info]\nPath={}\nDeletionDate={}\n",
            encode_path(file),
            deletion_date(SystemTime::now())
        );
        if let Err(e) = f.write_all(body.as_bytes()) {
            let _ = std::fs::remove_file(&info);
            return Err(TrashError::Io(e));
        }
        return match std::fs::rename(file, &target) {
            Ok(()) => Ok(Trashed {
                original: file.to_path_buf(),
                file: target,
                info,
            }),
            Err(e) => {
                let _ = std::fs::remove_file(&info);
                if e.raw_os_error() == Some(18) {
                    Err(TrashError::OtherDrive)
                } else {
                    Err(TrashError::Io(e))
                }
            }
        };
    }
    Err(TrashError::Io(io::Error::other(
        "the trash has too many files with this name",
    )))
}

/// Move `file` to the home trash.
pub fn trash(file: &Path) -> Result<Trashed, TrashError> {
    let trash = home_trash().ok_or_else(|| TrashError::Io(io::Error::other("no home folder")))?;
    trash_into(file, &trash)
}

/// Put a trashed picture back where it was. Refuses if something else is there now.
pub fn restore(t: &Trashed) -> io::Result<()> {
    if t.original.exists() {
        return Err(io::Error::new(
            io::ErrorKind::AlreadyExists,
            "a file with that name is there now",
        ));
    }
    std::fs::rename(&t.file, &t.original)?;
    let _ = std::fs::remove_file(&t.info);
    Ok(())
}

/// The spec's `Path=`: an absolute path, percent-encoded except for unreserved characters and `/`.
fn encode_path(p: &Path) -> String {
    use std::os::unix::ffi::OsStrExt;
    let mut out = String::new();
    for &b in p.as_os_str().as_bytes() {
        if b.is_ascii_alphanumeric() || b"/-_.~".contains(&b) {
            out.push(b as char);
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

/// `YYYY-MM-DDThh:mm:ss` in local time, as the trash spec asks (file managers show it as the
/// time of deletion, and read it as local).
fn deletion_date(t: SystemTime) -> String {
    let secs = t
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0) as libc::time_t;
    // SAFETY: `tm` is plain data that localtime_r fills in; both pointers are valid for the call.
    let tm = unsafe {
        let mut tm: libc::tm = std::mem::zeroed();
        if libc::localtime_r(&secs, &mut tm).is_null() {
            libc::gmtime_r(&secs, &mut tm);
        }
        tm
    };
    format!(
        "{:04}-{:02}-{:02}T{:02}:{:02}:{:02}",
        tm.tm_year + 1900,
        tm.tm_mon + 1,
        tm.tm_mday,
        tm.tm_hour,
        tm.tm_min,
        tm.tm_sec
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;

    #[test]
    fn trash_and_restore() {
        let t = tempfile::tempdir().unwrap();
        let pic = t.path().join("my pic.png");
        std::fs::write(&pic, "x").unwrap();
        let trash = t.path().join("Trash");
        let a = trash_into(&pic, &trash).unwrap();
        assert!(!pic.exists() && a.file.exists());
        let info = std::fs::read_to_string(&a.info).unwrap();
        assert!(info.contains("my%20pic.png"), "{info}");
        // A second picture of the same name gets its own slot.
        std::fs::write(&pic, "y").unwrap();
        let b = trash_into(&pic, &trash).unwrap();
        assert!(b.file.ends_with("my pic.2.png"), "{:?}", b.file);
        restore(&b).unwrap();
        assert_eq!(std::fs::read_to_string(&pic).unwrap(), "y");
        assert!(!b.info.exists());
        // The first can't come back over it.
        assert!(restore(&a).is_err());
    }

    /// The date is the local one: checked in a child process with its own TZ, since the C
    /// library reads TZ once.
    #[test]
    fn dates_are_local_time() {
        if let Ok(want) = std::env::var("UQVIEW_TEST_DATE") {
            let t = UNIX_EPOCH + Duration::from_secs(1_795_185_144);
            assert_eq!(deletion_date(t), want);
            return;
        }
        for (tz, want) in [
            ("UTC", "2026-11-20T14:32:24"),
            ("Europe/Berlin", "2026-11-20T15:32:24"),
            ("America/New_York", "2026-11-20T09:32:24"),
        ] {
            let out = std::process::Command::new(std::env::current_exe().unwrap())
                .args(["--exact", "trash::tests::dates_are_local_time"])
                .env("TZ", tz)
                .env("UQVIEW_TEST_DATE", want)
                .output()
                .unwrap();
            assert!(
                out.status.success(),
                "{tz}: {}",
                String::from_utf8_lossy(&out.stdout)
            );
        }
    }
}
