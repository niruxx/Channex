//! Remote images that are shown small and often (thumbnails, site icons),
//! with the raw files cached in `<cache dir>/channex/thumbnails/`. The
//! cache is cleared on the schedule and size limit set in Preferences. At
//! most 8 downloads run at once so a 150-thread catalog doesn't open 150
//! connections. Full-size images and videos are never stored.

use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

use tokio::sync::Semaphore;

use crate::data::cache::{CachedFile, files_to_evict};
use crate::data::http::{FetchError, HttpClient};

const MAX_PARALLEL: usize = 8;

/// Set to give up on a request that's no longer needed (its view was
/// scrolled away) before it takes a download slot.
pub type CancelFlag = Arc<AtomicBool>;

#[derive(Debug, Clone)]
pub struct ImageCache {
    dir: PathBuf,
    client: HttpClient,
    slots: Arc<Semaphore>,
}

impl ImageCache {
    pub fn new(dir: PathBuf, client: HttpClient) -> Self {
        Self {
            dir,
            client,
            slots: Arc::new(Semaphore::new(MAX_PARALLEL)),
        }
    }

    pub fn dir(&self) -> &Path {
        &self.dir
    }

    /// The image's bytes, from disk if cached. `None` if it was cancelled.
    pub async fn fetch(
        &self,
        url: &str,
        cancelled: &CancelFlag,
    ) -> Result<Option<Vec<u8>>, FetchError> {
        let path = self.dir.join(cache_name(url));
        if let Ok(bytes) = tokio::fs::read(&path).await {
            // Mark it as recently used: the size limit evicts the least
            // recently used images first.
            if let Ok(file) = std::fs::File::options().append(true).open(&path) {
                let _ = file.set_modified(SystemTime::now());
            }
            return Ok(Some(bytes));
        }
        let _slot = self.slots.acquire().await;
        if cancelled.load(Ordering::Relaxed) {
            return Ok(None);
        }
        let bytes = self.client.get_bytes(url).await?;
        let _ = self.write(&path, &bytes).await;
        Ok(Some(bytes))
    }

    /// Written under a temporary name first, so another request never
    /// reads half a file.
    async fn write(&self, path: &Path, bytes: &[u8]) -> std::io::Result<()> {
        use std::sync::atomic::AtomicU64;
        static NEXT: AtomicU64 = AtomicU64::new(0);
        tokio::fs::create_dir_all(&self.dir).await?;
        let tmp = path.with_extension(format!("tmp{}", NEXT.fetch_add(1, Ordering::Relaxed)));
        tokio::fs::write(&tmp, bytes).await?;
        tokio::fs::rename(tmp, path).await
    }

    /// Every cached file with its size and last-used time.
    fn list(&self) -> Vec<(PathBuf, CachedFile)> {
        let Ok(entries) = std::fs::read_dir(&self.dir) else {
            return Vec::new();
        };
        entries
            .flatten()
            .filter_map(|entry| {
                let meta = entry.metadata().ok()?;
                if !meta.is_file() {
                    return None;
                }
                let modified = meta
                    .modified()
                    .ok()
                    .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
                    .map_or(0, |d| d.as_secs() as i64);
                Some((
                    entry.path(),
                    CachedFile {
                        size: meta.len(),
                        modified,
                    },
                ))
            })
            .collect()
    }

    /// Bytes used on disk. Blocking.
    pub fn usage(&self) -> u64 {
        self.list().iter().map(|(_, f)| f.size).sum()
    }

    /// Deletes every cached image. Blocking.
    pub fn clear(&self) {
        for (path, _) in self.list() {
            let _ = std::fs::remove_file(path);
        }
    }

    /// Evicts the least recently used images over `limit_mb` (0 = no
    /// limit). Blocking.
    pub fn enforce_limit(&self, limit_mb: u32) {
        if limit_mb == 0 {
            return;
        }
        self.enforce_limit_bytes(u64::from(limit_mb) * 1024 * 1024);
    }

    fn enforce_limit_bytes(&self, limit: u64) {
        let files = self.list();
        let infos: Vec<CachedFile> = files.iter().map(|(_, f)| f.clone()).collect();
        for i in files_to_evict(&infos, limit) {
            let _ = std::fs::remove_file(&files[i].0);
        }
    }
}

/// FNV-1a: a stable file name per URL (std's hasher isn't guaranteed
/// stable across Rust versions). Same names as the GTK version, so its
/// cache carries over.
fn cache_name(url: &str) -> String {
    let mut hash: u64 = 0xcbf2_9ce4_8422_2325;
    for byte in url.bytes() {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0100_0000_01b3);
    }
    format!("{hash:016x}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn usage_limit_and_clear() {
        let dir = tempfile::tempdir().unwrap();
        let cache = ImageCache::new(dir.path().join("thumbs"), HttpClient::new().unwrap());
        assert_eq!(cache.usage(), 0, "a missing folder is just empty");
        std::fs::create_dir_all(cache.dir()).unwrap();
        for (i, name) in ["old", "mid", "new"].iter().enumerate() {
            let path = cache.dir().join(name);
            std::fs::write(&path, [0; 100]).unwrap();
            let time = UNIX_EPOCH + std::time::Duration::from_secs(1000 + i as u64);
            std::fs::File::options()
                .append(true)
                .open(&path)
                .unwrap()
                .set_modified(time)
                .unwrap();
        }
        assert_eq!(cache.usage(), 300);
        cache.enforce_limit_bytes(250);
        assert_eq!(cache.usage(), 200);
        assert!(!cache.dir().join("old").exists(), "oldest goes first");
        cache.clear();
        assert_eq!(cache.usage(), 0);
    }
}
