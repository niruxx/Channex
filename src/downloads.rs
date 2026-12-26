//! The downloads page.

use std::pin::Pin;
use std::time::Duration;

use channex_core::engine::state::Event;
use channex_core::view::JobRow;
use cxx_qt::Initialize;
use cxx_qt_lib::QString;

use crate::backend::{follow, state};
use crate::convert::{Rows, json};
use crate::ffi::ffi;

pub struct DownloadsRust {
    pub(crate) model: *mut ffi::RowModel,
    pub(crate) rows: Rows,
    pub(crate) any_finished: bool,
}

impl Default for DownloadsRust {
    fn default() -> Self {
        let rows = Rows::default();
        Self {
            model: rows.pointer(),
            rows,
            any_finished: false,
        }
    }
}

impl Initialize for ffi::Downloads {
    fn initialize(self: Pin<&mut Self>) {
        // A big job reports every file; a few updates a second are plenty.
        let delay = Duration::from_millis(150);
        follow(&self, delay, |e| *e == Event::Downloads, Self::update);
        self.update();
    }
}

impl ffi::Downloads {
    fn update(self: Pin<&mut Self>) {
        let jobs = state().downloads().jobs();
        // Latest first.
        let rows: Vec<JobRow> = jobs.iter().rev().map(JobRow::new).collect();
        self.rows.sync(&json(&rows), false);
        self.set_any_finished(jobs.iter().any(|j| j.finished()));
    }

    pub fn retry(&self, job: &QString) {
        with_id(job, |id| state().downloads().retry(id));
    }

    pub fn cancel(&self, job: &QString) {
        with_id(job, |id| state().downloads().cancel(id));
    }

    pub fn remove(&self, job: &QString) {
        with_id(job, |id| state().downloads().remove_job(id));
    }

    pub fn clear_finished(&self) {
        state().downloads().clear_finished();
    }
}

fn with_id(job: &QString, f: impl FnOnce(u64)) {
    if let Ok(id) = job.to_string().parse() {
        f(id);
    }
}
