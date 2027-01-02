//! The engine against a local mock site: state and events, downloads, the
//! image cache and media streaming, including when the site misbehaves.

mod support;

use std::path::Path;
use std::sync::atomic::AtomicBool;
use std::sync::{Arc, mpsc};
use std::time::{Duration, Instant};

use channex_core::data::http::{FetchError, HttpClient};
use channex_core::data::model::{MediaLayout, Schema, Site};
use channex_core::data::store::{Bookmark, LoadOutcome};
use channex_core::engine::download_manager::FileStatus;
use channex_core::engine::images::ImageCache;
use channex_core::engine::runtime;
use channex_core::engine::state::{Event, Paths, State};
use channex_core::engine::stream::{HttpStream, StreamError};
use channex_core::view::JobRow;
use support::{MockSite, Reply};

fn paths(dir: &Path) -> Paths {
    Paths {
        data: dir.join("data"),
        cache: dir.join("cache"),
        default_downloads: dir.join("downloads"),
        legacy_data_file: None,
    }
}

/// A fresh state whose events arrive on a channel.
fn open_state(dir: &Path) -> (Arc<State>, mpsc::Receiver<Event>) {
    let (state, outcome) = State::open(paths(dir)).unwrap();
    assert_eq!(outcome, LoadOutcome::Loaded);
    let (tx, rx) = mpsc::channel();
    state.subscribe(move |event| tx.send(event.clone()).is_ok());
    (state, rx)
}

fn wait_for(rx: &mpsc::Receiver<Event>, wanted: impl Fn(&Event) -> bool) -> Event {
    let deadline = Instant::now() + Duration::from_secs(10);
    loop {
        let left = deadline.saturating_duration_since(Instant::now());
        let event = rx.recv_timeout(left).expect("the event never came");
        if wanted(&event) {
            return event;
        }
    }
}

fn mock_board(site: &MockSite) -> Site {
    Site {
        id: "mock".into(),
        name: "Mock".into(),
        schema: Schema::Yotsuba,
        media_layout: MediaLayout::FlatCdn,
        api_origin: site.origin.clone(),
        site_origin: site.origin.clone(),
        media_origin: site.origin.clone(),
        is_custom: true,
        ..Default::default()
    }
}

fn body(len: usize) -> Vec<u8> {
    (0..len).map(|i| (i * 31 % 251) as u8).collect()
}

fn job_files(site: &MockSite, names: &[(&str, Reply)]) -> Vec<(String, String)> {
    names
        .iter()
        .enumerate()
        .map(|(i, (name, reply))| {
            (
                site.route(&format!("/f{i}"), reply.clone()),
                (*name).to_owned(),
            )
        })
        .collect()
}

// --- State ------------------------------------------------------------

#[test]
fn settings_are_checked_saved_and_announced() {
    let dir = tempfile::tempdir().unwrap();
    let (state, rx) = open_state(dir.path());
    state.set_setting("blurNsfw", false.into()).unwrap();
    assert_eq!(rx.recv().unwrap(), Event::Settings);
    state.set_setting("blurNsfw", false.into()).unwrap();
    assert!(rx.try_recv().is_err(), "no event when nothing changed");
    assert!(state.set_setting("nope", 1.into()).is_err());
    assert!(state.set_setting("blurNsfw", "yes".into()).is_err());
    assert!(!state.read(|d| d.settings.blur_nsfw));

    let (again, _) = open_state(dir.path());
    assert!(!again.read(|d| d.settings.blur_nsfw), "it was saved");
}

#[test]
fn events_at_the_same_moment_all_arrive() {
    let dir = tempfile::tempdir().unwrap();
    let (state, rx) = open_state(dir.path());
    std::thread::scope(|scope| {
        for _ in 0..8 {
            scope.spawn(|| (0..500).for_each(|_| state.downloads().clear_finished()));
        }
    });
    assert_eq!(rx.try_iter().count(), 8 * 500);
}

