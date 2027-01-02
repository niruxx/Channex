//! Makaba (2ch): catalog entries are OPs; thread JSON wraps a posts array.
use super::json::{bool_of, i64_of, str_of, u32_of, u64_of};
use crate::data::{
    comment::Comment,
    html::decode_text,
    http::FetchError,
    model::{Post, PostFile, Site, Thread},
};
use serde_json::Value;

fn post(site: &Site, p: &Value, parent: Option<&str>) -> Result<Post, FetchError> {
    let id = str_of(p, "num");
    if id.is_empty() {
        return Err(FetchError::Parse("Missing Makaba post number".into()));
    }
    let files = p["files"]
        .as_array()
        .into_iter()
        .flatten()
        .filter_map(|f| {
            let path = f["path"].as_str()?;
            let ext = format!(".{}", path.rsplit('.').next()?);
            let thumb = f["thumbnail"].as_str().unwrap_or(path);
            Some(PostFile {
                url: format!("{}{path}", site.media_origin),
                thumb_url: format!("{}{thumb}", site.media_origin),
                name: decode_text(&str_of(f, "displayname")),
                is_video: matches!(ext.as_str(), ".webm" | ".mp4" | ".mov"),
                ext,
                width: u32_of(f, "width"),
                height: u32_of(f, "height"),
                thumb_width: u32_of(f, "tn_width"),
                thumb_height: u32_of(f, "tn_height"),
                size: u64_of(f, "size").saturating_mul(1024),
                spoiler: bool_of(f, "spoiler"),
            })
        })
        .collect();
    Ok(Post {
        thread_id: parent.unwrap_or(&id).to_owned(),
        id,
        is_op: parent.is_none(),
        files,
        subject: decode_text(&str_of(p, "subject")),
        name: decode_text(&str_of(p, "name")),
        timestamp: i64_of(p, "timestamp").saturating_mul(1000),
        comment: Comment::from_html(&str_of(p, "comment")),
        reply_count: u32_of(p, "posts_count"),
        image_count: u32_of(p, "files_count"),
        sticky: bool_of(p, "sticky"),
        closed: bool_of(p, "closed"),
        ..Default::default()
    })
}

pub fn parse_catalog(site: &Site, v: &Value) -> Result<Vec<Post>, FetchError> {
    v["threads"]
        .as_array()
        .ok_or_else(|| FetchError::Parse("Expected a Makaba catalog".into()))?
        .iter()
        .map(|p| post(site, p, None))
        .collect()
}

pub fn parse_thread(site: &Site, v: &Value) -> Result<Thread, FetchError> {
    let (first, rest) = v["threads"][0]["posts"]
        .as_array()
        .and_then(|ps| ps.split_first())
        .ok_or_else(|| FetchError::Parse("Missing Makaba posts".into()))?;
    let op = post(site, first, None)?;
    let replies = rest
        .iter()
        .map(|p| post(site, p, Some(&op.id)))
        .collect::<Result<_, _>>()?;
    Ok(Thread { op, replies })
}
