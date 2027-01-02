//! Reviewed snapshot of https://allchans.org/ on 2026-12-31.
//! No requests are made until the user chooses a site.
use super::model::{Board, MediaLayout, PostEngine, Schema, Site};
use serde::{Deserialize, Serialize};
use std::sync::LazyLock;

#[derive(Deserialize, Serialize)]
pub struct Entry {
    pub name: String,
    pub url: String,
    /// HTTP result at review time. Zero means no response.
    pub status: u16,
    #[serde(default)]
    pub challenge: bool,
    pub preset: Option<String>,
    pub engine: Option<Schema>,
    #[serde(default)]
    pub origin: String,
    thumb: Option<String>,
    #[serde(default)]
    layout: MediaLayout,
    #[serde(default)]
    pub boards: Vec<String>,
}

pub static DIRECTORY: LazyLock<Vec<Entry>> = LazyLock::new(|| {
    serde_json::from_str(include_str!("allchans.json")).expect("valid bundled directory")
});

impl Entry {
    pub fn native_site(&self) -> Option<Site> {
        if let Some(id) = &self.preset {
            return super::sites::preset(id);
        }
        let schema = self.engine?;
        let host = url::Url::parse(&self.origin).ok()?;
        Some(Site {
            id: format!("allchans-{}", host.host_str()?),
            name: self.name.clone(),
            schema,
            site_origin: self.origin.clone(),
            api_origin: self.origin.clone(),
            media_origin: self.origin.clone(),
            favicon: format!("{}/favicon.ico", self.origin),
            is_custom: true,
            nsfw: true,
            media_layout: self.layout,
            thumb_ext: self.thumb.clone(),
            post_engine: if schema == Schema::Lynxchan {
                PostEngine::Lynxchan
            } else {
                PostEngine::External
            },
            default_boards: self.boards.iter().map(|b| Board::new(b, "")).collect(),
            ..Default::default()
        })
    }
}

#[test]
fn directory_is_consistent() {
    let mut urls = std::collections::HashSet::new();
    let mut ids = std::collections::HashSet::new();
    for entry in DIRECTORY.iter() {
        let url = url::Url::parse(&entry.url).unwrap();
        assert!(matches!(url.scheme(), "http" | "https") && url.host_str().is_some());
        assert!(urls.insert(&entry.url));
        if entry.engine.is_some() || entry.preset.is_some() {
            let site = entry.native_site().unwrap();
            assert!(ids.insert(site.id));
            if site.is_custom {
                assert!(!site.default_boards.is_empty());
            }
        }
    }
    assert_eq!(urls.len(), 120);
}
