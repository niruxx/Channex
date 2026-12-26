//! Remembers the window's size, the pane layout and the last board opened
//! between runs, in `<data dir>/channex/window-state.json`.

use std::path::Path;

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct WindowState {
    pub width: i32,
    pub height: i32,
    pub maximized: bool,
    pub last_site: String,
    pub last_board: String,
    /// Pane widths, in logical pixels.
    pub sidebar_width: i32,
    pub catalog_width: i32,
    pub sidebar_visible: bool,
    pub catalog_visible: bool,
}

impl Default for WindowState {
    fn default() -> Self {
        Self {
            width: 1360,
            height: 860,
            maximized: false,
            last_site: "4chan".into(),
            last_board: "g".into(),
            sidebar_width: 260,
            catalog_width: 390,
            sidebar_visible: true,
            catalog_visible: true,
        }
    }
}

impl WindowState {
    /// Falls back to defaults if the file is missing or unreadable.
    pub fn load(path: &Path) -> Self {
        std::fs::read_to_string(path)
            .ok()
            .and_then(|text| serde_json::from_str(&text).ok())
            .unwrap_or_default()
    }

    pub fn save(&self, path: &Path) -> std::io::Result<()> {
        if let Some(dir) = path.parent() {
            std::fs::create_dir_all(dir)?;
        }
        std::fs::write(path, serde_json::to_string_pretty(self)?)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_gtk_versions_file() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("window-state.json");
        std::fs::write(
            &path,
            r#"{"width": 1000, "height": 700, "maximized": true, "last_site": "lainchan", "last_board": "λ"}"#,
        )
        .unwrap();
        let state = WindowState::load(&path);
        assert_eq!((state.width, state.height), (1000, 700));
        assert!(state.maximized && state.sidebar_visible && state.catalog_visible);
        assert_eq!(state.last_board, "λ");

        state.save(&path).unwrap();
        assert_eq!(WindowState::load(&path), state);
    }

    #[test]
    fn unreadable_file_means_defaults() {
        assert_eq!(
            WindowState::load(Path::new("/nonexistent/x.json")),
            WindowState::default()
        );
    }
}
