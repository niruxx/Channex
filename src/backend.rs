//! The app's one [`State`], and the `Backend` singleton in front of it.

use std::path::PathBuf;
use std::pin::Pin;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, OnceLock};
use std::time::Duration;

use channex_core::data::allchans::DIRECTORY;
use channex_core::data::model::{BooruApi, MediaLayout, Schema, Site};
use channex_core::data::sites::{CustomSiteInput, custom_site, resolve_thread_url};
use channex_core::data::store::{LoadOutcome, legacy_qt_data_file};
use channex_core::engine::runtime;
use channex_core::engine::state::{Event, Paths, State, now_ms};
use channex_core::view::{format_size, job_finished_text, playback_error_text};
use cxx_qt::{Initialize, Threading};
use cxx_qt_lib::{QString, QVariant};
use serde_json::{Value, json};

use crate::convert::{from_qml, to_qml};
use crate::ffi::ffi;

/// How often the image cache's schedule and size limit are checked.
const CACHE_CHECK: Duration = Duration::from_secs(10 * 60);

static STATE: OnceLock<Arc<State>> = OnceLock::new();
static NOTICE: OnceLock<String> = OnceLock::new();

/// The app's state. Only for use once `start_backend` has succeeded.
pub fn state() -> &'static Arc<State> {
    STATE.get().expect("the backend has started")
}

/// `QStandardPaths` locations.
mod location {
    pub const GENERIC_DATA: i32 = 11;
    pub const DOWNLOAD: i32 = 14;
    pub const GENERIC_CACHE: i32 = 15;
}

/// Opens settings and bookmarks. Returns what went wrong, if anything.
pub fn start_backend() -> QString {
    let path = |location| PathBuf::from(ffi::standard_path(location).to_string());
    let paths = Paths {
        data: path(location::GENERIC_DATA).join("channex"),
        cache: path(location::GENERIC_CACHE).join("channex"),
        default_downloads: path(location::DOWNLOAD).join("Channex"),
        legacy_data_file: legacy_qt_data_file(),
    };
    let (state, outcome) = match State::open(paths) {
        Ok(opened) => opened,
        Err(err) => return QString::from(&err),
    };
    let _ = NOTICE.set(match outcome {
        LoadOutcome::Loaded => String::new(),
        LoadOutcome::ImportedFromQt => {
            "Imported your settings and bookmarks from the previous version".to_owned()
        }
        LoadOutcome::Corrupt { backup } => format!(
            "Settings couldn't be read and were reset. The old file was kept as {}",
            backup.file_name().unwrap_or_default().to_string_lossy()
        ),
    });
    let _ = STATE.set(state.clone());
    runtime::spawn(async move {
        loop {
            state.maintain_cache();
            tokio::time::sleep(CACHE_CHECK).await;
        }
    });
    QString::default()
}

/// Stops running downloads, so that no half-written files are left.
pub fn stop_backend() {
    let downloads = state().downloads();
    for job in downloads.jobs().iter().filter(|j| !j.finished()) {
        downloads.cancel(job.id);
    }
}

/// Calls `apply` on a QML object on the UI thread whenever an event that
/// `wanted` picks happens, until the object is gone. Events that pile up
/// before the UI thread gets to them count once, and `delay` spreads out
/// those that come in quick succession.
pub fn follow<T>(
    object: &Pin<&mut T>,
    delay: Duration,
    wanted: impl Fn(&Event) -> bool + Send + 'static,
    apply: fn(Pin<&mut T>),
) where
    T: Threading + 'static,
{
    let thread = object.qt_thread();
    let pending = Arc::new(AtomicBool::new(false));
    let gone = Arc::new(AtomicBool::new(false));
    state().subscribe(move |event| {
        if gone.load(Ordering::SeqCst) {
            return false;
        }
        if !wanted(event) || pending.swap(true, Ordering::SeqCst) {
            return true;
        }
        let (thread, pending, gone_too) = (thread.clone(), pending.clone(), gone.clone());
        let queue = move || {
            let result = thread.queue(move |object| {
                pending.store(false, Ordering::SeqCst);
                apply(object);
            });
            if result.is_err() {
                gone_too.store(true, Ordering::SeqCst);
            }
        };
        if delay.is_zero() {
            queue();
        } else {
            runtime::spawn(async move {
                tokio::time::sleep(delay).await;
                queue();
            });
        }
        true
    });
}

