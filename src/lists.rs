//! The sidebar's board list and the bookmarks page.

use std::pin::Pin;
use std::time::Duration;

use channex_core::engine::state::Event;
use channex_core::view::{BookmarkSort, bookmark_rows};
use cxx_qt::{CxxQtType, Initialize};
use cxx_qt_lib::QString;
use serde_json::{Value, json};

use crate::backend::{follow, state};
use crate::convert::{Rows, json as to_json};
use crate::ffi::ffi;

pub struct BoardsRust {
    pub(crate) model: *mut ffi::RowModel,
    pub(crate) rows: Rows,
    pub(crate) site: QString,
    pub(crate) filter: QString,
    pub(crate) total: i32,
    pub(crate) loading: bool,
    pub(crate) error: QString,
}

impl Default for BoardsRust {
    fn default() -> Self {
        let rows = Rows::default();
        Self {
            model: rows.pointer(),
            rows,
            site: QString::default(),
            filter: QString::default(),
            total: 0,
            loading: false,
            error: QString::default(),
        }
    }
}

impl Initialize for ffi::Boards {
    fn initialize(self: Pin<&mut Self>) {
        let wanted = |e: &Event| matches!(e, Event::Boards(_) | Event::Settings);
        follow(&self, Duration::ZERO, wanted, |boards| boards.update(false));
    }
}

impl ffi::Boards {
    pub fn set_site(mut self: Pin<&mut Self>, site: QString) {
        if self.site != site {
            self.as_mut().rust_mut().site = site;
            self.as_mut().site_changed();
            self.update(true);
        }
    }

    pub fn set_filter(mut self: Pin<&mut Self>, filter: QString) {
        if self.filter != filter {
            self.as_mut().rust_mut().filter = filter;
            self.as_mut().filter_changed();
            self.update(true);
        }
    }

    pub fn reload(&self) {
        state().load_boards(&self.site.to_string());
    }

    pub fn title_of(&self, site: &QString, board: &QString) -> QString {
        let code = board.to_string();
        let list = state().boards(&site.to_string());
        let title = list.boards.iter().find(|b| b.code == code);
        QString::from(title.map_or("", |b| b.title.as_str()))
    }

    fn update(mut self: Pin<&mut Self>, reset: bool) {
        let site = self.site.to_string();
        if site.is_empty() {
            return;
        }
        let list = state().boards(&site);
        let hidden = state().read(|d| d.settings.hidden_boards.get(&site).cloned());
        let hidden = hidden.unwrap_or_default();
        let filter = self.filter.to_string();
        let needle = filter.trim().trim_matches('/').to_lowercase();
        let visible = list.boards.iter().filter(|b| !hidden.contains(&b.code));
        let rows: Vec<Value> = visible
            .clone()
            .filter(|b| {
                b.code.to_lowercase().contains(&needle) || b.title.to_lowercase().contains(&needle)
            })
            .map(|b| json!({ "key": b.code, "title": b.title, "description": b.description }))
            .collect();
        self.rows.sync(&to_json(&rows), reset);
        self.as_mut().set_total(visible.count() as i32);
        self.as_mut().set_loading(list.loading);
        self.set_error(QString::from(list.error.unwrap_or_default()));
    }
}

pub struct BookmarksRust {
    pub(crate) model: *mut ffi::RowModel,
    pub(crate) rows: Rows,
    pub(crate) query: QString,
    pub(crate) sort: QString,
}

impl Default for BookmarksRust {
    fn default() -> Self {
        let rows = Rows::default();
        Self {
            model: rows.pointer(),
            rows,
            query: QString::default(),
            sort: QString::from("added"),
        }
    }
}

impl Initialize for ffi::Bookmarks {
    fn initialize(self: Pin<&mut Self>) {
        let wanted = |e: &Event| matches!(e, Event::Bookmarks | Event::Settings);
        follow(&self, Duration::ZERO, wanted, Self::update);
        self.update();
    }
}

impl ffi::Bookmarks {
    pub fn set_query(mut self: Pin<&mut Self>, query: QString) {
        if self.query != query {
            self.as_mut().rust_mut().query = query;
            self.as_mut().query_changed();
            self.update();
        }
    }

    pub fn set_sort(mut self: Pin<&mut Self>, sort: QString) {
        if self.sort != sort {
            self.as_mut().rust_mut().sort = sort;
            self.as_mut().sort_changed();
            self.update();
        }
    }

    fn update(self: Pin<&mut Self>) {
        let sites = state().sites();
        let query = self.query.to_string();
        let sort = BookmarkSort::from_id(&self.sort.to_string());
        let rows = state().read(|d| bookmark_rows(&d.bookmarks, &sites, &query, sort));
        self.rows.sync(&to_json(&rows), false);
    }
}
