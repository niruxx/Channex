//! What the C++ side calls: remote images, in-memory media, video streams,
//! and starting and stopping the backend.

use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};

use channex_core::engine::images::CancelFlag;
use channex_core::engine::runtime;
use channex_core::engine::stream::{HttpStream, StreamError};
use cxx::UniquePtr;
use cxx_qt_lib::QString;

use crate::backend::{start_backend, state, stop_backend};
use crate::media::media_bytes;

#[cxx::bridge]
pub mod ffi {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;

        include!("channex/cpp/app.h");
        fn runApp(version: &QString, url: &QString) -> i32;

        include!("channex/cpp/images.h");
        type ImageSink;
        fn deliver(self: Pin<&mut ImageSink>, bytes: &[u8]);
    }

    extern "Rust" {
        fn start_backend() -> QString;
        fn stop_backend();

        type ImageRequest;
        fn request_image(url: &QString, sink: UniquePtr<ImageSink>) -> Box<ImageRequest>;
        fn cancel(self: &ImageRequest);
        fn media_bytes(id: &QString) -> Vec<u8>;

        type StreamHandle;
        fn open_stream(url: &QString, size: u64) -> Box<StreamHandle>;
        fn share(self: &StreamHandle) -> Box<StreamHandle>;
        fn prepared(self: &StreamHandle) -> bool;
        fn size(self: &StreamHandle) -> i64;
        fn read(self: &StreamHandle, pos: u64, buffer: &mut [u8]) -> i64;
        fn cancel(self: &StreamHandle);
        fn status(self: &StreamHandle) -> QString;
        fn failure(self: &StreamHandle) -> QString;
    }
}

// SAFETY: a sink only wraps the pointer of a response that waits for it, and
// its methods are made to be called from any one thread.
unsafe impl Send for ffi::ImageSink {}

/// A thumbnail or icon being fetched.
pub struct ImageRequest(CancelFlag);

impl ImageRequest {
    fn cancel(&self) {
        self.0.store(true, Ordering::SeqCst);
    }
}

fn request_image(url: &QString, mut sink: UniquePtr<ffi::ImageSink>) -> Box<ImageRequest> {
    let cancel = CancelFlag::default();
    let request = Box::new(ImageRequest(cancel.clone()));
    let url = url.to_string();
    runtime::spawn(async move {
        let found = state().images().fetch(&url, &cancel).await;
        // Dropping the sink undelivered reports a failure.
        if let Ok(Some(bytes)) = found {
            // Decoding happens in here.
            runtime::spawn_blocking(move || {
                if !cancel.load(Ordering::SeqCst) {
                    sink.pin_mut().deliver(&bytes);
                }
            });
        }
    });
    request
}

/// A video being streamed, shared by the player's device and the object
/// watching over it.
pub struct StreamHandle {
    stream: Arc<HttpStream>,
    prepared: Arc<AtomicBool>,
}

fn open_stream(url: &QString, size: u64) -> Box<StreamHandle> {
    let handle = StreamHandle {
        stream: Arc::new(HttpStream::new(state().http(), &url.to_string(), size)),
        prepared: Arc::default(),
    };
    let (stream, prepared) = (handle.stream.clone(), handle.prepared.clone());
    runtime::spawn_blocking(move || {
        if stream.prepare().is_ok() {
            prepared.store(true, Ordering::SeqCst);
        }
    });
    Box::new(handle)
}

impl StreamHandle {
    fn share(&self) -> Box<StreamHandle> {
        Box::new(StreamHandle {
            stream: self.stream.clone(),
            prepared: self.prepared.clone(),
        })
    }

    fn prepared(&self) -> bool {
        self.prepared.load(Ordering::SeqCst)
    }

    fn size(&self) -> i64 {
        self.stream.size().unwrap_or(0) as i64
    }

    /// Bytes read, 0 at the end, -1 if there's nothing more to get.
    fn read(&self, pos: u64, buffer: &mut [u8]) -> i64 {
        match self.stream.read(pos, buffer) {
            Ok(n) => n as i64,
            Err(StreamError::Cancelled | StreamError::Failed(_) | StreamError::Interrupted) => -1,
        }
    }

    fn cancel(&self) {
        self.stream.cancel();
    }

    fn status(&self) -> QString {
        QString::from(self.stream.status().unwrap_or_default())
    }

    fn failure(&self) -> QString {
        QString::from(self.stream.failure().unwrap_or_default())
    }
}