#[test]
fn boards_load_and_fall_back() {
    let dir = tempfile::tempdir().unwrap();
    let mock = MockSite::start();
    let (state, rx) = open_state(dir.path());
    let mut site = mock_board(&mock);
    site.default_boards = vec![channex_core::data::model::Board::new("x", "Built In")];
    state.update_settings(|s| s.custom_sites.push(site));

    let first = state.boards("mock");
    assert!(first.loading);
    assert_eq!(first.boards.len(), 1, "built-in boards show meanwhile");
    let is_boards = |e: &Event| matches!(e, Event::Boards(_));
    wait_for(&rx, is_boards);
    wait_for(&rx, is_boards);
    let failed = state.boards("mock");
    assert!(failed.error.is_some() && !failed.loading && failed.boards.len() == 1);

    mock.route(
        "/boards.json",
        Reply::Bytes(br#"{"boards": [{"board": "g", "title": "Tech", "ws_board": 1}]}"#.to_vec()),
    );
    state.load_boards("mock");
    wait_for(&rx, is_boards);
    wait_for(&rx, is_boards);
    let codes: Vec<String> = state
        .boards("mock")
        .boards
        .into_iter()
        .map(|b| b.code)
        .collect();
    assert_eq!(codes, ["g", "x"]);
}

#[test]
fn bookmarks_learn_about_new_replies() {
    let dir = tempfile::tempdir().unwrap();
    let mock = MockSite::start();
    let (state, _rx) = open_state(dir.path());
    state.update_settings(|s| s.custom_sites.push(mock_board(&mock)));
    state.update_bookmarks(|d| {
        for thread_id in ["1", "2"] {
            let mark = Bookmark {
                site_id: "mock".into(),
                board_code: "g".into(),
                thread_id: thread_id.into(),
                reply_count: 1,
                ..Default::default()
            };
            d.toggle_bookmark(mark, 0);
        }
    });
    mock.route(
        "/g/thread/1.json",
        Reply::Bytes(
            br#"{"posts": [{"no": 1, "resto": 0}, {"no": 2, "resto": 1}, {"no": 3, "resto": 1}, {"no": 4, "resto": 1}]}"#
                .to_vec(),
        ),
    );
    let failed = runtime::block_on(state.clone().check_bookmarks());
    assert_eq!(failed, 1, "thread 2 is gone");
    let new = |id: &str| state.read(|d| d.bookmark("mock", "g", id).unwrap().new_replies());
    assert_eq!((new("1"), new("2")), (2, 0));
    state.note_replies("mock", "g", "1", 3, true);
    assert_eq!(new("1"), 0, "opening the thread marks them seen");
}

#[test]
fn a_finished_listener_is_dropped() {
    let dir = tempfile::tempdir().unwrap();
    let (state, _) = State::open(paths(dir.path())).unwrap();
    let (tx, rx) = mpsc::channel();
    state.subscribe(move |_| {
        tx.send(()).unwrap();
        false
    });
    state.update_settings(|_| ());
    state.update_settings(|_| ());
    assert_eq!(rx.iter().count(), 1);
}

// --- Downloads --------------------------------------------------------

#[test]
fn downloads_save_retry_and_never_overwrite() {
    let dir = tempfile::tempdir().unwrap();
    let mock = MockSite::start();
    let (state, rx) = open_state(dir.path());
    let to = dir.path().join("downloads/thread");
    std::fs::create_dir_all(&to).unwrap();
    std::fs::write(to.join("a.png"), "mine").unwrap();
    let files = job_files(
        &mock,
        &[
            ("a.png", Reply::Bytes(body(5000))),
            ("a.png", Reply::Bytes(body(10))),
            ("../evil.png", Reply::Bytes(body(20))),
            ("gone.png", Reply::Flaky(500, 1, body(30))),
            ("cut.png", Reply::Drops(9, body(4000))),
        ],
    );
    let id = state.downloads().start_job("Thread", to.clone(), files);
    assert_eq!(state.downloads().active_count(), 1);
    wait_for(&rx, |e| *e == Event::JobFinished(id));

    let job = state.downloads().job(id).unwrap();
    let names: Vec<&str> = job.files.iter().map(|f| f.name.as_str()).collect();
    assert_eq!(
        names,
        [
            "a (1).png",
            "a (2).png",
            ".._evil.png",
            "gone.png",
            "cut.png"
        ]
    );
    assert_eq!(std::fs::read(to.join("a.png")).unwrap(), b"mine");
    assert_eq!(std::fs::read(to.join("a (1).png")).unwrap(), body(5000));
    assert_eq!((job.done(), job.failed()), (3, 2));
    assert_eq!(
        job.files[3].status,
        FileStatus::Failed("The server answered 500".into())
    );
    assert!(!to.join("cut.png").exists() && !to.join("cut.png.part").exists());
    assert_eq!(JobRow::new(&job).state, "failed");

    // Trying again only touches what failed.
    let before = mock.log().len();
    state.downloads().retry(id);
    wait_for(&rx, |e| *e == Event::JobFinished(id));
    assert_eq!(mock.log().len(), before + 2);
    let job = state.downloads().job(id).unwrap();
    assert_eq!((job.done(), job.failed()), (4, 1));

    state.downloads().clear_finished();
    assert!(state.downloads().jobs().is_empty());
    assert!(to.join("gone.png").exists(), "files are kept");
}

#[test]
fn at_most_four_files_download_at_once() {
    let dir = tempfile::tempdir().unwrap();
    let mock = MockSite::start();
    let (state, rx) = open_state(dir.path());
    let files = (0..20)
        .map(|i| {
            let url = mock.route(&format!("/{i}"), Reply::Bytes(body(100)));
            (url, format!("{i}.jpg"))
        })
        .collect();
    let id = state
        .downloads()
        .start_job("Many", dir.path().join("many"), files);
    wait_for(&rx, |e| *e == Event::JobFinished(id));
    assert_eq!(state.downloads().job(id).unwrap().done(), 20);
    assert!(mock.peak() <= 4, "peak was {}", mock.peak());
}

#[test]
fn a_cancelled_job_stops_and_can_be_retried() {
    let dir = tempfile::tempdir().unwrap();
    let mock = MockSite::start();
    let (state, rx) = open_state(dir.path());
    let to = dir.path().join("c");
    let files = job_files(&mock, &[("slow.webm", Reply::Hang)]);
    let id = state.downloads().start_job("Slow", to.clone(), files);
    std::thread::sleep(Duration::from_millis(100));
    state.downloads().remove_job(id);
    assert!(state.downloads().job(id).is_some(), "still running");
    state.downloads().cancel(id);
    wait_for(&rx, |e| *e == Event::JobFinished(id));
    let job = state.downloads().job(id).unwrap();
    assert_eq!(JobRow::new(&job).state, "cancelled");

    mock.route("/f0", Reply::Bytes(body(9)));
    state.downloads().retry(id);
    wait_for(&rx, |e| *e == Event::JobFinished(id));
    assert_eq!(std::fs::read(to.join("slow.webm")).unwrap(), body(9));
}

// --- Images -----------------------------------------------------------

#[test]
fn images_are_fetched_once_then_read_from_disk() {
    let dir = tempfile::tempdir().unwrap();
    let mock = MockSite::start();
    let cache = ImageCache::new(dir.path().join("t"), HttpClient::new().unwrap());
    let url = mock.route("/t.jpg", Reply::Bytes(body(300)));
    let live = Arc::new(AtomicBool::new(false));
    for _ in 0..2 {
        let bytes = runtime::block_on(cache.fetch(&url, &live)).unwrap();
        assert_eq!(bytes, Some(body(300)));
    }
    assert_eq!(mock.log().len(), 1);
    assert_eq!(cache.usage(), 300);

    let gone = format!("{}/missing", mock.origin);
    assert!(matches!(
        runtime::block_on(cache.fetch(&gone, &live)),
        Err(FetchError::Status { status: 404, .. })
    ));
    let cancelled = Arc::new(AtomicBool::new(true));
    let other = mock.route("/other.jpg", Reply::Bytes(body(1)));
    assert_eq!(
        runtime::block_on(cache.fetch(&other, &cancelled)).unwrap(),
        None
    );
    assert_eq!(mock.log().len(), 2, "a cancelled request is never sent");
}

// --- Streaming --------------------------------------------------------

fn stream(url: &str) -> HttpStream {
    HttpStream::new(HttpClient::new().unwrap(), url, 0)
}

fn read_all(stream: &HttpStream, from: u64) -> Result<Vec<u8>, StreamError> {
    let (mut out, mut buffer) = (Vec::new(), [0; 7000]);
    loop {
        match stream.read(from + out.len() as u64, &mut buffer)? {
            0 => return Ok(out),
            n => out.extend_from_slice(&buffer[..n]),
        }
    }
}

#[test]
fn streams_seek_with_few_requests() {
    let mock = MockSite::start();
    let data = body(3_000_000);
    let s = stream(&mock.route("/v.webm", Reply::Bytes(data.clone())));
    s.prepare().unwrap();
    assert_eq!(s.size(), Some(3_000_000));
    // Like a demuxer: the header, the index at the end, then the start.
    let mut buffer = [0; 1000];
    assert!(s.read(0, &mut buffer).unwrap() > 0);
    assert_eq!(read_all(&s, 2_900_000).unwrap(), data[2_900_000..]);
    assert_eq!(read_all(&s, 0).unwrap(), data);
    assert_eq!(read_all(&s, 1_000_000).unwrap(), data[1_000_000..]);
    assert!(mock.log().len() <= 3, "too many requests: {:?}", mock.log());
    assert_eq!(s.read(3_000_000, &mut buffer), Ok(0));
}

#[test]
fn streams_work_without_range_support() {
    let mock = MockSite::start();
    let data = body(200_000);
    let s = stream(&mock.route("/v.mp4", Reply::NoRanges(data.clone())));
    s.prepare().unwrap();
    assert_eq!(read_all(&s, 150_000).unwrap(), data[150_000..]);
    assert_eq!(read_all(&s, 0).unwrap(), data);
}

#[test]
fn streams_wait_out_a_short_rate_limit() {
    let mock = MockSite::start();
    let s = stream(&mock.route("/v", Reply::Flaky(429, 2, body(100))));
    s.prepare().unwrap();
    assert_eq!(read_all(&s, 0).unwrap(), body(100));
    assert_eq!(s.failure(), None);
    assert_eq!(s.status(), None);
}

#[test]
fn a_lasting_rate_limit_stops_for_good() {
    let mock = MockSite::start();
    let s = stream(&mock.route("/v", Reply::Status(429)));
    assert!(matches!(s.prepare(), Err(StreamError::Failed(_))));
    let requests = mock.log().len();
    assert_eq!(requests, 3);
    assert!(s.failure().unwrap().contains("429"));
    let s2 = stream(&format!("{}/nowhere", mock.origin));
    assert_eq!(
        s2.prepare(),
        Err(StreamError::Failed("the server answered 404".into()))
    );
    // No more requests once it has given up.
    let _ = s.read(0, &mut [0; 10]);
    assert_eq!(mock.log().len(), requests + 1);
}

#[test]
fn a_dropped_connection_resumes() {
    let mock = MockSite::start();
    let data = body(400_000);
    let s = stream(&mock.route("/v", Reply::Drops(1, data.clone())));
    s.prepare().unwrap();
    assert_eq!(read_all(&s, 0).unwrap(), data);

    let s = stream(&mock.route("/w", Reply::Drops(99, data)));
    s.prepare().unwrap();
    // Every connection gets half of what's left; with more than one drop
    // in a row at the same spot it gives up, never returning short data.
    match read_all(&s, 0) {
        Ok(all) => assert_eq!(all, body(400_000)),
        Err(e) => assert!(matches!(e, StreamError::Failed(_))),
    }
}

#[test]
fn cancelling_frees_a_stuck_read_at_once() {
    let mock = MockSite::start();
    let s = Arc::new(stream(&mock.route("/v", Reply::Hang)));
    let reader = s.clone();
    let handle = std::thread::spawn(move || reader.prepare());
    std::thread::sleep(Duration::from_millis(150));
    let start = Instant::now();
    s.cancel();
    assert_eq!(handle.join().unwrap(), Err(StreamError::Cancelled));
    assert!(start.elapsed() < Duration::from_millis(500));
}

#[tokio::test]
async fn automatic_site_detection() {
    use channex_core::data::adapters::detect::detect;
    let client = HttpClient::new().unwrap();
    for (path, body, engine) in [
        ("/boards.json", r#"[{"uri":"g"}]"#, "yotsuba"),
        (
            "/boards.js?json=1",
            r#"{"boards":[{"boardUri":"tech"}]}"#,
            "lynxchan",
        ),
        (
            "/posts.json?limit=1",
            r#"[{"id":1,"tag_string":"test"}]"#,
            "danbooru",
        ),
        (
            "/posts.json?limit=1",
            r#"{"posts":[{"file":{},"tags":{}}]}"#,
            "e621",
        ),
        (
            "/post.json?limit=1",
            r#"[{"id":1,"tags":"test"}]"#,
            "moebooru",
        ),
        (
            "/index.php?page=dapi&s=post&q=index&json=1&limit=1",
            r#"{"post":[{"id":1,"tags":"test"}]}"#,
            "dapi",
        ),
        (
            "/api/v1/json/search/images?q=*&per_page=1",
            r#"{"images":[],"total":0}"#,
            "philomena",
        ),
    ] {
        let mock = MockSite::start();
        mock.route(path, Reply::Bytes(body.as_bytes().to_vec()));
        assert_eq!(detect(&client, &mock.origin).await.unwrap().engine, engine);
    }
    let mock = MockSite::start();
    mock.route("/boards.json", Reply::Bytes(b"<html>error</html>".to_vec()));
    assert!(detect(&client, &mock.origin).await.is_err());
    assert!(detect(&client, "file:///tmp/test").await.is_err());
    assert_eq!(
        detect(&client, "https://sushigirl.cafe/")
            .await
            .unwrap()
            .preset
            .as_deref(),
        Some("sushichan")
    );
}
