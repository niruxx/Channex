//! Adapters for tag-based imageboards. A post is shown as a one-post
//! thread so it can use Channex's existing catalog and media viewer.

use std::collections::HashMap;

use serde_json::Value;
use url::Url;

use crate::data::catalog::SortMode;
use crate::data::comment::Comment;
use crate::data::http::FetchError;
use crate::data::model::{Board, BooruApi, BooruTagCategory, Post, PostFile, Site, Thread};

pub fn boards() -> Result<Vec<Board>, FetchError> {
    Ok(vec![Board::new("posts", "Posts")])
}

pub fn catalog_url(site: &Site, _board: &str, tags: &str) -> String {
    page_url(site, tags, 1)
}

pub fn page_size(site: &Site) -> usize {
    if site.booru_api == BooruApi::Philomena {
        50
    } else {
        100
    }
}

pub fn page_url(site: &Site, tags: &str, page: u32) -> String {
    search_url(site, tags, page, SortMode::Bump, None)
}

/// Apply ordering and category constraints before the server paginates.
pub fn search_url(
    site: &Site,
    tags: &str,
    page: u32,
    sort: SortMode,
    category: Option<BooruTagCategory>,
) -> String {
    let mut url = Url::parse(&site.api_origin).expect("valid site origin");
    let mut terms = tags.to_owned();
    if site.booru_api == BooruApi::Danbooru
        && let Some(category) = category
    {
        let count = match category {
            BooruTagCategory::Artist => "arttags",
            BooruTagCategory::Character => "chartags",
            BooruTagCategory::Copyright => "copytags",
            BooruTagCategory::General => "gentags",
            BooruTagCategory::Meta => "metatags",
        };
        terms.push_str(&format!(" {count}:>0"));
    }
    if site.booru_api != BooruApi::Philomena {
        let order = match (site.booru_api, sort) {
            (BooruApi::Dapi, SortMode::Replies) => "sort:score:desc",
            (BooruApi::Dapi, SortMode::Oldest) => "sort:id:asc",
            (BooruApi::Dapi, SortMode::Newest) => "sort:id:desc",
            (_, SortMode::Oldest) => "order:id_asc",
            (_, SortMode::Newest) => "order:id_desc",
            (_, SortMode::Replies) => "order:score",
            _ => "",
        };
        if !order.is_empty() {
            terms = terms
                .split_whitespace()
                .filter(|t| !t.starts_with("order:") && !t.starts_with("sort:"))
                .chain([order])
                .collect::<Vec<_>>()
                .join(" ");
        }
    }
    let tags = terms.trim();
    let limit = page_size(site).to_string();
    if site.booru_api == BooruApi::Philomena {
        url.set_path("/api/v1/json/search/images");
        url.query_pairs_mut()
            .append_pair("q", if tags.is_empty() { "*" } else { tags })
            .append_pair("per_page", &limit);
        if matches!(
            sort,
            SortMode::Replies | SortMode::Newest | SortMode::Oldest
        ) {
            url.query_pairs_mut()
                .append_pair(
                    "sf",
                    if sort == SortMode::Replies {
                        "score"
                    } else {
                        "created_at"
                    },
                )
                .append_pair(
                    "sd",
                    if sort == SortMode::Oldest {
                        "asc"
                    } else {
                        "desc"
                    },
                );
        }
    } else if site.booru_api == BooruApi::Dapi {
        url.set_path("/index.php");
        url.query_pairs_mut()
            .append_pair("page", "dapi")
            .append_pair("s", "post")
            .append_pair("q", "index")
            .append_pair("json", "1")
            .append_pair("limit", &limit)
            .append_pair("tags", tags);
        append_dapi_auth(&mut url, site);
    } else if site.booru_api == BooruApi::Moebooru {
        url.set_path("/post.json");
        url.query_pairs_mut()
            .append_pair("limit", &limit)
            .append_pair("tags", tags);
    } else {
        url.set_path("/posts.json");
        url.query_pairs_mut()
            .append_pair("limit", &limit)
            .append_pair("tags", tags);
    }
    if page > 1 {
        if site.booru_api == BooruApi::Dapi {
            url.query_pairs_mut()
                .append_pair("pid", &(page - 1).to_string());
        } else {
            url.query_pairs_mut().append_pair("page", &page.to_string());
        }
    }
    url.to_string()
}