#[derive(Default)]
pub struct BackendRust {
    pub(crate) settings: QVariant,
    pub(crate) sites: QVariant,
    pub(crate) download_dir: QString,
    pub(crate) bookmark_count: i32,
    pub(crate) unread_count: i32,
    pub(crate) active_downloads: i32,
    pub(crate) cache_usage: QString,
    pub(crate) checking_bookmarks: bool,
    pub(crate) start_notice: QString,
}

impl Initialize for ffi::Backend {
    fn initialize(mut self: Pin<&mut Self>) {
        self.as_mut()
            .set_start_notice(QString::from(NOTICE.get().map_or("", String::as_str)));
        self.as_mut().update_settings();
        self.as_mut().update_bookmarks();
        let now = Duration::ZERO;
        follow(&self, now, |e| *e == Event::Settings, Self::update_settings);
        follow(
            &self,
            now,
            |e| *e == Event::Bookmarks,
            Self::update_bookmarks,
        );
        let shortly = Duration::from_millis(50);
        follow(
            &self,
            shortly,
            |e| *e == Event::Downloads,
            Self::update_downloads,
        );

        let thread = self.qt_thread();
        state().subscribe(move |event| {
            let Event::JobFinished(id) = event else {
                return true;
            };
            let Some(job) = state().downloads().job(*id) else {
                return true;
            };
            let (text, folder) = (
                job_finished_text(&job),
                job.dir.to_string_lossy().into_owned(),
            );
            thread
                .queue(move |backend| {
                    backend.job_finished(QString::from(&text), QString::from(&folder));
                })
                .is_ok()
        });
    }
}

/// What the site switcher and settings show of a site.
fn site_value(site: &Site) -> Value {
    json!({
        "id": site.id,
        "name": site.name,
        "nsfw": site.nsfw,
        "custom": site.is_custom,
        "booruApi": site.booru_api,
        "booru": site.schema == Schema::Booru,
        "engine": match site.schema {
            Schema::Yotsuba => "4chan-style",
            Schema::Lynxchan => "LynxChan",
            Schema::Makaba => "Makaba",
            Schema::Jschan => "jsChan",
            Schema::Booru => "Booru",
        },
        "takesReplies": site.post_engine == channex_core::data::model::PostEngine::Lynxchan,
        "address": site.site_origin,
        "favicon": site.favicon,
        "initials": initials(&site.name),
    })
}

/// "4chan" → "4", "Endchan Next" → "EN".
fn initials(name: &str) -> String {
    name.split_whitespace()
        .filter_map(|word| word.chars().next())
        .take(2)
        .flat_map(char::to_uppercase)
        .collect()
}

impl ffi::Backend {
    fn update_settings(mut self: Pin<&mut Self>) {
        let settings = state().read(|d| to_qml(&d.settings));
        self.as_mut().set_settings(settings);
        let sites: Vec<Value> = state().sites().iter().map(site_value).collect();
        self.as_mut().set_sites(to_qml(&sites));
        let dir = state().download_dir();
        self.as_mut()
            .set_download_dir(QString::from(dir.to_string_lossy().as_ref()));
        self.tags_changed();
    }

    fn update_bookmarks(mut self: Pin<&mut Self>) {
        let (count, unread) = state().read(|d| {
            let unread = d.bookmarks.iter().filter(|b| b.new_replies() > 0).count();
            (d.bookmarks.len() as i32, unread as i32)
        });
        self.as_mut().set_bookmark_count(count);
        self.set_unread_count(unread);
    }

