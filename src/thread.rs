//! The open thread.

use std::path::PathBuf;
use std::pin::Pin;
use std::time::Duration;

use channex_core::data::adapters::{fetch_thread, thread_web_url};
use channex_core::data::downloads::thread_folder_name;
use channex_core::data::model::{Post, Site, Thread};
use channex_core::engine::runtime;
use channex_core::engine::state::{Event, now_ms};
use channex_core::view::{FileRow, count_text, post_link, post_rows};
use cxx_qt::{CxxQtType, Initialize, Threading};
use cxx_qt_lib::{QString, QVariant};
use serde_json::Value;
use tokio::task::JoinHandle;

use crate::backend::{follow, state};
use crate::catalog::{bookmark_for, loaded_booru_post};
use crate::convert::{Rows, from_qml, json, to_qml};
use crate::ffi::ffi;

pub struct ThreadFeedRust {
    pub(crate) model: *mut ffi::RowModel,
    pub(crate) rows: Rows,
    pub(crate) site: QString,
    pub(crate) board: QString,
    pub(crate) thread: QString,
    pub(crate) loading: bool,
    pub(crate) error: QString,
    pub(crate) title: QString,
    pub(crate) stats: QString,
    pub(crate) post_count: i32,
    pub(crate) closed: bool,
    pub(crate) archived: bool,
    pub(crate) bookmarked: bool,
    pub(crate) web_url: QString,
    pub(crate) files: QVariant,

    pub(crate) info: Option<Site>,
    pub(crate) data: Option<Thread>,
    pub(crate) request: Option<JoinHandle<()>>,
    pub(crate) serial: u64,
}

impl Default for ThreadFeedRust {
    fn default() -> Self {
        let rows = Rows::default();
        Self {
            model: rows.pointer(),
            rows,
            site: QString::default(),
            board: QString::default(),
            thread: QString::default(),
            loading: false,
            error: QString::default(),
            title: QString::default(),
            stats: QString::default(),
            post_count: 0,
            closed: false,
            archived: false,
            bookmarked: false,
            web_url: QString::default(),
            files: to_qml(&Vec::<Value>::new()),
            info: None,
            data: None,
            request: None,
            serial: 0,
        }
    }
}

impl Drop for ThreadFeedRust {
    fn drop(&mut self) {
        if let Some(request) = self.request.take() {
            request.abort();
        }
    }
}

impl Initialize for ffi::ThreadFeed {
    fn initialize(self: Pin<&mut Self>) {
        let wanted = |e: &Event| *e == Event::Bookmarks;
        follow(&self, Duration::ZERO, wanted, Self::update_bookmarked);
    }
}

/// A fetched thread with everything the UI shows of it, made off the UI
/// thread.
struct Loaded {
    thread: Thread,
    rows: String,
    files: String,
}

impl Loaded {
    fn new(site: &Site, board: &str, thread: Thread) -> Self {
        let rows = post_rows(site, board, &thread);
        // Every file, with the post it belongs to, for the viewer.
        let files: Vec<Value> = rows
            .iter()
            .flat_map(|row| row.files.iter().map(|file| file_value(file, &row.key)))
            .collect();
        Self {
            rows: json(&rows),
            files: json(&files),
            thread,
        }
    }
}

fn file_value(file: &FileRow, post: &str) -> Value {
    let mut value = serde_json::to_value(file).unwrap_or_default();
    value["post"] = post.into();
    value
}

impl ffi::ThreadFeed {
    pub fn open(mut self: Pin<&mut Self>, site: &QString, board: &QString, thread: &QString) {
        self.as_mut().close();
        let info = state().site(&site.to_string());
        let web_url = info
            .as_ref()
            .map(|site| thread_web_url(site, &board.to_string(), &thread.to_string()));
        let missing = info.is_none();
        self.as_mut().rust_mut().info = info;
        self.as_mut().set_site(site.clone());
        self.as_mut().set_board(board.clone());
        self.as_mut().set_thread(thread.clone());
        self.as_mut()
            .set_web_url(QString::from(web_url.unwrap_or_default()));
        self.as_mut().update_bookmarked();
        if missing {
            self.set_error(QString::from("This site is no longer in Channex"));
            return;
        }
        match loaded_booru_post(&site.to_string(), &thread.to_string()) {
            Some(post) => {
                let site = self.info.clone().expect("checked above");
                let loaded = Loaded::new(&site, &board.to_string(), post);
                self.finish(Ok(loaded));
            }
            None => self.refresh(),
        }
    }

    pub fn close(mut self: Pin<&mut Self>) {
        let mut rust = self.as_mut().rust_mut();
        rust.serial += 1;
        rust.info = None;
        rust.data = None;
        if let Some(request) = rust.request.take() {
            request.abort();
        }
        self.rows.sync("[]", true);
        self.as_mut().set_thread(QString::default());
        self.as_mut().set_loading(false);
        self.as_mut().set_error(QString::default());
        self.as_mut().set_title(QString::default());
        self.as_mut().set_stats(QString::default());
        self.as_mut().set_post_count(0);
        self.as_mut().set_closed(false);
        self.as_mut().set_archived(false);
        self.as_mut().set_web_url(QString::default());
        self.set_files(to_qml(&Vec::<Value>::new()));
    }

    pub fn refresh(mut self: Pin<&mut Self>) {
        let Some(site) = self.info.clone() else {
            return;
        };
        if self.loading {
            return;
        }
        self.as_mut().set_loading(true);
        self.as_mut().set_error(QString::default());
        let (board, id) = (self.board.to_string(), self.thread.to_string());
        let thread = self.qt_thread();
        let mut rust = self.as_mut().rust_mut();
        rust.serial += 1;
        let serial = rust.serial;
        rust.request = Some(runtime::spawn(async move {
            let result = fetch_thread(&state().http(), &site, &board, &id)
                .await
                .map(|thread| Loaded::new(&site, &board, thread))
                .map_err(|e| e.to_string());
            let _ = thread.queue(move |feed| {
                if feed.serial == serial {
                    feed.finish(result);
                }
            });
        }));
    }

