//! A seekable view of a file over HTTP, so videos play straight from the
//! site through the app's own HTTP client (same user agent, cookies and
//! proxy as everything else) and nothing is written to disk.
//!
//! Reads continue the current response, and a new `Range` request is only
//! made when the player seeks somewhere else. Data already received (up to
//! 8 MB per video) is kept in memory so the demuxer's repeated reads of
//! the header and index don't each cost a request - which matters on CDNs
//! that rate-limit.
//!
//! The player reads from its own threads and waits for a read to return
//! before it can stop, so every network wait here also watches
//! [`HttpStream::cancel`] and gives up at once when it's called.

use std::collections::BTreeMap;
use std::future::Future;
use std::sync::Mutex;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

use tokio_util::sync::CancellationToken;

use super::runtime;
use crate::data::http::HttpClient;

/// Seeking forward by up to this much reads and discards instead of
/// opening a new request (fewer requests, gentler on rate limits).
const SKIP_LIMIT: u64 = 512 * 1024;
/// Retries for rate-limited (429) or flaky (5xx) answers. Kept low:
/// retrying a rate limit quickly only extends it.
const RETRIES: u32 = 2;
/// Longest wait honoured from a `Retry-After` header.
const MAX_RETRY_AFTER: Duration = Duration::from_secs(10);
/// What a rate-limited request reports, so the viewer can explain it.
pub const RATE_LIMITED: &str = "rate-limited (HTTP 429)";
/// Received data kept in memory per stream.
const MEMORY_CACHE: usize = 8 * 1024 * 1024;
/// A new request starts this far before the wanted position, so the
/// demuxer's small backward steps (e.g. while reading the index at the
/// end of a file) are already in memory.
const BACK_FETCH: u64 = 64 * 1024;
const UNKNOWN: u64 = u64::MAX;

/// The open response and what's been received but not read.
#[derive(Default)]
struct Io {
    response: Option<reqwest::Response>,
    /// Stream position the open response will deliver next.
    response_pos: u64,
    pending: Vec<u8>,
    pending_offset: usize,
    /// Chunks already received, by file offset (up to `MEMORY_CACHE`).
    received: BTreeMap<u64, Vec<u8>>,
    received_bytes: usize,
}

impl Io {
    fn pending_len(&self) -> usize {
        self.pending.len() - self.pending_offset
    }

    fn reset(&mut self) {
        self.response = None;
        self.pending.clear();
        self.pending_offset = 0;
    }

    /// Copies from already-received data at `pos`, if there is any.
    fn read_received(&self, pos: u64, buffer: &mut [u8]) -> Option<usize> {
        let (start, chunk) = self.received.range(..=pos).next_back()?;
        let offset = usize::try_from(pos - start).ok()?;
        if offset >= chunk.len() {
            return None;
        }
        let n = buffer.len().min(chunk.len() - offset);
        buffer[..n].copy_from_slice(&chunk[offset..offset + n]);
        Some(n)
    }

    /// Keeps a chunk received at `pos` for later reads, while there's room.
    fn remember(&mut self, pos: u64, chunk: &[u8]) {
        if self.received_bytes + chunk.len() > MEMORY_CACHE
            || self.read_received(pos, &mut [0]).is_some()
        {
            return;
        }
        self.received_bytes += chunk.len();
        self.received.insert(pos, chunk.to_vec());
    }
}

/// Why a read returned no data.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum StreamError {
    Cancelled,
    /// Given up for good; [`HttpStream::failure`] has the same reason.
    Failed(String),
    /// The connection dropped partway.
    Interrupted,
}

pub struct HttpStream {
    url: String,
    client: HttpClient,
    size: AtomicU64,
    io: Mutex<Io>,
    cancelled: CancellationToken,
    /// Why the stream is waiting, while it is.
    status: Mutex<Option<String>>,
    /// Set when a request failed for good (retries used up). Every later
    /// request then fails the same way without touching the network:
    /// players otherwise keep retrying elsewhere in the file, which looks
    /// like loading forever and hits a rate-limiting site harder.
    failure: Mutex<Option<String>>,
}

