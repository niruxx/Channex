//! Adapters for tag-based imageboards. A post is shown as a one-post
//! thread so it can use Channex's existing catalog and media viewer.

use std::collections::HashMap;

use serde_json::Value;
use url::Url;

use crate::data::comment::Comment;
use crate::data::http::FetchError;
use crate::data::model::{Board, BooruTagCategory, Post, PostFile, Site, Thread};

pub fn boards() -> Result<Vec<Board>, FetchError> {
    Ok(vec![Board::new("posts", "Posts")])
}

fn is_dapi(site: &Site) -> bool {
    matches!(site.id.as_str(), "gelbooru" | "safebooru")
}

fn is_moebooru(site: &Site) -> bool {
    matches!(site.id.as_str(), "yandere" | "konachan")
}

pub fn catalog_url(site: &Site, _board: &str, tags: &str) -> String {
    let mut url = Url::parse(&site.api_origin).expect("preset API origin is a URL");
    if is_dapi(site) {
        url.set_path("/index.php");
        url.query_pairs_mut()
            .append_pair("page", "dapi")
            .append_pair("s", "post")
            .append_pair("q", "index")
            .append_pair("json", "1")
            .append_pair("limit", "100")
            .append_pair("tags", tags);
        append_dapi_auth(&mut url, site);
    } else if is_moebooru(site) {
        url.set_path("/post.json");
        url.query_pairs_mut()
            .append_pair("limit", "100")
            .append_pair("tags", tags);
    } else {
        url.set_path("/posts.json");
        url.query_pairs_mut()
            .append_pair("limit", "100")
            .append_pair("tags", tags);
    }
    url.to_string()
}

pub fn post_url(site: &Site, id: &str) -> String {
    if is_dapi(site) {
        let mut url = Url::parse(&site.api_origin).expect("preset API origin is a URL");
        url.set_path("/index.php");
        url.query_pairs_mut()
            .append_pair("page", "dapi")
            .append_pair("s", "post")
            .append_pair("q", "index")
            .append_pair("json", "1")
            .append_pair("id", id);
        append_dapi_auth(&mut url, site);
        url.to_string()
    } else if is_moebooru(site) {
        let mut url = Url::parse(&site.api_origin).expect("preset API origin is a URL");
        url.set_path("/post.json");
        url.query_pairs_mut()
            .append_pair("tags", &format!("id:{id}"))
            .append_pair("limit", "1");
        url.to_string()
    } else {
        format!("{}/posts/{id}.json", site.api_origin.trim_end_matches('/'))
    }
}

fn append_dapi_auth(url: &mut Url, site: &Site) {
    if !site.api_user_id.is_empty() && !site.api_key.is_empty() {
        url.query_pairs_mut()
            .append_pair("user_id", &site.api_user_id)
            .append_pair("api_key", &site.api_key);
    }
}

pub fn thread_web_url(site: &Site, id: &str) -> String {
    let origin = site.site_origin.trim_end_matches('/');
    if is_dapi(site) {
        format!("{origin}/index.php?page=post&s=view&id={id}")
    } else if is_moebooru(site) {
        format!("{origin}/post/show/{id}")
    } else {
        format!("{origin}/posts/{id}")
    }
}

pub fn parse_catalog(site: &Site, value: &Value) -> Result<Vec<Post>, FetchError> {
    let posts = value
        .as_array()
        .or_else(|| value.get("post").and_then(Value::as_array))
        .ok_or_else(|| FetchError::Parse("the booru response has no post list".into()))?;
    Ok(posts.iter().map(|raw| parse_post(site, raw)).collect())
}

pub fn parse_thread(site: &Site, value: &Value) -> Result<Thread, FetchError> {
    let raw = value
        .as_array()
        .and_then(|posts| posts.first())
        .or_else(|| {
            value
                .get("post")
                .and_then(Value::as_array)
                .and_then(|p| p.first())
        })
        .or_else(|| value.as_object().map(|_| value))
        .ok_or_else(|| FetchError::Parse("the booru response has no post".into()))?;
    Ok(Thread {
        op: parse_post(site, raw),
        replies: Vec::new(),
    })
}