    fn update_downloads(self: Pin<&mut Self>) {
        self.set_active_downloads(state().downloads().active_count() as i32);
    }

    pub fn set_setting(&self, key: &QString, value: &QVariant) {
        let mut value = from_qml(value);
        // QML has only one kind of number; settings are whole ones.
        if let Some(whole) = value.as_f64().filter(|n| n.fract() == 0.0) {
            value = json!(whole as i64);
        }
        if let Err(err) = state().set_setting(&key.to_string(), value) {
            eprintln!("channex: couldn't change {key}: {err}");
        }
    }

    pub fn directory(&self) -> QVariant {
        to_qml(&*DIRECTORY)
    }

    pub fn add_directory_site(&self, address: &QString) -> QString {
        let address = address.to_string();
        let Some(site) = DIRECTORY
            .iter()
            .find(|e| e.url == address)
            .and_then(|e| e.native_site())
        else {
            return QString::default();
        };
        if let Some(known) = state()
            .sites()
            .iter()
            .find(|s| s.id == site.id || s.site_origin == site.site_origin)
        {
            return QString::from(&known.id);
        }
        let id = QString::from(&site.id);
        state().update_settings(|s| s.custom_sites.push(site));
        id
    }

    pub fn detect_site(&self, address: &QString, serial: i32) {
        let address = address.to_string();
        let thread = self.qt_thread();
        runtime::spawn(async move {
            let result =
                match channex_core::data::adapters::detect::detect(&state().http(), &address).await
                {
                    Ok(found) => {
                        json!({"engine":found.engine,"name":found.name,"preset":found.preset})
                    }
                    Err(error) => json!({"error":error}),
                };
            let _ = thread.queue(move |backend| backend.site_detected(serial, to_qml(&result)));
        });
    }

    pub fn add_site(&self, form: &QVariant) -> QVariant {
        let form = from_qml(form);
        let text = |key: &str| form[key].as_str().unwrap_or_default().to_owned();
        let engine = text("engine");
        let api = serde_json::from_value::<BooruApi>(json!(engine)).ok();
        let input = CustomSiteInput {
            name: text("name"),
            origin: text("address"),
            media_origin: None,
            schema: if api.is_some() {
                Schema::Booru
            } else if engine == "lynxchan" {
                Schema::Lynxchan
            } else {
                Schema::Yotsuba
            },
            media_layout: match text("layout").as_str() {
                "flat-cdn" => MediaLayout::FlatCdn,
                "file-store" => MediaLayout::FileStore,
                _ => MediaLayout::BoardDirs,
            },
            nsfw: form["nsfw"].as_bool().unwrap_or(true),
        };
        let id = format!("custom-{}", now_ms());
        match custom_site(id.clone(), &input) {
            Ok(mut site) => {
                if let Some(api) = api {
                    site.booru_api = api;
                } else if site.schema == Schema::Yotsuba && text("thumbs") == "png" {
                    site.thumb_ext = Some(".png".into());
                }
                state().update_settings(|s| s.custom_sites.push(site));
                to_qml(&json!({ "id": id, "booru": api.is_some() }))
            }
            Err(err) => to_qml(&json!({ "error": err.to_string() })),
        }
    }

    pub fn remove_site(&self, id: &QString) {
        let id = id.to_string();
        state().update_settings(|s| s.custom_sites.retain(|site| site.id != id));
    }

    pub fn set_board_hidden(&self, site: &QString, board: &QString, hidden: bool) {
        let (site, board) = (site.to_string(), board.to_string());
        state().update_settings(|s| s.set_board_hidden(&site, &board, hidden));
    }

    pub fn tags(&self, site: &QString) -> QVariant {
        let id = site.to_string();
        let is_booru = state().site(&id).is_some_and(|s| s.schema == Schema::Booru);
        if !is_booru {
            return to_qml(&Vec::<String>::new());
        }
        let saved = state().read(|d| d.settings.booru_tags.get(&id).cloned());
        to_qml(&saved.unwrap_or_else(starter_tags))
    }

