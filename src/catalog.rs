//! A board's threads, or a booru's search results.

use std::pin::Pin;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use channex_core::data::adapters::{booru, fetch_catalog};
use channex_core::data::catalog::{SortMode, filter_and_sort};
use channex_core::data::http::FetchError;
use channex_core::data::model::{BooruApi, BooruTagCategory, Post, Schema, Site, Thread};
use channex_core::data::store::Bookmark;
use channex_core::engine::runtime;
use channex_core::engine::state::{Event, now_ms};
use channex_core::view::CatalogRow;
use cxx_qt::{CxxQtType, Initialize, Threading};
use cxx_qt_lib::QString;
use tokio::task::JoinHandle;

use crate::backend::{follow, state};
use crate::convert::{Rows, json};
use crate::ffi::ffi;

/// The booru results on screen: `(site, posts)`. A booru post is complete
/// in the search results, so opening one needn't ask the site again.
static BOORU_POSTS: Mutex<(String, Vec<Post>)> = Mutex::new((String::new(), Vec::new()));

/// The post as a thread of its own, if it's among the last results.
pub fn loaded_booru_post(site: &str, id: &str) -> Option<Thread> {
    let results = BOORU_POSTS.lock().unwrap();
    let post = (results.0 == site).then(|| results.1.iter().find(|p| p.thread_id == id))??;
    Some(Thread {
        op: post.clone(),
        replies: Vec::new(),
    })
}

pub struct CatalogRust {
    pub(crate) model: *mut ffi::RowModel,
    pub(crate) rows: Rows,
    pub(crate) site: QString,
    pub(crate) board: QString,
    pub(crate) loading: bool,
    pub(crate) error: QString,
    pub(crate) total: i32,
    pub(crate) query: QString,
    pub(crate) sort: QString,
    pub(crate) page: i32,
    pub(crate) has_next: bool,
    pub(crate) rating: QString,
    pub(crate) tag_type: QString,

    pub(crate) info: Option<Site>,
    pub(crate) posts: Arc<Vec<Post>>,
    /// The search the site itself did for `posts` (boorus only).
    pub(crate) searched: String,
    pub(crate) request: Option<JoinHandle<()>>,
    /// Counts requests, so that late answers to old ones are dropped.
    pub(crate) serial: u64,
}

impl Default for CatalogRust {
    fn default() -> Self {
        let rows = Rows::default();
        Self {
            model: rows.pointer(),
            rows,
            site: QString::default(),
            board: QString::default(),
            loading: false,
            error: QString::default(),
            total: 0,
            query: QString::default(),
            sort: QString::from(SortMode::default().id()),
            page: 1,
            has_next: false,
            rating: QString::default(),
            tag_type: QString::default(),
            info: None,
            posts: Arc::default(),
            searched: String::new(),
            request: None,
            serial: 0,
        }
    }
}

impl Drop for CatalogRust {
    fn drop(&mut self) {
        if let Some(request) = self.request.take() {
            request.abort();
        }
    }
}

impl Initialize for ffi::Catalog {
    fn initialize(self: Pin<&mut Self>) {
        // Rows show whether they're bookmarked.
        follow(
            &self,
            Duration::ZERO,
            |e| *e == Event::Bookmarks,
            |catalog| catalog.show(false),
        );
    }
}

impl ffi::Catalog {
    pub fn open(mut self: Pin<&mut Self>, site: &QString, board: &QString, query: &QString) {
        let info = state().site(&site.to_string());
        let missing = info.is_none();
        if info.as_ref().is_some_and(|s| s.schema == Schema::Booru)
            && self.sort.to_string() == "images"
        {
            self.as_mut().rust_mut().sort = QString::from("bump");
            self.as_mut().sort_changed();
        }
        {
            let mut rust = self.as_mut().rust_mut();
            rust.info = info;
            rust.posts = Arc::default();
            rust.searched = String::new();
        }
        self.as_mut().set_page(1);
        self.as_mut().set_has_next(false);
        self.as_mut().set_site(site.clone());
        self.as_mut().set_board(board.clone());
        self.as_mut().rust_mut().query = query.clone();
        self.as_mut().query_changed();
        self.as_mut().rust_mut().rating = QString::default();
        self.as_mut().rating_changed();
        self.as_mut().rust_mut().tag_type = QString::default();
        self.as_mut().tag_type_changed();
        self.as_mut().set_error(QString::default());
        self.as_mut().show(true);
        if missing {
            self.as_mut().set_loading(false);
            self.set_error(QString::from("This site is no longer in Channex"));
        } else {
            self.refresh();
        }
    }