impl HttpStream {
    /// `size` is the file's length in bytes if the site's API gave it (0 =
    /// unknown).
    pub fn new(client: HttpClient, url: &str, size: u64) -> Self {
        Self {
            url: url.to_owned(),
            client,
            size: AtomicU64::new(if size > 0 { size } else { UNKNOWN }),
            io: Mutex::default(),
            cancelled: CancellationToken::new(),
            status: Mutex::default(),
            failure: Mutex::default(),
        }
    }

    /// Opens the first request, so that the size is known (and any refusal
    /// has been reported) before a player gets the stream. Blocking.
    pub fn prepare(&self) -> Result<(), StreamError> {
        let mut io = self.io.lock().unwrap();
        self.open(&mut io, 0)?;
        if self.size().is_none() {
            let reason = "the server didn't say how big the file is".to_owned();
            *self.failure.lock().unwrap() = Some(reason.clone());
            return Err(StreamError::Failed(reason));
        }
        Ok(())
    }

    /// The file's length, once known.
    pub fn size(&self) -> Option<u64> {
        let size = self.size.load(Ordering::SeqCst);
        (size != UNKNOWN).then_some(size)
    }

    /// Makes every current and future read return right away.
    pub fn cancel(&self) {
        self.cancelled.cancel();
    }

    /// What the stream is waiting on, if it's held up (for example,
    /// "The site is limiting how fast files load. Trying again in 3 s…").
    pub fn status(&self) -> Option<String> {
        self.status.lock().unwrap().clone()
    }

    /// Why the stream gave up, once it has (it won't try again).
    pub fn failure(&self) -> Option<String> {
        self.failure.lock().unwrap().clone()
    }

    /// Reads at `pos`; `Ok(0)` is the end of the file. Blocking.
    pub fn read(&self, pos: u64, buffer: &mut [u8]) -> Result<usize, StreamError> {
        if self.cancelled.is_cancelled() {
            return Err(StreamError::Cancelled);
        }
        let mut io = self.io.lock().unwrap();
        if buffer.is_empty() || self.size().is_some_and(|size| pos >= size) {
            return Ok(0);
        }
        // Data we've already received needs no network at all.
        if let Some(n) = io.read_received(pos, buffer) {
            return Ok(n);
        }
        // A connection left idle (a paused video) is often closed by the
        // site: pick up where it stopped instead of failing.
        let mut result = self.read_network(&mut io, pos, buffer);
        if result == Err(StreamError::Interrupted) {
            io.reset();
            result = self.read_network(&mut io, pos, buffer);
        }
        if result == Err(StreamError::Interrupted) {
            let reason = "the download was interrupted".to_owned();
            *self.failure.lock().unwrap() = Some(reason.clone());
            return Err(StreamError::Failed(reason));
        }
        result
    }

    fn read_network(&self, io: &mut Io, pos: u64, buffer: &mut [u8]) -> Result<usize, StreamError> {
        if io.response.is_some() && io.response_pos <= pos && pos - io.response_pos <= SKIP_LIMIT {
            self.skip_to(io, pos)?;
        } else {
            self.open(io, pos)?;
        }
        if io.pending_len() == 0 && !self.fill(io)? {
            // Ended before the size it promised.
            return match self.size() {
                Some(size) if pos < size => Err(StreamError::Interrupted),
                _ => Ok(0),
            };
        }
        let n = buffer.len().min(io.pending_len());
        let start = io.pending_offset;
        buffer[..n].copy_from_slice(&io.pending[start..start + n]);
        io.pending_offset += n;
        io.response_pos += n as u64;
        Ok(n)
    }

    /// Reads and discards until the response is at `pos`.
    fn skip_to(&self, io: &mut Io, pos: u64) -> Result<(), StreamError> {
        while io.response_pos < pos {
            if io.pending_len() == 0 && !self.fill(io)? {
                break;
            }
            let skip = (pos - io.response_pos).min(io.pending_len() as u64) as usize;
            io.pending_offset += skip;
            io.response_pos += skip as u64;
        }
        Ok(())
    }

