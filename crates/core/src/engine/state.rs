//! App-wide state: the settings/bookmarks store, the HTTP client, each
//! site's board list, downloads and the image cache. Everything that
//! changes it goes through here, and every change is announced as an
//! [`Event`] so views can stay in sync.

use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::{Arc, Mutex, MutexGuard};
use std::time::{SystemTime, UNIX_EPOCH};

use serde_json::Value;

use super::download_manager::{DownloadEvent, DownloadManager};
use super::images::ImageCache;
use super::runtime;
use super::window_state::WindowState;
use crate::data::adapters;
use crate::data::cache::clear_due;
use crate::data::http::{FetchError, HttpClient};
use crate::data::model::{Board, Post, Site};
use crate::data::sites;
use crate::data::store::{AppData, LoadOutcome, Settings, Store};

/// Where the app keeps things.
#[derive(Debug, Clone)]
pub struct Paths {
    /// Settings, bookmarks and window state (`~/.local/share/channex`).
    pub data: PathBuf,
    /// Disposable files (`~/.cache/channex`).
    pub cache: PathBuf,
    /// Used until the user chooses a download folder.
    pub default_downloads: PathBuf,
    /// The first Qt version's data file, imported on first run.
    pub legacy_data_file: Option<PathBuf>,
}

/// Something changed. Sent from whichever thread changed it.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Event {
    /// Any setting, including custom sites.
    Settings,
    Bookmarks,
    /// This site's board list started loading, loaded or failed.
    Boards(String),
    Downloads,
    /// This download job has nothing left to do.
    JobFinished(u64),
}

/// One site's board list as the sidebar sees it.
#[derive(Debug, Clone, Default)]
pub struct BoardList {
    /// Discovered boards merged with the site's built-in ones.
    pub boards: Vec<Board>,
    pub loading: bool,
    /// Why discovery failed (the built-in boards are shown instead).
    pub error: Option<String>,
}

/// Returns `false` once it no longer wants events.
type Listener = Arc<Mutex<dyn Fn(&Event) -> bool + Send>>;

#[derive(Default)]
struct Listeners(Mutex<Vec<Listener>>);

impl Listeners {
    fn emit(&self, event: &Event) {
        // Called without the list locked, so a listener may add another. The
        // list itself stays in place: another thread's event at the same
        // moment has to find it.
        let listeners = self.0.lock().unwrap().clone();
        let gone: Vec<_> = listeners
            .iter()
            .filter(|l| !l.lock().unwrap()(event))
            .collect();
        if !gone.is_empty() {
            let mut current = self.0.lock().unwrap();
            current.retain(|l| !gone.iter().any(|g| Arc::ptr_eq(g, l)));
        }
    }
}

pub struct State {
    paths: Paths,
    store: Mutex<Store>,
    http: HttpClient,
    boards: Mutex<HashMap<String, BoardList>>,
    listeners: Arc<Listeners>,
    downloads: DownloadManager,
    images: ImageCache,
}

impl State {
    /// Opens the store (importing older data on first run). The outcome
    /// says what happened, for a one-time notice.
    pub fn open(paths: Paths) -> Result<(Arc<Self>, LoadOutcome), String> {
        let http = HttpClient::new().map_err(|e| e.to_string())?;
        let file = paths.data.join("channex.json");
        let (store, outcome) = match Store::open(&file, paths.legacy_data_file.as_deref()) {
            Ok(result) => result,
            Err(err) => {
                eprintln!("channex: couldn't open {}: {err}", file.display());
                // Keep running with defaults rather than not at all.
                let fallback = std::env::temp_dir().join("channex-fallback.json");
                let (store, _) = Store::open(fallback, None).map_err(|e| e.to_string())?;
                (store, LoadOutcome::Loaded)
            }
        };
        let listeners = Arc::new(Listeners::default());
        let for_downloads = listeners.clone();
        let downloads = DownloadManager::new(http.clone(), move |event| {
            for_downloads.emit(&match event {
                DownloadEvent::Changed => Event::Downloads,
                DownloadEvent::Finished(id) => Event::JobFinished(id),
            });
        });
        let images = ImageCache::new(paths.cache.join("thumbnails"), http.clone());
        let state = Arc::new(Self {
            paths,
            store: Mutex::new(store),
            http,
            boards: Mutex::default(),
            listeners,
            downloads,
            images,
        });
        Ok((state, outcome))
    }