pub fn post_url(site: &Site, id: &str) -> String {
    if site.booru_api == BooruApi::Philomena {
        return format!(
            "{}/api/v1/json/images/{id}",
            site.api_origin.trim_end_matches('/')
        );
    }
    if site.booru_api == BooruApi::Dapi {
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
    } else if site.booru_api == BooruApi::Moebooru {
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
    if site.booru_api == BooruApi::Philomena {
        return format!("{origin}/images/{id}");
    }
    if site.booru_api == BooruApi::Dapi {
        format!("{origin}/index.php?page=post&s=view&id={id}")
    } else if site.booru_api == BooruApi::Moebooru {
        format!("{origin}/post/show/{id}")
    } else {
        format!("{origin}/posts/{id}")
    }
}

pub fn parse_catalog(site: &Site, value: &Value) -> Result<Vec<Post>, FetchError> {
    let posts = value
        .as_array()
        .or_else(|| value.get("post").and_then(Value::as_array))
        .or_else(|| value.get("posts").and_then(Value::as_array))
        .or_else(|| value.get("images").and_then(Value::as_array))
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
        .or_else(|| value.get("image"))
        .or_else(|| value.get("post").filter(|v| v.is_object()))
        .or(Some(value))
        .filter(|v| v.get("id").is_some())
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
    let philomena = site.booru_api == BooruApi::Philomena;
    let e621 = site.booru_api == BooruApi::E621;
    let modern = e621 && raw["files"].is_object();
    let strings = |v: &Value| {
        v.as_array()
            .into_iter()
            .flatten()
            .filter_map(Value::as_str)
            .map(str::to_owned)
            .collect::<Vec<_>>()
    };
    let image_tags = strings(&raw["tags"]);
    let tags = if philomena {
        image_tags.join(", ")
    } else if modern {
        image_tags.join(" ")
    } else if e621 {
        raw["tags"]
            .as_object()
            .into_iter()
            .flat_map(|groups| groups.values())
            .flat_map(strings)
            .collect::<Vec<_>>()
            .join(" ")
    } else {
        field(raw, &["tag_string", "tags"]).to_owned()
    };
    let (url, preview) = if philomena {
        (
            field(&raw["representations"], &["full", "large"]),
            field(&raw["representations"], &["thumb", "small", "medium"]),
        )
    } else if modern {
        (
            field(&raw["files"]["original"], &["url"]),
            field(&raw["files"]["preview"], &["jpg", "webp", "url"]),
        )
    } else if e621 {
        (
            field(&raw["file"], &["url"]),
            field(&raw["preview"], &["url"]),
        )
    } else {
        (
            field(raw, &["file_url", "large_file_url", "sample_file_url"]),
            field(raw, &["preview_file_url", "preview_url", "sample_url"]),
        )
    };
    let file = if modern {
        &raw["files"]["meta"]
    } else if e621 {
        &raw["file"]
    } else {
        raw
    };
    let ext = file
        .get("file_ext")
        .or_else(|| file.get("format"))
        .or_else(|| file.get("ext"))
        .and_then(Value::as_str)
        .map(|e| format!(".{e}"))
        .unwrap_or_else(|| {
            url.rsplit('.')
                .next()
                .filter(|e| e.len() < 8)
                .map(|e| format!(".{e}"))
                .unwrap_or_default()
        });
    let dimensions = if modern {
        &raw["files"]["original"]
    } else {
        file
    };
    let width = number_u32(dimensions, &["image_width", "width"]);
    let height = number_u32(dimensions, &["image_height", "height"]);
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
            size: number(file, &["file_size", "size"]).max(0) as u64,
            is_video: [".webm", ".mp4", ".mov"].contains(&ext.to_ascii_lowercase().as_str()),
            spoiler: false,
        });
    }
    let created = field(raw, &["created_at"]);
    let timestamp = raw
        .get("created_at")
        .and_then(Value::as_i64)
        .map(|n| {
            if n.unsigned_abs() < 100_000_000_000 {
                n * 1000
            } else {
                n
            }
        })
        .unwrap_or_else(|| parse_time(created));
    let rating = if philomena {
        image_tags
            .iter()
            .map(String::as_str)
            .find(|t| {
                matches!(
                    *t,
                    "safe"
                        | "suggestive"
                        | "questionable"
                        | "explicit"
                        | "semi-grimdark"
                        | "grimdark"
                        | "grotesque"
                )
            })
            .unwrap_or("")
    } else {
        field(raw, &["rating"])
    };
    let mut tag_categories = HashMap::new();
    for (category, key) in [
        (BooruTagCategory::Artist, "tag_string_artist"),
        (BooruTagCategory::Character, "tag_string_character"),
        (BooruTagCategory::Copyright, "tag_string_copyright"),
        (BooruTagCategory::General, "tag_string_general"),
        (BooruTagCategory::Meta, "tag_string_meta"),
    ] {
        if e621 {
            let group = strings(&raw["tags"][key.trim_start_matches("tag_string_")]);
            if !group.is_empty() {
                tag_categories.insert(category, group);
            }
            continue;
        }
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
    let score = if modern {
        number(&raw["stats"]["score"], &["total"])
    } else if e621 {
        number(&raw["score"], &["total"])
    } else {
        number(raw, &["score"])
    };
    Post {
        id: id.clone(),
        thread_id: id.clone(),
        is_op: true,
        name: field(raw, &["author", "owner", "uploader", "uploader_name"]).into(),
        subject: if tags.is_empty() {
            format!("Post {id}")
        } else {
            tags
        },
        rating: rating.into(),
        tag_categories,
        timestamp,
        comment: Comment::from_plain_text(&comment),
        files,
        score: Some(score),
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
    if let Ok(t) =
        time::OffsetDateTime::parse(value, &time::format_description::well_known::Rfc3339)
    {
        return (t.unix_timestamp_nanos() / 1_000_000) as i64;
    }
    // Fall back to older booru timestamps. A zero timestamp is still usable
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
    fn server_sort_and_category_are_sent_on_later_pages() {
        for (id, expected) in [
            ("e621", "order:score"),
            ("e926", "order:score"),
            ("danbooru", "arttags:>0 order:score"),
            ("safebooru-donmai", "arttags:>0 order:score"),
        ] {
            let site = preset(id).unwrap();
            let url = Url::parse(&search_url(
                &site,
                "sky order:id_asc",
                2,
                SortMode::Replies,
                Some(BooruTagCategory::Artist),
            ))
            .unwrap();
            let params = url.query_pairs().collect::<HashMap<_, _>>();
            assert_eq!(params["tags"], format!("sky {expected}"));
            assert_eq!(params["page"], "2");
        }
        let site = preset("derpibooru").unwrap();
        let url = search_url(&site, "blue sky", 3, SortMode::Oldest, None);
        assert!(url.contains("sf=created_at&sd=asc&page=3"));
    }

    #[test]
    fn page_urls_preserve_search_and_use_the_right_index() {
        for id in ["derpibooru", "danbooru", "safebooru-donmai", "e621", "e926"] {
            let site = preset(id).unwrap();
            let url = Url::parse(&page_url(&site, "blue sky", 2)).unwrap();
            let params = url.query_pairs().collect::<HashMap<_, _>>();
            assert_eq!(params["page"], "2");
            assert_eq!(
                params[if id == "derpibooru" { "q" } else { "tags" }],
                "blue sky"
            );
        }
        assert!(page_url(&preset("gelbooru").unwrap(), "", 2).contains("pid=1"));
    }

    #[test]
    fn signed_scores_and_timestamp_offsets() {
        let site = preset("danbooru").unwrap();
        let posts = parse_catalog(
            &site,
            &json!([
                {"id":1,"score":-10,"created_at":"2026-12-31T15:17:13.242-05:00"},
                {"id":2,"score":-1,"created_at":"2026-12-31T20:17:13.242Z"}
            ]),
        )
        .unwrap();
        assert_eq!(posts[0].timestamp, posts[1].timestamp);
        assert_eq!(posts[0].timestamp % 1000, 242);
        assert_eq!(posts[0].score, Some(-10));
        use crate::data::catalog::{SortMode, filter_and_sort};
        assert_eq!(filter_and_sort(&posts, "", SortMode::Replies), [1, 0]);
    }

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

#[cfg(test)]
mod nested_api_tests {
    use super::*;
    use crate::data::sites::preset;
    use serde_json::json;

    #[test]
    fn philomena_images_keep_multiword_tags_and_media() {
        let site = preset("derpibooru").unwrap();
        let image = json!({"id":15,"tags":["blue sky","safe"],"width":800,"height":600,"format":"png","score":32,
            "representations":{"full":"//cdn.example/15.png","thumb":"/thumb.png"}});
        let posts = parse_catalog(&site, &json!({"images":[image]})).unwrap();
        let op = parse_thread(&site, &json!({"image":image})).unwrap().op;
        assert_eq!(posts[0].id, op.id);
        assert_eq!(op.subject, "blue sky, safe");
        assert_eq!(op.rating, "safe");
        assert_eq!(op.files[0].url, "https://cdn.example/15.png");
        assert_eq!(op.files[0].thumb_url, "https://derpibooru.org/thumb.png");
        assert!(catalog_url(&site, "posts", "blue sky, safe").contains("q=blue+sky%2C+safe"));
        assert!(post_url(&site, "15").ends_with("/api/v1/json/images/15"));
    }

    #[test]
    fn e621_flat_tags_and_file_variants() {
        let site = preset("e621").unwrap();
        let post = json!({"id":8,"tags":["a","b"],"stats":{"score":{"total":15}},
            "files":{"meta":{"ext":"png","size":555},"original":{"width":321,"url":"/pic.png"},"preview":{"jpg":"/thumb.jpg"}}});
        let op = parse_thread(&site, &post).unwrap().op;
        assert_eq!(op.subject, "a b");
        assert_eq!(op.score, Some(15));
        assert_eq!(op.files[0].width, 321);
        assert_eq!(op.files[0].thumb_url, "https://e621.net/thumb.jpg");
    }

    #[test]
    fn e621_nested_posts_keep_tags_score_and_video() {
        let site = preset("e926").unwrap();
        let post = json!({"id":7,"tags":{"artist":["someone"],"general":["sky"]},"score":{"total":12},
           "file":{"url":"https://cdn.example/video.webm","ext":"webm","width":600,"size":100},
           "preview":{"url":"/preview.jpg"}});
        let posts = parse_catalog(&site, &json!({"posts":[post]})).unwrap();
        let op = parse_thread(&site, &json!({"post":post})).unwrap().op;
        assert_eq!(posts[0].id, op.id);
        assert_eq!(op.tag_categories[&BooruTagCategory::Artist], ["someone"]);
        assert_eq!(op.score, Some(12));
        assert!(op.files[0].is_video);
        assert_eq!(op.files[0].width, 600);
        assert_eq!(op.files[0].size, 100);
    }
}