    pub fn refresh(self: Pin<&mut Self>) {
        let page = if self.query.to_string().trim() == self.searched {
            self.page
        } else {
            1
        };
        self.fetch_page(page);
    }

    pub fn change_page(self: Pin<&mut Self>, direction: i32) {
        if self.loading || self.info.as_ref().is_none_or(|s| s.schema != Schema::Booru) {
            return;
        }
        let page = match direction {
            -1 if self.page > 1 => self.page - 1,
            1 if self.has_next => self.page + 1,
            _ => return,
        };
        if self.query.to_string().trim() == self.searched {
            self.fetch_page(page);
        } else {
            self.fetch_page(1);
        }
    }

    fn fetch_page(mut self: Pin<&mut Self>, page: i32) {
        let Some(site) = self.info.clone() else {
            return;
        };
        let board = self.board.to_string();
        let searched = if site.schema == Schema::Booru {
            self.query.to_string().trim().to_owned()
        } else {
            String::new()
        };
        let rating = self.rating.to_string();
        let mut query = searched.clone();
        if !rating.is_empty() {
            query = if site.booru_api == BooruApi::Philomena {
                if query.is_empty() {
                    rating
                } else {
                    format!("({query}), {rating}")
                }
            } else {
                format!("{query} rating:{rating}").trim().to_owned()
            };
        }

        let sort = SortMode::from_id(&self.sort.to_string());
        let category = tag_category(&self.tag_type.to_string());
        self.as_mut().set_loading(true);
        self.as_mut().set_error(QString::default());
        let thread = self.qt_thread();
        let mut rust = self.as_mut().rust_mut();
        rust.serial += 1;
        let serial = rust.serial;
        if let Some(old) = rust.request.take() {
            old.abort();
        }
        rust.request = Some(runtime::spawn(async move {
            let client = state().http();
            let result = if site.schema == Schema::Booru {
                let url = booru::search_url(&site, &query, page as u32, sort, category);
                client
                    .get_json(&url)
                    .await
                    .and_then(|v| booru::parse_catalog(&site, &v))
            } else {
                fetch_catalog(&client, &site, &board).await
            };
            match &result {
                Ok(posts) if site.schema != Schema::Booru => {
                    state().note_catalog(&site.id, &board, posts);
                }
                _ => {}
            }
            let result = result.map(Arc::new).map_err(|e| match e {
                FetchError::Status { status: 422, .. }
                    if site.schema == Schema::Booru && site.booru_api == BooruApi::Danbooru =>
                {
                    "Danbooru rejected this search. Try fewer tags or filters.".to_owned()
                }
                _ => e.to_string(),
            });
            let _ = thread.queue(move |catalog| {
                if catalog.serial == serial {
                    catalog.finish(result, searched, page);
                }
            });
        }));
    }

    fn finish(
        mut self: Pin<&mut Self>,
        result: Result<Arc<Vec<Post>>, String>,
        searched: String,
        page: i32,
    ) {
        self.as_mut().set_loading(false);
        match result {
            Ok(posts) => {
                let info = self.info.clone();
                if let Some(site) = info.filter(|s| s.schema == Schema::Booru) {
                    if page > self.page && posts.is_empty() {
                        self.set_has_next(false);
                        return;
                    }
                    self.as_mut()
                        .set_has_next(posts.len() >= booru::page_size(&site));
                    *BOORU_POSTS.lock().unwrap() = (site.id, posts.to_vec());
                }
                let new_search =
                    self.searched != searched || self.page != page || self.posts.is_empty();
                self.as_mut().set_page(page);
                let mut rust = self.as_mut().rust_mut();
                rust.posts = posts;
                rust.searched = searched;
                self.show(new_search);
            }
            Err(reason)
                if page == 1
                    && self
                        .info
                        .as_ref()
                        .is_some_and(|s| s.schema == Schema::Booru) =>
            {
                self.as_mut().rust_mut().posts = Arc::default();
                self.as_mut().set_has_next(false);
                self.as_mut().set_page(1);
                self.as_mut().show(true);
                self.set_error(QString::from(&reason));
            }
            Err(reason) if self.posts.is_empty() => self.set_error(QString::from(&reason)),
            Err(reason) => self.refresh_failed(QString::from(&reason)),
        }
    }