    pub fn http(&self) -> HttpClient {
        self.http.clone()
    }

    pub fn downloads(&self) -> &DownloadManager {
        &self.downloads
    }

    pub fn images(&self) -> &ImageCache {
        &self.images
    }

    /// Calls `listener` for every change until it returns `false`.
    pub fn subscribe(&self, listener: impl Fn(&Event) -> bool + Send + 'static) {
        let mut listeners = self.listeners.0.lock().unwrap();
        listeners.push(Arc::new(Mutex::new(listener)));
    }

    fn store(&self) -> MutexGuard<'_, Store> {
        self.store.lock().unwrap()
    }

    /// Reads settings and bookmarks.
    pub fn read<R>(&self, f: impl FnOnce(&AppData) -> R) -> R {
        f(self.store().data())
    }

    fn update<R>(&self, f: impl FnOnce(&mut AppData) -> R) -> R {
        let mut result = None;
        if let Err(err) = self.store().update(|d| result = Some(f(d))) {
            eprintln!("channex: couldn't save settings: {err}");
        }
        result.expect("update closure ran")
    }

    /// Changes settings, saves, and announces it.
    pub fn update_settings<R>(&self, f: impl FnOnce(&mut Settings) -> R) -> R {
        let result = self.update(|d| f(&mut d.settings));
        self.listeners.emit(&Event::Settings);
        result
    }

    /// Changes one setting by its JSON name. Unknown names and values of
    /// the wrong type are refused.
    pub fn set_setting(self: &Arc<Self>, key: &str, value: Value) -> Result<(), String> {
        let changed = self.update(|d| {
            let mut json = serde_json::to_value(&d.settings).map_err(|e| e.to_string())?;
            let slot = json
                .get_mut(key)
                .ok_or_else(|| format!("no setting called {key}"))?;
            if *slot == value {
                return Ok(false);
            }
            *slot = value;
            d.settings = serde_json::from_value(json).map_err(|e| e.to_string())?;
            Ok::<_, String>(true)
        })?;
        if changed {
            self.listeners.emit(&Event::Settings);
            if key == "cacheSizeLimitMb" {
                // Apply a lower limit right away.
                self.maintain_cache();
            }
        }
        Ok(())
    }

    /// Changes bookmarks, saves, and announces it.
    pub fn update_bookmarks<R>(&self, f: impl FnOnce(&mut AppData) -> R) -> R {
        let result = self.update(f);
        self.listeners.emit(&Event::Bookmarks);
        result
    }

    /// Notes a thread's current reply count on its bookmark, if it has
    /// one. Counted as seen when the thread itself is open; otherwise the
    /// difference shows as new replies.
    pub fn note_replies(&self, site: &str, board: &str, thread: &str, replies: u32, seen: bool) {
        let differs = self.read(|d| {
            d.bookmark(site, board, thread).is_some_and(|b| {
                b.reply_count != replies || (seen && b.last_seen_reply_count != replies)
            })
        });
        if differs {
            self.update_bookmarks(|d| {
                if seen {
                    d.mark_seen(site, board, thread, replies);
                } else {
                    d.note_reply_count(site, board, thread, replies);
                }
            });
        }
    }

    /// Notes the reply counts of any bookmarked threads in a catalog that
    /// was just fetched, at no extra cost to the site.
    pub fn note_catalog(&self, site: &str, board: &str, posts: &[Post]) {
        let bookmarked: Vec<String> = self.read(|d| {
            d.bookmarks
                .iter()
                .filter(|b| b.site_id == site && b.board_code == board)
                .map(|b| b.thread_id.clone())
                .collect()
        });
        for post in posts.iter().filter(|p| bookmarked.contains(&p.thread_id)) {
            self.note_replies(site, board, &post.thread_id, post.reply_count, false);
        }
    }

    /// Fetches every bookmarked thread, one after another, to update its
    /// reply count. Returns how many couldn't be checked.
    pub async fn check_bookmarks(self: Arc<Self>) -> usize {
        let bookmarks = self.read(|d| d.bookmarks.clone());
        let mut failed = 0;
        for b in bookmarks {
            let Some(site) = self.site(&b.site_id) else {
                failed += 1;
                continue;
            };
            // A booru post has no replies to count.
            if site.schema == crate::data::model::Schema::Booru {
                continue;
            }
            match adapters::fetch_thread(&self.http, &site, &b.board_code, &b.thread_id).await {
                Ok(t) => {
                    let replies = t.replies.len() as u32;
                    self.note_replies(&b.site_id, &b.board_code, &b.thread_id, replies, false);
                }
                Err(_) => failed += 1,
            }
        }
        failed
    }

    /// Presets followed by custom sites.
    pub fn sites(&self) -> Vec<Site> {
        self.read(|data| {
            let mut sites = sites::all_sites(&data.settings.custom_sites);
            for site in sites.iter_mut().filter(|s| s.id == "gelbooru") {
                site.api_user_id = data.settings.gelbooru_user_id.clone();
                site.api_key = data.settings.gelbooru_api_key.clone();
            }
            sites
        })
    }

    pub fn site(&self, id: &str) -> Option<Site> {
        self.sites().into_iter().find(|s| s.id == id)
    }

    /// The site's board list as last loaded. Starts a load the first time
    /// a site is asked for.
    pub fn boards(self: &Arc<Self>, site_id: &str) -> BoardList {
        let cached = self.boards.lock().unwrap().get(site_id).cloned();
        cached.unwrap_or_else(|| {
            self.load_boards(site_id);
            let boards = self.boards.lock().unwrap();
            boards.get(site_id).cloned().unwrap_or_default()
        })
    }

    /// (Re)fetches a site's boards in the background.
    pub fn load_boards(self: &Arc<Self>, site_id: &str) {
        let Some(site) = self.site(site_id) else {
            return;
        };
        {
            let mut boards = self.boards.lock().unwrap();
            let entry = boards.entry(site_id.to_owned()).or_default();
            if entry.loading {
                return;
            }
            entry.loading = true;
            if entry.boards.is_empty() {
                entry.boards = sites::merge_default_boards(Vec::new(), &site.default_boards);
            }
        }
        self.listeners.emit(&Event::Boards(site_id.to_owned()));
        let this = self.clone();
        runtime::spawn(async move {
            let result = adapters::fetch_boards(&this.http, &site).await;
            this.finish_boards(&site, result);
        });
    }

    fn finish_boards(&self, site: &Site, result: Result<Vec<Board>, FetchError>) {
        let (found, error) = match result {
            Ok(found) => (found, None),
            Err(err) => (Vec::new(), Some(err.to_string())),
        };
        let list = BoardList {
            boards: sites::merge_default_boards(found, &site.default_boards),
            loading: false,
            error,
        };
        self.boards.lock().unwrap().insert(site.id.clone(), list);
        self.listeners.emit(&Event::Boards(site.id.clone()));
    }

    /// Where downloads go: the folder chosen in Preferences, else the
    /// default.
    pub fn download_dir(&self) -> PathBuf {
        let chosen = self.read(|d| d.settings.download_dir.trim().to_owned());
        if chosen.is_empty() {
            self.paths.default_downloads.clone()
        } else {
            PathBuf::from(chosen)
        }
    }

    pub fn window_state(&self) -> WindowState {
        WindowState::load(&self.paths.data.join("window-state.json"))
    }

    pub fn save_window_state(&self, state: &WindowState) {
        if let Err(err) = state.save(&self.paths.data.join("window-state.json")) {
            eprintln!("channex: couldn't save window state: {err}");
        }
    }

    /// Deletes every cached image and restarts the clearing schedule.
    /// Blocking.
    pub fn clear_cache(&self) {
        self.images.clear();
        self.update_settings(|s| s.cache_last_cleared = now_secs());
    }

    /// Applies the cache's schedule and size limit once, in the
    /// background.
    pub fn maintain_cache(self: &Arc<Self>) {
        let (interval, limit_mb, last) = self.read(|d| {
            let s = &d.settings;
            (
                s.cache_clear_interval,
                s.cache_size_limit_mb,
                s.cache_last_cleared,
            )
        });
        if last == 0 {
            // First run with these settings: start the schedule's clock.
            self.update_settings(|s| s.cache_last_cleared = now_secs());
        }
        let this = self.clone();
        runtime::spawn_blocking(move || {
            if clear_due(interval, last, now_secs()) {
                this.clear_cache();
            } else {
                this.images.enforce_limit(limit_mb);
            }
        });
    }
}

pub fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_millis() as i64)
}

fn now_secs() -> i64 {
    now_ms() / 1000
}
