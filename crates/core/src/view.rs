//! What the UI shows: rows for each list and the text in them, built from
//! the models. Field names (camelCase) are the names QML sees.

use std::collections::HashMap;

use serde::Serialize;

use crate::data::adapters::thread_web_url;
use crate::data::http::FetchError;
use crate::data::model::{BooruApi, Post, PostFile, Schema, Site, Thread};
use crate::data::sites::resolve_link;
use crate::data::store::Bookmark;
use crate::engine::download_manager::{FileStatus, Job};
use crate::engine::stream::RATE_LIMITED;

/// Most file rows shown per download job (big threads can have hundreds).
const MAX_JOB_FILES: usize = 400;

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FileRow {
    pub url: String,
    pub thumb: String,
    pub name: String,
    pub ext: String,
    /// "JPG · 151 KB · 1860×1713"
    pub details: String,
    pub width: u32,
    pub height: u32,
    /// Bytes, 0 if unknown.
    pub size: u64,
    /// Which viewer shows it: `image`, `gif`, `video` or `other`.
    pub kind: &'static str,
    pub spoiler: bool,
}

impl FileRow {
    pub fn new(file: &PostFile) -> Self {
        let ext = file.ext.trim_start_matches('.').to_uppercase();
        let mut details = vec![ext.clone(), format_size(file.size)];
        if file.width > 0 {
            details.push(format!("{}×{}", file.width, file.height));
        }
        details.retain(|p| !p.is_empty());
        let kind = match file.ext.to_ascii_lowercase().as_str() {
            _ if file.is_video => "video",
            ".gif" => "gif",
            ".jpg" | ".jpeg" | ".png" | ".webp" | ".bmp" | ".avif" | ".jxl" => "image",
            // PDFs, SWFs, …
            _ => "other",
        };
        Self {
            url: file.url.clone(),
            thumb: file.thumb_url.clone(),
            name: file.name.clone(),
            ext,
            details: details.join(" · "),
            width: file.width,
            height: file.height,
            size: file.size,
            kind,
            spoiler: file.spoiler,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CatalogRow {
    pub key: String,
    /// Subject, else the start of the post, else "Thread <id>".
    pub title: String,
    /// The post's text, when the title isn't already it.
    pub excerpt: String,
    /// "133 posts · 102 files"
    pub stats: String,
    pub sticky: bool,
    pub closed: bool,
    pub thumb: String,
    pub video: bool,
    /// The thumbnail should be blurred if that setting is on.
    pub sensitive: bool,
    pub bookmarked: bool,
}

impl CatalogRow {
    pub fn new(site: &Site, post: &Post, bookmarked: bool) -> Self {
        let file = post.files.first();
        let text = post.comment.excerpt(300);
        let (title, excerpt) = if !post.subject.is_empty() {
            (post.subject.clone(), text)
        } else if !text.is_empty() {
            (text, String::new())
        } else {
            (post.title(), String::new())
        };
        Self {
            key: post.thread_id.clone(),
            title,
            // A booru post's text only repeats its tags.
            excerpt: if site.schema == Schema::Booru {
                String::new()
            } else {
                excerpt
            },
            stats: catalog_stats(site, post),
            sticky: post.sticky,
            closed: post.closed,
            thumb: file.map(|f| f.thumb_url.clone()).unwrap_or_default(),
            video: file.is_some_and(|f| f.is_video),
            sensitive: file.is_some_and(|f| site.nsfw || f.spoiler),
            bookmarked,
        }
    }
}

fn catalog_stats(site: &Site, post: &Post) -> String {
    if site.schema == Schema::Booru {
        let score = format!("Score {}", post.score.unwrap_or_default());
        return match rating_name(site, &post.rating) {
            "" => score,
            rating => format!("{score} · {rating}"),
        };
    }
    // Sites count replies and their files; the thread itself is one more.
    let posts = post.reply_count as usize + 1;
    let files = post.image_count as usize + post.files.len();
    count_text(posts, files)
}

fn rating_name(site: &Site, rating: &str) -> &'static str {
    match rating {
        "g" | "general" => "General",
        // Danbooru added "general" and moved "s" to mean sensitive.
        "s" if site.booru_api == BooruApi::Danbooru => "Sensitive",
        "s" | "safe" => "Safe",
        "suggestive" => "Suggestive",
        "grimdark" => "Grimdark",
        "semi-grimdark" => "Semi-grimdark",
        "grotesque" => "Grotesque",
        "sensitive" => "Sensitive",
        "q" | "questionable" => "Questionable",
        "e" | "explicit" => "Explicit",
        _ => "",
    }
}

/// "133 posts · 102 files"
pub fn count_text(posts: usize, files: usize) -> String {
    format!(
        "{posts} {} · {files} {}",
        plural(posts, "post", "posts"),
        plural(files, "file", "files")
    )
}

pub fn plural<'a>(n: usize, one: &'a str, many: &'a str) -> &'a str {
    if n == 1 { one } else { many }
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PostRow {
    pub key: String,
    pub op: bool,
    pub name: String,
    pub tripcode: String,
    pub capcode: String,
    pub country: String,
    /// Unix milliseconds, 0 if unknown.
    pub time: i64,
    pub subject: String,
    /// See `Comment::to_html`; spoilers hidden.
    pub html: String,
    /// The same with spoilers shown; empty if there are none.
    pub revealed_html: String,
    pub files: Vec<FileRow>,
    /// Ids of the posts that quote this one.
    pub replies: Vec<String>,
}

/// Every post of a thread, in order.
pub fn post_rows(site: &Site, board: &str, thread: &Thread) -> Vec<PostRow> {
    let backlinks: HashMap<String, Vec<String>> = thread.backlinks();
    let thread_id = &thread.op.thread_id;
    let resolve = |node: &_| resolve_link(site, board, thread_id, node);
    thread
        .posts()
        .map(|post| PostRow {
            key: post.id.clone(),
            op: post.is_op,
            name: post.display_name().to_owned(),
            tripcode: post.tripcode.clone(),
            capcode: post.capcode.clone(),
            country: post.country_name.clone(),
            time: post.timestamp,
            subject: post.subject.clone(),
            html: post.comment.to_html(false, &resolve),
            revealed_html: if post.comment.has_spoiler() {
                post.comment.to_html(true, &resolve)
            } else {
                String::new()
            },
            files: post.files.iter().map(FileRow::new).collect(),
            replies: backlinks.get(&post.id).cloned().unwrap_or_default(),
        })
        .collect()
}

/// A post's address on the site itself.
pub fn post_link(site: &Site, board: &str, post: &Post) -> String {
    let page = thread_web_url(site, board, &post.thread_id);
    match site.schema {
        Schema::Booru => page,
        _ if site.id == "4chan" => format!("{page}#p{}", post.id),
        _ => format!("{page}#{}", post.id),
    }
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct BookmarkRow {
    pub key: String,
    pub site_id: String,
    pub board: String,
    pub thread_id: String,
    pub title: String,
    /// "4chan · /g/ · No.123"
    pub place: String,
    pub thumb: String,
    pub sensitive: bool,
    pub new_replies: u32,
}

/// Which bookmarks to show, and in what order.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum BookmarkSort {
    /// Most recently added first.
    #[default]
    Added,
    /// Most new replies first.
    New,
    Title,
}

impl BookmarkSort {
    pub fn from_id(id: &str) -> Self {
        match id {
            "new" => Self::New,
            "title" => Self::Title,
            _ => Self::Added,
        }
    }
}

pub fn bookmark_rows(
    bookmarks: &[Bookmark],
    sites: &[Site],
    query: &str,
    sort: BookmarkSort,
) -> Vec<BookmarkRow> {
    let needle = query.trim().to_lowercase();
    let mut rows: Vec<BookmarkRow> = bookmarks
        .iter()
        .rev()
        .map(|b| {
            let site = sites.iter().find(|s| s.id == b.site_id);
            BookmarkRow {
                key: format!("{}/{}/{}", b.site_id, b.board_code, b.thread_id),
                site_id: b.site_id.clone(),
                board: b.board_code.clone(),
                thread_id: b.thread_id.clone(),
                title: if b.subject.is_empty() {
                    format!("Thread {}", b.thread_id)
                } else {
                    b.subject.clone()
                },
                place: format!(
                    "{} · /{}/ · No.{}",
                    site.map_or(b.site_id.as_str(), |s| s.name.as_str()),
                    b.board_code,
                    b.thread_id
                ),
                thumb: b.thumb_url.clone(),
                sensitive: site.is_some_and(|s| s.nsfw),
                new_replies: b.new_replies(),
            }
        })
        .filter(|r| {
            needle.is_empty()
                || r.title.to_lowercase().contains(&needle)
                || r.place.to_lowercase().contains(&needle)
        })
        .collect();
    match sort {
        BookmarkSort::Added => {}
        BookmarkSort::New => rows.sort_by_key(|r| std::cmp::Reverse(r.new_replies)),
        BookmarkSort::Title => rows.sort_by_key(|r| r.title.to_lowercase()),
    }
    rows
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct JobRow {
    pub key: String,
    pub label: String,
    pub folder: String,
    /// `active`, `failed`, `cancelled` or `done`.
    pub state: &'static str,
    /// "Downloading · 3 of 12 files"
    pub summary: String,
    pub progress: f64,
    pub total: usize,
    pub files: Vec<JobFileRow>,
    /// Files beyond the ones listed.
    pub more: usize,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct JobFileRow {
    pub name: String,
    /// `pending`, `done`, `failed` or `cancelled`.
    pub state: &'static str,
    pub text: String,
}

impl JobRow {
    pub fn new(job: &Job) -> Self {
        let (state, word) = if !job.finished() {
            ("active", "Downloading")
        } else if job.failed() > 0 {
            ("failed", "Finished with errors")
        } else if job.cancelled() > 0 {
            ("cancelled", "Cancelled")
        } else {
            ("done", "Complete")
        };
        let mut summary = format!(
            "{word} · {} of {} {}",
            job.done(),
            job.total(),
            plural(job.total(), "file", "files")
        );
        if job.failed() > 0 {
            summary.push_str(&format!(" · {} failed", job.failed()));
        }
        Self {
            key: job.id.to_string(),
            label: job.label.clone(),
            folder: job.dir.to_string_lossy().into_owned(),
            state,
            summary,
            progress: job.progress(),
            total: job.total(),
            files: job
                .files
                .iter()
                .take(MAX_JOB_FILES)
                .map(|f| {
                    let (state, text) = match &f.status {
                        FileStatus::Pending => ("pending", "Waiting"),
                        FileStatus::Done => ("done", "Saved"),
                        FileStatus::Cancelled => ("cancelled", "Cancelled"),
                        FileStatus::Failed(err) => ("failed", err.as_str()),
                    };
                    JobFileRow {
                        name: f.name.clone(),
                        state,
                        text: text.to_owned(),
                    }
                })
                .collect(),
            more: job.total().saturating_sub(MAX_JOB_FILES),
        }
    }
}

/// "Downloaded 12 files to 4chan-g-1", for when a job ends.
pub fn job_finished_text(job: &Job) -> String {
    let folder = job
        .dir
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    match (job.done(), job.failed()) {
        (_, failed @ 1..) => format!(
            "{failed} {} couldn't be downloaded",
            plural(failed, "file", "files")
        ),
        (0, 0) => "Download cancelled".to_owned(),
        (done, 0) => format!(
            "Downloaded {done} {} to {folder}",
            plural(done, "file", "files")
        ),
    }
}

/// "120 KB", "2.4 MB"; empty for an unknown size.
pub fn format_size(bytes: u64) -> String {
    if bytes == 0 {
        String::new()
    } else if bytes < 1024 * 1024 {
        format!("{} KB", bytes.div_ceil(1024))
    } else {
        format!("{:.1} MB", bytes as f64 / (1024.0 * 1024.0))
    }
}

const RATE_LIMIT_TEXT: &str =
    "The site is limiting how fast files load (HTTP 429). Wait a minute, then try again.";
const GONE_TEXT: &str = "The file is gone (HTTP 404). It may have been deleted.";

/// Why a downloaded file (image or GIF) couldn't be shown.
pub fn fetch_error_text(err: &FetchError) -> String {
    match err {
        FetchError::Status { status: 429, .. } => RATE_LIMIT_TEXT.to_owned(),
        FetchError::Status { status: 404, .. } => GONE_TEXT.to_owned(),
        FetchError::Status { status, .. } => format!("The site answered {status}."),
        other => other.to_string(),
    }
}

/// Why a video stopped (`started`: it had begun playing). `message` is our
/// stream's own reason if it gave up, else the player's error.
pub fn playback_error_text(message: &str, started: bool) -> String {
    let lead = if started {
        "Playback stopped."
    } else {
        "The video couldn't be loaded."
    };
    let lower = message.to_lowercase();
    let reason = if message.contains(RATE_LIMITED) {
        RATE_LIMIT_TEXT.to_owned()
    } else if let Some(i) = lower.find("the server answered ") {
        let code = message[i + "the server answered ".len()..]
            .split(|c: char| !c.is_ascii_digit())
            .next()
            .unwrap_or_default();
        if code == "404" {
            GONE_TEXT.to_owned()
        } else {
            format!("The site answered {code}.")
        }
    } else if lower.contains("couldn't connect") {
        "Couldn't reach the site. Check your connection, then try again.".to_owned()
    } else if lower.contains("download was interrupted") {
        "The site stopped sending the video partway through.".to_owned()
    } else if lower.contains("codec") || lower.contains("not available") {
        "Your system can't decode this video. Check that Qt Multimedia's FFmpeg backend is \
         installed (qt6-multimedia-ffmpeg on Arch)."
            .to_owned()
    } else {
        format!(
            "The player said: {}",
            message.lines().next().unwrap_or(message)
        )
    };
    format!("{lead} {reason}")
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::data::adapters::yotsuba;
    use crate::data::sites::preset;

    fn fixture(name: &str) -> serde_json::Value {
        let path = format!("{}/tests/fixtures/{name}", env!("CARGO_MANIFEST_DIR"));
        serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
    }

    #[test]
    fn thread_rows() {
        let site = preset("4chan").unwrap();
        let thread = yotsuba::parse_thread(&site, "g", &fixture("4chan-thread.json")).unwrap();
        let rows = post_rows(&site, "g", &thread);
        assert_eq!(rows.len(), 3);
        assert!(rows[0].op && !rows[1].op);
        assert_eq!(rows[0].replies, ["105000002", "105000003"]);
        assert_eq!(rows[0].files[0].details, "JPG · 118 KB · 800×600");
        assert_eq!(rows[0].files[0].kind, "image");
        assert!(
            rows[1]
                .html
                .starts_with(r#"<a href="quote:105000001">&gt;&gt;105000001 (OP)</a><br>"#)
        );
        assert_eq!(rows[2].tripcode, "!abc123");
        assert_eq!(
            post_link(&site, "g", &thread.replies[0]),
            "https://boards.4chan.org/g/thread/105000001#p105000002"
        );
    }

    #[test]
    fn catalog_rows() {
        let site = preset("4chan").unwrap();
        let posts = yotsuba::parse_catalog(&site, "g", &fixture("4chan-catalog.json")).unwrap();
        let row = CatalogRow::new(&site, &posts[1], true);
        assert!(row.bookmarked);
        assert_eq!(row.sensitive, posts[1].files[0].spoiler);
        assert_eq!(
            row.stats,
            count_text(
                posts[1].reply_count as usize + 1,
                posts[1].image_count as usize + posts[1].files.len()
            )
        );

        let untitled = Post {
            thread_id: "5".into(),
            ..Default::default()
        };
        assert_eq!(CatalogRow::new(&site, &untitled, false).title, "Thread 5");
    }

    #[test]
    fn booru_stats_show_score_and_rating() {
        let post = Post {
            score: Some(12),
            rating: "s".into(),
            ..Default::default()
        };
        let stats = |id| CatalogRow::new(&preset(id).unwrap(), &post, false).stats;
        assert_eq!(stats("danbooru"), "Score 12 · Sensitive");
        assert_eq!(stats("konachan"), "Score 12 · Safe");
    }

    #[test]
    fn bookmark_search_and_sort() {
        let mark = |id: &str, subject: &str, new: u32| Bookmark {
            site_id: "4chan".into(),
            board_code: "g".into(),
            thread_id: id.into(),
            subject: subject.into(),
            reply_count: 10 + new,
            last_seen_reply_count: 10,
            ..Default::default()
        };
        let marks = [
            mark("1", "Zebra", 0),
            mark("2", "apple", 5),
            mark("3", "", 1),
        ];
        let sites = crate::data::sites::presets();
        let keys = |query, sort| -> Vec<String> {
            bookmark_rows(&marks, &sites, query, sort)
                .into_iter()
                .map(|r| r.thread_id)
                .collect()
        };
        assert_eq!(keys("", BookmarkSort::Added), ["3", "2", "1"]);
        assert_eq!(keys("", BookmarkSort::New), ["2", "3", "1"]);
        assert_eq!(keys("", BookmarkSort::Title), ["2", "3", "1"]);
        assert_eq!(keys("ZEB", BookmarkSort::Added), ["1"]);
        assert_eq!(keys("no.2", BookmarkSort::Added), ["2"]);
    }

    #[test]
    fn playback_reasons() {
        let text = playback_error_text(RATE_LIMITED, false);
        assert!(text.starts_with("The video couldn't be loaded."));
        assert!(text.contains("HTTP 429"));
        assert!(playback_error_text("the server answered 404", true).contains("deleted"));
        assert!(
            playback_error_text("the server answered 503", true)
                .ends_with("The site answered 503.")
        );
        assert!(
            playback_error_text("Internal data stream error.\nmore", true)
                .contains("The player said: Internal data stream error.")
        );
    }

    #[test]
    fn sizes() {
        assert_eq!(format_size(0), "");
        assert_eq!(format_size(120_000), "118 KB");
        assert_eq!(format_size(2_500_000), "2.4 MB");
    }
}