    pub fn add_tag(&self, site: &QString, tag: &QString) {
        let tag = tag.to_string().trim().to_owned();
        if tag.is_empty() {
            return;
        }
        state().update_settings(|s| {
            let tags = s
                .booru_tags
                .entry(site.to_string())
                .or_insert_with(starter_tags);
            if !tags.iter().any(|saved| saved.eq_ignore_ascii_case(&tag)) {
                tags.push(tag);
            }
        });
    }

    pub fn remove_tag(&self, site: &QString, tag: &QString) {
        let tag = tag.to_string();
        state().update_settings(|s| {
            s.booru_tags
                .entry(site.to_string())
                .or_insert_with(starter_tags)
                .retain(|saved| *saved != tag);
        });
    }

    pub fn resolve_link(&self, text: &QString) -> QVariant {
        let found = resolve_thread_url(text.to_string().trim(), &state().sites());
        to_qml(
            &found.map(|t| json!({ "site": t.site_id, "board": t.board, "thread": t.thread_id })),
        )
    }

    pub fn remove_bookmark(&self, site: &QString, board: &QString, thread: &QString) {
        let (site, board, thread) = (site.to_string(), board.to_string(), thread.to_string());
        state().update_bookmarks(|d| d.remove_bookmark(&site, &board, &thread));
    }

    pub fn check_bookmarks(mut self: Pin<&mut Self>) {
        if self.checking_bookmarks {
            return;
        }
        self.as_mut().set_checking_bookmarks(true);
        let thread = self.qt_thread();
        runtime::spawn(async move {
            let failed = state().clone().check_bookmarks().await as i32;
            let _ = thread.queue(move |mut backend| {
                backend.as_mut().set_checking_bookmarks(false);
                backend.bookmarks_checked(failed);
            });
        });
    }

    pub fn window_state(&self) -> QVariant {
        to_qml(&state().window_state())
    }

    pub fn save_window_state(&self, value: &QVariant) {
        let mut saved = serde_json::to_value(state().window_state()).unwrap_or_default();
        if let (Some(saved), Value::Object(new)) = (saved.as_object_mut(), from_qml(value)) {
            for (key, value) in new {
                // Sizes are whole, but QML numbers may not be.
                let whole = value.as_f64().map(|n| json!(n.round() as i64));
                saved.insert(key, whole.unwrap_or(value));
            }
        }
        match serde_json::from_value(saved) {
            Ok(window) => state().save_window_state(&window),
            Err(err) => eprintln!("channex: bad window state: {err}"),
        }
    }

    pub fn refresh_cache_usage(&self) {
        let thread = self.qt_thread();
        runtime::spawn_blocking(move || {
            let text = match format_size(state().images().usage()) {
                empty if empty.is_empty() => "Empty".to_owned(),
                size => size,
            };
            let _ = thread.queue(move |backend| backend.set_cache_usage(QString::from(&text)));
        });
    }

    pub fn clear_cache(&self) {
        let thread = self.qt_thread();
        runtime::spawn_blocking(move || {
            state().clear_cache();
            let _ = thread.queue(|backend| {
                backend.refresh_cache_usage();
                backend.cache_cleared();
            });
        });
    }

    pub fn playback_error(&self, message: &QString, started: bool) -> QString {
        QString::from(playback_error_text(&message.to_string(), started))
    }
}

fn starter_tags() -> Vec<String> {
    ["landscape", "scenery", "blue_sky"]
        .map(String::from)
        .into()
}

#[cfg(test)]
mod tests {
    use super::initials;

    #[test]
    fn site_initials() {
        assert_eq!(initials("4chan"), "4");
        assert_eq!(initials("endchan next door"), "EN");
        assert_eq!(initials(""), "");
    }
}