    /// Opens `GET` with `Range: bytes=<start>-`, starting a little before
    /// `pos` (see `BACK_FETCH`) and reading up to it.
    fn open(&self, io: &mut Io, wanted: u64) -> Result<(), StreamError> {
        io.reset();
        if let Some(failure) = self.failure() {
            return Err(StreamError::Failed(failure));
        }
        let pos = wanted.saturating_sub(BACK_FETCH);
        let response = self.wait(self.request(pos));
        *self.status.lock().unwrap() = None;
        let response = response?.map_err(|reason| {
            *self.failure.lock().unwrap() = Some(reason.clone());
            StreamError::Failed(reason)
        })?;

        if response.status() == reqwest::StatusCode::PARTIAL_CONTENT {
            // "Content-Range: bytes 100-999/1000"
            let total = response
                .headers()
                .get(reqwest::header::CONTENT_RANGE)
                .and_then(|v| v.to_str().ok())
                .and_then(|v| v.rsplit('/').next())
                .and_then(|total| total.parse::<u64>().ok());
            if let Some(total) = total {
                self.size.store(total, Ordering::SeqCst);
            }
            io.response_pos = pos;
        } else {
            // The server ignored the range and sends the whole file.
            if let Some(total) = response.content_length() {
                self.size.store(total, Ordering::SeqCst);
            }
            io.response_pos = 0;
        }
        io.response = Some(response);
        // Read up to where we wanted to be (the back-fetched part, or
        // everything before it if the server ignored the range).
        self.skip_to(io, wanted)
    }

    async fn request(&self, pos: u64) -> Result<reqwest::Response, String> {
        let mut attempt = 0;
        loop {
            let result = self
                .client
                .reqwest()
                .get(&self.url)
                .header(reqwest::header::RANGE, format!("bytes={pos}-"))
                .send()
                .await;
            // Wait as long as the server asks (Retry-After, in seconds),
            // else back off: 1 s, then 3 s.
            let mut delay = Duration::from_millis(if attempt == 0 { 1000 } else { 3000 });
            let waiting_because = match result {
                Ok(r) if r.status().is_success() => return Ok(r),
                Ok(r)
                    if (r.status().as_u16() == 429 || r.status().is_server_error())
                        && attempt < RETRIES =>
                {
                    let asked = r
                        .headers()
                        .get(reqwest::header::RETRY_AFTER)
                        .and_then(|v| v.to_str().ok())
                        .and_then(|v| v.trim().parse::<u64>().ok());
                    if let Some(secs) = asked {
                        delay = Duration::from_secs(secs).min(MAX_RETRY_AFTER);
                    }
                    if r.status().as_u16() == 429 {
                        "The site is limiting how fast files load".to_owned()
                    } else {
                        format!("The site answered {}", r.status().as_u16())
                    }
                }
                Ok(r) if r.status().as_u16() == 429 => return Err(RATE_LIMITED.to_owned()),
                Ok(r) => return Err(format!("the server answered {}", r.status().as_u16())),
                Err(_) if attempt < RETRIES => "Couldn't reach the site".to_owned(),
                Err(e) => return Err(format!("couldn't connect: {e}")),
            };
            *self.status.lock().unwrap() = Some(format!(
                "{waiting_because}. Trying again in {} s\u{2026}",
                delay.as_secs().max(1)
            ));
            attempt += 1;
            // (Cancelling the read also cuts this wait short.)
            tokio::time::sleep(delay).await;
        }
    }

    /// Fetches the next chunk into `pending`. `false` at end of data.
    fn fill(&self, io: &mut Io) -> Result<bool, StreamError> {
        let Some(mut response) = io.response.take() else {
            return Ok(false);
        };
        let chunk = self.wait(async move { response.chunk().await.map(|c| (c, response)) })?;
        match chunk {
            Ok((Some(bytes), response)) => {
                io.remember(io.response_pos, &bytes);
                io.pending = bytes.to_vec();
                io.pending_offset = 0;
                io.response = Some(response);
                Ok(true)
            }
            Ok((None, _)) => Ok(false),
            Err(_) => Err(StreamError::Interrupted),
        }
    }

    /// Runs `future` on the background runtime, giving up as soon as the
    /// stream is cancelled.
    fn wait<F: Future>(&self, future: F) -> Result<F::Output, StreamError> {
        runtime::block_on(async {
            tokio::select! {
                output = future => Ok(output),
                () = self.cancelled.cancelled() => Err(StreamError::Cancelled),
            }
        })
    }
}
