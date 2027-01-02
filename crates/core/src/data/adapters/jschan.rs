//! jsChan serves a flat catalog and an opening post with nested replies.
use super::json::{bool_of, str_of, u32_of, u64_of};
use super::lynxchan::parse_iso8601_ms;
use crate::data::{
    comment::Comment,
    html::decode_text,
    http::FetchError,
    model::{Post, PostFile, Site, Thread},
};
use serde_json::Value;

fn file(site: &Site, f: &Value) -> Option<PostFile> {
    let filename = str_of(f, "filename");
    if filename.is_empty() {
        return None;
    }
    let url = format!("{}/file/{filename}", site.media_origin);
    let hash = str_of(f, "hash");
    let thumb = str_of(f, "thumbextension");
    let g = &f["geometry"];
    Some(PostFile {
        thumb_url: if !hash.is_empty() && !thumb.is_empty() {
            format!("{}/file/thumb/{hash}{thumb}", site.media_origin)
        } else {
            url.clone()
        },
        url,
        name: decode_text(&str_of(f, "originalFilename")),
        ext: str_of(f, "extension"),
        size: u64_of(f, "size"),
        width: u32_of(g, "width"),
        height: u32_of(g, "height"),
        thumb_width: u32_of(g, "thumbwidth"),
        thumb_height: u32_of(g, "thumbheight"),
        is_video: str_of(f, "mimetype").starts_with("video/"),
        spoiler: bool_of(f, "spoiler"),
    })
}

fn post(site: &Site, p: &Value, parent: Option<&str>) -> Result<Post, FetchError> {
    let id = str_of(p, "postId");
    if id.is_empty() {
        return Err(FetchError::Parse("Missing jsChan post number".into()));
    }
    Ok(Post {
        thread_id: parent.unwrap_or(&id).to_owned(),
        id,
        is_op: parent.is_none(),
        subject: decode_text(&str_of(p, "subject")),
        name: decode_text(&str_of(p, "name")),
        timestamp: parse_iso8601_ms(&str_of(p, "date")).unwrap_or_default(),
        comment: Comment::from_html(&str_of(p, "message").replace('\n', "<br>")),
        files: p["files"]
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(|f| file(site, f))
            .collect(),
        reply_count: u32_of(p, "replyposts"),
        image_count: u32_of(p, "replyfiles"),
        sticky: bool_of(p, "sticky") || u32_of(p, "sticky") > 0,
        closed: bool_of(p, "locked"),
        ..Default::default()
    })
}

pub fn parse_catalog(site: &Site, v: &Value) -> Result<Vec<Post>, FetchError> {
    v.as_array()
        .ok_or_else(|| FetchError::Parse("Expected a jsChan catalog".into()))?
        .iter()
        .map(|p| post(site, p, None))
        .collect()
}

pub fn parse_thread(site: &Site, v: &Value) -> Result<Thread, FetchError> {
    let op = post(site, v, None)?;
    let replies = v["replies"]
        .as_array()
        .into_iter()
        .flatten()
        .map(|p| post(site, p, Some(&op.id)))
        .collect::<Result<_, _>>()?;
    Ok(Thread { op, replies })
}

#[test]
fn nested_replies_and_files() {
    let site = Site {
        media_origin: "https://example.org".into(),
        ..Default::default()
    };
    let v = serde_json::json!({"postId":12,"replyposts":1,"files":[{"filename":"abc.png","hash":"abc","thumbextension":".jpg"}],"replies":[{"postId":14,"message":"hello"}]});
    let thread = parse_thread(&site, &v).unwrap();
    assert_eq!(thread.replies[0].thread_id, "12");
    assert_eq!(
        thread.op.files[0].thumb_url,
        "https://example.org/file/thumb/abc.jpg"
    );
    assert_eq!(
        parse_catalog(&site, &serde_json::json!([v])).unwrap()[0].reply_count,
        1
    );
}