    /// Lists the posts that match the search and filters.
    fn show(mut self: Pin<&mut Self>, reset: bool) {
        let rows: Vec<CatalogRow> = match &self.info {
            None => Vec::new(),
            Some(site) => {
                let typed = self.query.to_string();
                let typed = typed.trim();
                // A pasted link isn't a search term, and what the site
                // already searched for needn't be in the text.
                let query = if typed.starts_with("http") || typed == self.searched {
                    ""
                } else {
                    typed
                };
                let sort = if site.schema == Schema::Booru {
                    SortMode::Bump
                } else {
                    SortMode::from_id(&self.sort.to_string())
                };
                let board = self.board.to_string();
                state().read(|data| {
                    filter_and_sort(&self.posts, query, sort)
                        .into_iter()
                        .map(|i| &self.posts[i])
                        .map(|post| {
                            let bookmarked = data.is_bookmarked(&site.id, &board, &post.thread_id);
                            CatalogRow::new(site, post, bookmarked)
                        })
                        .collect()
                })
            }
        };
        self.rows.sync(&json(&rows), reset);
        let total = self.posts.len() as i32;
        self.as_mut().set_total(total);
    }

    pub fn set_catalog_query(mut self: Pin<&mut Self>, query: QString) {
        if self.query != query {
            self.as_mut().rust_mut().query = query;
            self.as_mut().query_changed();
            self.show(true);
        }
    }

    pub fn set_catalog_sort(mut self: Pin<&mut Self>, sort: QString) {
        if self.sort != sort {
            self.as_mut().rust_mut().sort = sort;
            self.as_mut().sort_changed();
            if self
                .info
                .as_ref()
                .is_some_and(|s| s.schema == Schema::Booru)
            {
                self.fetch_page(1);
            } else {
                self.show(true);
            }
        }
    }

    pub fn set_rating(mut self: Pin<&mut Self>, rating: QString) {
        if self.rating != rating {
            self.as_mut().rust_mut().rating = rating;
            self.as_mut().rating_changed();
            self.fetch_page(1);
        }
    }

    pub fn set_tag_type(mut self: Pin<&mut Self>, tag_type: QString) {
        if self.tag_type != tag_type {
            self.as_mut().rust_mut().tag_type = tag_type;
            self.as_mut().tag_type_changed();
            self.fetch_page(1);
        }
    }

    /// Returns whether the thread is bookmarked now.
    pub fn toggle_bookmark(&self, thread: &QString) -> bool {
        let id = thread.to_string();
        let (Some(site), Some(post)) = (&self.info, self.posts.iter().find(|p| p.thread_id == id))
        else {
            return false;
        };
        let bookmark = bookmark_for(site, &self.board.to_string(), post, post.reply_count);
        state().update_bookmarks(|d| d.toggle_bookmark(bookmark, now_ms()))
    }
}

/// A bookmark for the thread that starts with this post.
pub fn bookmark_for(site: &Site, board: &str, op: &Post, replies: u32) -> Bookmark {
    let thumb = op.files.first().map(|f| f.thumb_url.clone());
    Bookmark {
        site_id: site.id.clone(),
        board_code: board.to_owned(),
        thread_id: op.thread_id.clone(),
        subject: op.title(),
        thumb_url: thumb.unwrap_or_default(),
        reply_count: replies,
        ..Default::default()
    }
}

fn tag_category(id: &str) -> Option<BooruTagCategory> {
    Some(match id {
        "artist" => BooruTagCategory::Artist,
        "character" => BooruTagCategory::Character,
        "copyright" => BooruTagCategory::Copyright,
        "general" => BooruTagCategory::General,
        "meta" => BooruTagCategory::Meta,
        _ => return None,
    })
}