fn field<'a>(value: &'a Value, keys: &[&str]) -> &'a str {
    keys.iter()
        .find_map(|key| value.get(*key).and_then(Value::as_str))
        .unwrap_or("")
}

fn parse_post(site: &Site, raw: &Value) -> Post {
    let id = raw
        .get("id")
        .map(|v| {
            v.as_str()
                .map(str::to_owned)
                .unwrap_or_else(|| v.to_string())
        })
        .unwrap_or_default();
    let tags = field(raw, &["tag_string", "tags"]);
    let url = field(raw, &["file_url", "large_file_url", "sample_file_url"]);
    let preview = field(raw, &["preview_file_url", "preview_url", "sample_url"]);
    let ext = raw
        .get("file_ext")
        .and_then(Value::as_str)
        .map(|e| format!(".{e}"))
        .unwrap_or_else(|| {
            url.rsplit('.')
                .next()
                .filter(|e| e.len() < 8)
                .map(|e| format!(".{e}"))
                .unwrap_or_default()
        });
    let width = number_u32(raw, &["image_width", "width"]);
    let height = number_u32(raw, &["image_height", "height"]);
    let mut files = Vec::new();
    if !url.is_empty() {
        files.push(PostFile {
            url: absolute(&site.media_origin, url),
            thumb_url: absolute(
                &site.media_origin,
                if preview.is_empty() { url } else { preview },
            ),
            name: format!("{id}{ext}"),
            ext: ext.clone(),
            width,
            height,
            thumb_width: number_u32(raw, &["preview_width"]),
            thumb_height: number_u32(raw, &["preview_height"]),
            size: number(raw, &["file_size"]).max(0) as u64,
            is_video: [".webm", ".mp4", ".mov"].contains(&ext.to_ascii_lowercase().as_str()),
            spoiler: false,
        });
    }
    let created = field(raw, &["created_at"]);
    let timestamp = raw
        .get("created_at")
        .and_then(Value::as_i64)
        .unwrap_or_else(|| parse_time(created));
    let rating = field(raw, &["rating"]);
    let mut tag_categories = HashMap::new();
    for (category, key) in [
        (BooruTagCategory::Artist, "tag_string_artist"),
        (BooruTagCategory::Character, "tag_string_character"),
        (BooruTagCategory::Copyright, "tag_string_copyright"),
        (BooruTagCategory::General, "tag_string_general"),
        (BooruTagCategory::Meta, "tag_string_meta"),
    ] {
        let grouped = field(raw, &[key]);
        if !grouped.is_empty() {
            tag_categories.insert(
                category,
                grouped.split_whitespace().map(str::to_owned).collect(),
            );
        }
    }
    let mut comment = if tags.is_empty() {
        String::new()
    } else {
        format!("Tags: {tags}")
    };
    if !rating.is_empty() {
        comment.push_str(&format!("\nRating: {rating}"));
    }
    let score = number(raw, &["score"]);
    Post {
        id: id.clone(),
        thread_id: id.clone(),
        is_op: true,
        name: field(raw, &["author", "owner"]).into(),
        subject: if tags.is_empty() {
            format!("Post {id}")
        } else {
            tags.into()
        },
        rating: rating.into(),
        tag_categories,
        timestamp,
        comment: Comment::from_plain_text(&comment),
        files,
        reply_count: score.max(0) as u32,
        image_count: 1,
        ..Default::default()
    }
}

fn absolute(origin: &str, path: &str) -> String {
    if path.starts_with("//") {
        return format!("https:{path}");
    }
    if path.starts_with("http://") || path.starts_with("https://") {
        path.into()
    } else {
        format!(
            "{}{}",
            origin.trim_end_matches('/'),
            if path.starts_with('/') {
                path.to_owned()
            } else {
                format!("/{path}")
            }
        )
    }
}

