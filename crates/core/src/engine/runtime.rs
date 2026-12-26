//! A background tokio runtime for network and disk work, so none of it
//! runs on the UI thread. Results go back to the UI through whatever the
//! caller captures in the future (in the app, a queue onto Qt's loop).

use std::future::Future;
use std::sync::OnceLock;

use tokio::runtime::Runtime;
use tokio::task::JoinHandle;

fn runtime() -> &'static Runtime {
    static RUNTIME: OnceLock<Runtime> = OnceLock::new();
    RUNTIME.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(4)
            .thread_name("channex-net")
            .enable_all()
            .build()
            .expect("couldn't start the background runtime")
    })
}

/// Runs `future` on the background runtime.
pub fn spawn<F>(future: F) -> JoinHandle<F::Output>
where
    F: Future + Send + 'static,
    F::Output: Send + 'static,
{
    runtime().spawn(future)
}

/// Runs blocking work (disk, or a synchronous wait) off the UI thread.
pub fn spawn_blocking<T: Send + 'static>(f: impl FnOnce() -> T + Send + 'static) -> JoinHandle<T> {
    runtime().spawn_blocking(f)
}

/// Runs `future` to completion, blocking the calling thread. For code
/// called synchronously from other threads (the media player reading a
/// stream); never call it from a runtime task or the UI thread.
pub fn block_on<F: Future>(future: F) -> F::Output {
    runtime().block_on(future)
}
