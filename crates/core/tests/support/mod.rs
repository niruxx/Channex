//! A tiny HTTP server for tests: canned answers per path, byte ranges, and
//! switchable misbehaviour (rate limits, dropped connections, stalls), so
//! the engine is tested without touching any real site.

use std::collections::HashMap;
use std::io::{BufRead, BufReader, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

#[derive(Clone)]
pub enum Reply {
    /// 200, or 206 for a range request.
    Bytes(Vec<u8>),
    /// 200 with the whole body even when a range was asked for.
    NoRanges(Vec<u8>),
    Status(u16),
    /// This status (with `Retry-After: 0`) this many times, then the bytes.
    Flaky(u16, usize, Vec<u8>),
    /// Sends half of what it promised and hangs up, this many times.
    Drops(usize, Vec<u8>),
    /// Accepts the request and never answers.
    Hang,
}

#[derive(Default)]
struct Shared {
    routes: Mutex<HashMap<String, Reply>>,
    log: Mutex<Vec<String>>,
    active: AtomicUsize,
    peak: AtomicUsize,
}

pub struct MockSite {
    pub origin: String,
    shared: Arc<Shared>,
}

impl MockSite {
    pub fn start() -> Self {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let origin = format!("http://{}", listener.local_addr().unwrap());
        let shared = Arc::new(Shared::default());
        let for_thread = shared.clone();
        std::thread::spawn(move || {
            for stream in listener.incoming().flatten() {
                let shared = for_thread.clone();
                std::thread::spawn(move || serve(stream, &shared));
            }
        });
        Self { origin, shared }
    }

    pub fn route(&self, path: &str, reply: Reply) -> String {
        let mut routes = self.shared.routes.lock().unwrap();
        routes.insert(path.to_owned(), reply);
        format!("{}{path}", self.origin)
    }

    /// Requests so far, as "GET /path [range]".
    pub fn log(&self) -> Vec<String> {
        self.shared.log.lock().unwrap().clone()
    }

    /// Most requests ever in flight at once.
    pub fn peak(&self) -> usize {
        self.shared.peak.load(Ordering::SeqCst)
    }
}

fn serve(stream: TcpStream, shared: &Shared) {
    let mut reader = BufReader::new(stream.try_clone().unwrap());
    let mut request = String::new();
    if reader.read_line(&mut request).is_err() {
        return;
    }
    let mut range = None;
    loop {
        let mut line = String::new();
        if reader.read_line(&mut line).unwrap_or(0) == 0 || line.trim().is_empty() {
            break;
        }
        if let Some(value) = line.to_ascii_lowercase().strip_prefix("range: bytes=") {
            range = value.trim().trim_end_matches('-').parse::<usize>().ok();
        }
    }
    let path = request.split(' ').nth(1).unwrap_or("/").to_owned();
    let entry = match range {
        Some(start) => format!("GET {path} {start}-"),
        None => format!("GET {path}"),
    };
    shared.log.lock().unwrap().push(entry);
    let active = shared.active.fetch_add(1, Ordering::SeqCst) + 1;
    shared.peak.fetch_max(active, Ordering::SeqCst);
    let reply = {
        let mut routes = shared.routes.lock().unwrap();
        let reply = routes.get(&path).cloned();
        if let Some(Reply::Flaky(_, n, _) | Reply::Drops(n, _)) = routes.get_mut(&path) {
            *n = n.saturating_sub(1);
        }
        reply
    };
    // Long enough for parallel requests to overlap.
    std::thread::sleep(Duration::from_millis(15));
    // Before answering: the client may ask for the next file right after.
    shared.active.fetch_sub(1, Ordering::SeqCst);
    answer(stream, reply, range);
}

fn answer(mut out: TcpStream, reply: Option<Reply>, range: Option<usize>) {
    let status = |out: &mut TcpStream, code: u16| {
        let _ = write!(
            out,
            "HTTP/1.1 {code} X\r\nRetry-After: 0\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
        );
    };
    let mut send = |body: &[u8], range: Option<usize>, cut: bool| {
        let start = range.unwrap_or(0).min(body.len());
        let part = &body[start..];
        let head = match range {
            Some(_) => format!(
                "HTTP/1.1 206 X\r\nContent-Range: bytes {start}-{}/{}\r\n",
                body.len().saturating_sub(1),
                body.len()
            ),
            None => "HTTP/1.1 200 OK\r\n".to_owned(),
        };
        let _ = write!(
            out,
            "{head}Content-Length: {}\r\nConnection: close\r\n\r\n",
            part.len()
        );
        let _ = out.write_all(if cut { &part[..part.len() / 2] } else { part });
    };
    match reply {
        None => status(&mut out, 404),
        Some(Reply::Bytes(body)) => send(&body, range, false),
        Some(Reply::NoRanges(body)) => send(&body, None, false),
        Some(Reply::Status(code)) => status(&mut out, code),
        Some(Reply::Flaky(code, left, _)) if left > 0 => status(&mut out, code),
        Some(Reply::Flaky(_, _, body)) => send(&body, range, false),
        Some(Reply::Drops(left, body)) => send(&body, range, left > 0),
        Some(Reply::Hang) => std::thread::sleep(Duration::from_secs(30)),
    }
}