fn number(value: &Value, keys: &[&str]) -> i64 {
    keys.iter()
        .find_map(|k| {
            value
                .get(*k)
                .and_then(|v| v.as_i64().or_else(|| v.as_str()?.parse().ok()))
        })
        .unwrap_or(0)
}

fn number_u32(value: &Value, keys: &[&str]) -> u32 {
    number(value, keys).clamp(0, u32::MAX as i64) as u32
}

fn parse_time(value: &str) -> i64 {
    // RFC3339 or common booru timestamps; a zero timestamp is still usable
    // when a server omits a parseable value.
    let digits: String = value
        .chars()
        .filter(char::is_ascii_digit)
        .take(14)
        .collect();
    if digits.len() < 14 {
        return 0;
    }
    let year: i64 = digits[0..4].parse().unwrap_or(1970);
    let month: i64 = digits[4..6].parse().unwrap_or(1);
    let day: i64 = digits[6..8].parse().unwrap_or(1);
    let hour: i64 = digits[8..10].parse().unwrap_or(0);
    let minute: i64 = digits[10..12].parse().unwrap_or(0);
    let second: i64 = digits[12..14].parse().unwrap_or(0);
    let y = year - i64::from(month <= 2);
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let mp = month + if month > 2 { -3 } else { 9 };
    let doy = (153 * mp + 2) / 5 + day - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    (((era * 146097 + doe - 719468) * 24 + hour) * 60 + minute) * 60_000 + second * 1000
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::data::sites::preset;
    use serde_json::json;

    #[test]
    fn danbooru_posts_keep_rating_and_tag_types() {
        let site = preset("danbooru").unwrap();
        let posts = parse_catalog(
            &site,
            &json!([{
                "id": 42,
                "rating": "q",
                "tag_string": "artist_tag character_tag general_tag",
                "tag_string_artist": "artist_tag",
                "tag_string_character": "character_tag",
                "tag_string_copyright": "copyright_tag",
                "tag_string_general": "general_tag",
                "tag_string_meta": "meta_tag"
            }]),
        )
        .unwrap();

        assert_eq!(posts[0].rating, "q");
        assert_eq!(
            posts[0].tag_categories[&BooruTagCategory::Artist],
            ["artist_tag"]
        );
        assert_eq!(
            posts[0].tag_categories[&BooruTagCategory::Character],
            ["character_tag"]
        );
        assert_eq!(
            posts[0].tag_categories[&BooruTagCategory::Copyright],
            ["copyright_tag"]
        );
        assert_eq!(
            posts[0].tag_categories[&BooruTagCategory::General],
            ["general_tag"]
        );
        assert_eq!(
            posts[0].tag_categories[&BooruTagCategory::Meta],
            ["meta_tag"]
        );
    }

    #[test]
    fn moebooru_single_item_array_is_a_thread() {
        let site = preset("yandere").unwrap();
        let thread =
            parse_thread(&site, &json!([{"id": 7, "tags": "tag", "rating": "s"}])).unwrap();
        assert_eq!(thread.op.id, "7");
        assert_eq!(thread.op.rating, "s");
    }

    #[test]
    fn rating_filters_use_each_site_api_query() {
        let danbooru = preset("danbooru").unwrap();
        let konachan = preset("konachan").unwrap();
        assert!(catalog_url(&danbooru, "posts", "rating:g").contains("tags=rating%3Ag"));
        assert!(catalog_url(&konachan, "posts", "rating:s").contains("tags=rating%3As"));
        assert!(catalog_url(&konachan, "posts", "landscape").contains("/post.json?"));
        assert!(catalog_url(&danbooru, "posts", "landscape").contains("/posts.json?"));
    }

    #[test]
    fn gelbooru_credentials_are_added_to_dapi_requests() {
        let mut gelbooru = preset("gelbooru").unwrap();
        gelbooru.api_user_id = "123".into();
        gelbooru.api_key = "secret".into();
        let url = catalog_url(&gelbooru, "posts", "landscape");
        assert!(url.contains("user_id=123"));
        assert!(url.contains("api_key=secret"));
    }
}