    fn finish(mut self: Pin<&mut Self>, result: Result<Loaded, String>) {
        self.as_mut().set_loading(false);
        let loaded = match result {
            Ok(loaded) => loaded,
            Err(reason) if self.data.is_none() => {
                return self.set_error(QString::from(&reason));
            }
            Err(reason) => return self.refresh_failed(QString::from(&reason)),
        };
        let thread = &loaded.thread;
        let count = thread.post_count() as i32;
        let added = if self.data.is_some() {
            (count - self.post_count).max(0)
        } else {
            -1
        };
        self.rows.sync(&loaded.rows, added < 0);
        let files = QString::from(&loaded.files);
        self.as_mut().set_files(ffi::variant_from_json(&files));
        let op = &thread.op;
        let title = if op.subject.is_empty() {
            op.comment.excerpt(120)
        } else {
            op.subject.clone()
        };
        self.as_mut().set_title(QString::from(&title));
        let stats = count_text(thread.post_count(), thread.all_files().len());
        self.as_mut().set_stats(QString::from(&stats));
        self.as_mut().set_post_count(count);
        self.as_mut().set_closed(op.closed);
        self.as_mut().set_archived(op.archived);
        state().note_replies(
            &self.site.to_string(),
            &self.board.to_string(),
            &self.thread.to_string(),
            thread.replies.len() as u32,
            true,
        );
        self.as_mut().rust_mut().data = Some(loaded.thread);
        self.loaded(added);
    }

    fn update_bookmarked(self: Pin<&mut Self>) {
        let (site, board, thread) = (
            self.site.to_string(),
            self.board.to_string(),
            self.thread.to_string(),
        );
        let bookmarked = state().read(|d| d.is_bookmarked(&site, &board, &thread));
        self.set_bookmarked(bookmarked);
    }

    /// Returns whether the thread is bookmarked now.
    pub fn toggle_bookmark(&self) -> bool {
        let Some(site) = &self.info else {
            return false;
        };
        let bookmark = match &self.data {
            Some(t) => bookmark_for(site, &self.board.to_string(), &t.op, t.replies.len() as u32),
            // Not loaded, or gone: its number is all there is to keep.
            None => {
                let op = Post {
                    thread_id: self.thread.to_string(),
                    ..Default::default()
                };
                bookmark_for(site, &self.board.to_string(), &op, 0)
            }
        };
        state().update_bookmarks(|d| d.toggle_bookmark(bookmark, now_ms()))
    }

    fn post(&self, id: &QString) -> Option<&Post> {
        let id = id.to_string();
        self.data.as_ref()?.posts().find(|p| p.id == id)
    }

    pub fn find(&self, text: &QString) -> QVariant {
        let needle = text.to_string().trim().to_lowercase();
        let found: Vec<&str> = match &self.data {
            Some(thread) if !needle.is_empty() => thread
                .posts()
                .filter(|p| matches(p, &needle))
                .map(|p| p.id.as_str())
                .collect(),
            _ => Vec::new(),
        };
        to_qml(&found)
    }

    pub fn post_text(&self, post: &QString) -> QString {
        QString::from(
            self.post(post)
                .map_or(String::new(), |p| p.comment.plain_text()),
        )
    }

    pub fn post_link(&self, post: &QString) -> QString {
        let link = self.info.as_ref().zip(self.post(post));
        QString::from(link.map_or(String::new(), |(site, post)| {
            post_link(site, &self.board.to_string(), post)
        }))
    }

    pub fn report_link(&self, post: &QString) -> QString {
        if self.site.to_string() != "4chan" {
            return QString::default();
        }
        QString::from(format!(
            "https://sys.4chan.org/{}/imgboard.php?mode=report&no={post}",
            self.board
        ))
    }

    fn folder_path(&self) -> PathBuf {
        let naming = state().read(|d| d.settings.download_folder_naming);
        let title = self.data.as_ref().map_or(String::new(), |t| {
            if t.op.subject.is_empty() {
                t.op.comment.plain_text()
            } else {
                t.op.subject.clone()
            }
        });
        state().download_dir().join(thread_folder_name(
            naming,
            &self.site.to_string(),
            &self.board.to_string(),
            &self.thread.to_string(),
            &title,
        ))
    }

    pub fn folder(&self) -> QString {
        QString::from(self.folder_path().to_string_lossy().as_ref())
    }

    pub fn download(&self, files: &QVariant) {
        let files = from_qml(files);
        let files: Vec<(String, String)> = files
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(|f| {
                Some((
                    f["url"].as_str()?.to_owned(),
                    f["name"].as_str()?.to_owned(),
                ))
            })
            .collect();
        if files.is_empty() {
            return;
        }
        let title = self.title.to_string();
        let place = format!("/{}/ · No.{}", self.board, self.thread);
        let label = if title.is_empty() {
            place
        } else {
            format!("{title} ({place})")
        };
        state()
            .downloads()
            .start_job(&label, self.folder_path(), files);
    }
}

fn matches(post: &Post, needle: &str) -> bool {
    post.id.contains(needle)
        || post.comment.plain_text().to_lowercase().contains(needle)
        || post.subject.to_lowercase().contains(needle)
        || post.name.to_lowercase().contains(needle)
        || post
            .files
            .iter()
            .any(|f| f.name.to_lowercase().contains(needle))
}
