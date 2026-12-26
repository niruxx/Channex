//! Posting replies to LynxChan sites.

use std::pin::Pin;
use std::sync::LazyLock;

use channex_core::data::posting::{Reply, captcha_url, post_lynxchan_reply, session_password};
use channex_core::engine::runtime;
use channex_core::engine::state::now_ms;
use cxx_qt::{CxxQtType, Threading};
use cxx_qt_lib::{QString, QVariant};

use crate::backend::state;
use crate::convert::from_qml;
use crate::ffi::ffi;
use crate::media::HeldImage;

/// Sent with every reply, so that posts from this session can be deleted on
/// the site.
static PASSWORD: LazyLock<String> = LazyLock::new(|| session_password(now_ms() as u64));

#[derive(Default)]
pub struct ReplyPosterRust {
    /// The captcha's image source, empty if there is none.
    pub(crate) captcha: QString,
    pub(crate) captcha_loading: bool,
    pub(crate) posting: bool,
    pub(crate) held: Option<HeldImage>,
    pub(crate) serial: u64,
}

impl ffi::ReplyPoster {
    pub fn load_captcha(mut self: Pin<&mut Self>, site: &QString, board: &QString) {
        let Some(site) = state().site(&site.to_string()) else {
            return;
        };
        let url = captcha_url(&site, &board.to_string(), now_ms() as u64);
        self.as_mut().set_captcha(QString::default());
        self.as_mut().set_captcha_loading(true);
        let thread = self.qt_thread();
        let mut rust = self.as_mut().rust_mut();
        rust.held = None;
        rust.serial += 1;
        let serial = rust.serial;
        runtime::spawn(async move {
            let bytes = state().http().get_bytes(&url).await.ok();
            let _ = thread.queue(move |mut poster| {
                if poster.serial != serial {
                    return;
                }
                poster.as_mut().set_captcha_loading(false);
                if let Some(bytes) = bytes {
                    let held = HeldImage::new(bytes);
                    let source = held.source();
                    poster.as_mut().rust_mut().held = Some(held);
                    poster.set_captcha(source);
                }
            });
        });
    }

    pub fn post(mut self: Pin<&mut Self>, reply: &QVariant) {
        let reply = from_qml(reply);
        let text = |key: &str| reply[key].as_str().unwrap_or_default().to_owned();
        let Some(site) = state().site(&text("site")) else {
            return;
        };
        if self.posting {
            return;
        }
        let reply = Reply {
            board: text("board"),
            thread_id: text("thread"),
            message: text("message"),
            name: text("name"),
            options: text("options"),
            captcha: text("captcha").trim().to_owned(),
            password: PASSWORD.clone(),
            spoiler: false,
        };
        self.as_mut().set_posting(true);
        let thread = self.qt_thread();
        runtime::spawn(async move {
            let result = post_lynxchan_reply(&state().http(), &site, &reply).await;
            let _ = thread.queue(move |mut poster| {
                poster.as_mut().set_posting(false);
                match result {
                    Ok(id) => poster.posted(QString::from(&id)),
                    Err(reason) => poster.failed(QString::from(&reason)),
                }
            });
        });
    }
}
