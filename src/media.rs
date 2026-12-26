//! Full-size images and GIFs for the viewer. They're kept in memory while
//! something shows them, never on disk.

use std::collections::HashMap;
use std::pin::Pin;
use std::sync::{Arc, LazyLock, Mutex};

use channex_core::engine::runtime;
use channex_core::view::fetch_error_text;
use cxx_qt::{CxxQtType, Threading};
use cxx_qt_lib::QString;
use tokio::task::JoinHandle;

use crate::backend::state;
use crate::ffi::ffi;

type Images = (u64, HashMap<u64, Arc<Vec<u8>>>);

static IMAGES: LazyLock<Mutex<Images>> = LazyLock::new(Mutex::default);

/// An image that `image://media/<id>` can show, until dropped.
pub struct HeldImage(u64);

impl HeldImage {
    pub fn new(bytes: Vec<u8>) -> Self {
        let mut images = IMAGES.lock().unwrap();
        images.0 += 1;
        let id = images.0;
        images.1.insert(id, Arc::new(bytes));
        Self(id)
    }

    pub fn source(&self) -> QString {
        QString::from(format!("image://media/{}", self.0))
    }
}

impl Drop for HeldImage {
    fn drop(&mut self) {
        IMAGES.lock().unwrap().1.remove(&self.0);
    }
}

pub fn media_bytes(id: &QString) -> Vec<u8> {
    let id = id.to_string().parse().unwrap_or(0);
    let found = IMAGES.lock().unwrap().1.get(&id).cloned();
    found.map_or(Vec::new(), |bytes| bytes.to_vec())
}

#[derive(Default)]
pub struct MediaLoaderRust {
    pub(crate) url: QString,
    pub(crate) animated: bool,
    pub(crate) loading: bool,
    pub(crate) source: QString,
    pub(crate) error: QString,

    pub(crate) held: Option<HeldImage>,
    pub(crate) request: Option<JoinHandle<()>>,
    pub(crate) serial: u64,
}

impl Drop for MediaLoaderRust {
    fn drop(&mut self) {
        if let Some(request) = self.request.take() {
            request.abort();
        }
    }
}

impl ffi::MediaLoader {
    pub fn set_media_url(mut self: Pin<&mut Self>, url: QString) {
        if self.url != url {
            self.as_mut().rust_mut().url = url;
            self.as_mut().url_changed();
            self.retry();
        }
    }

    pub fn retry(mut self: Pin<&mut Self>) {
        let url = self.url.to_string();
        self.as_mut().set_error(QString::default());
        self.as_mut().set_source(QString::default());
        self.as_mut().set_loading(!url.is_empty());
        let thread = self.qt_thread();
        let mut rust = self.as_mut().rust_mut();
        rust.held = None;
        rust.serial += 1;
        let serial = rust.serial;
        if let Some(old) = rust.request.take() {
            old.abort();
        }
        if url.is_empty() {
            return;
        }
        rust.request = Some(runtime::spawn(async move {
            let result = state().http().get_bytes(&url).await;
            let result = result.map_err(|e| fetch_error_text(&e));
            let _ = thread.queue(move |loader| {
                if loader.serial == serial {
                    loader.finish(result);
                }
            });
        }));
    }

    fn finish(mut self: Pin<&mut Self>, result: Result<Vec<u8>, String>) {
        self.as_mut().set_loading(false);
        match result {
            Ok(bytes) => {
                // Some sites serve other formats under a .gif name.
                let is_gif = bytes.starts_with(b"GIF8");
                self.as_mut().set_animated(is_gif);
                let held = HeldImage::new(bytes);
                let source = held.source();
                self.as_mut().rust_mut().held = Some(held);
                self.set_source(source);
            }
            Err(reason) => self.set_error(QString::from(&reason)),
        }
    }
}
