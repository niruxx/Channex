//! Recognize a site's API from a board index or a one-post search.
use serde_json::Value;
use std::time::Duration;
use url::Url;

use super::{lynxchan, yotsuba};
use crate::data::http::HttpClient;
use crate::data::sites::{normalize_origin, presets};

pub struct Detection {
    pub engine: &'static str,
    pub name: String,
    pub preset: Option<String>,
}

pub async fn detect(client: &HttpClient, input: &str) -> Result<Detection, &'static str> {
    let invalid = "Enter the site's base address, starting with https:// or http://";
    let origin = normalize_origin(input).ok_or(invalid)?;
    let url = Url::parse(&origin).map_err(|_| invalid)?;
    if url.query().is_some()
        || url.fragment().is_some()
        || !url.username().is_empty()
        || url.password().is_some()
        || url.path() != "/"
    {
        return Err(invalid);
    }
    if let Some(site) = presets()
        .into_iter()
        .find(|s| s.site_origin == origin || s.api_origin == origin)
    {
        return Ok(Detection {
            engine: "preset",
            name: site.name,
            preset: Some(site.id),
        });
    }
    let engine = tokio::time::timeout(Duration::from_secs(12), probe(client, &origin))
        .await
        .ok()
        .flatten()
        .ok_or(
            "Couldn't identify a supported API. Check the address or choose an engine manually.",
        )?;
    Ok(Detection {
        engine,
        name: url.host_str().unwrap_or_default().to_owned(),
        preset: None,
    })
}

async fn probe(client: &HttpClient, origin: &str) -> Option<&'static str> {
    for (path, family) in [
        ("/boards.json", "boards"),
        ("/boards.js?json=1", "lynxchan"),
        ("/index.json", "lynxchan"),
        ("/posts.json?limit=1", "danbooru"),
        ("/api/v1/json/search/images?q=*&per_page=1", "philomena"),
        ("/post.json?limit=1", "moebooru"),
        ("/index.php?page=dapi&s=post&q=index&json=1&limit=1", "dapi"),
    ] {
        let result = tokio::time::timeout(
            Duration::from_secs(3),
            client.get_json(&format!("{origin}{path}")),
        )
        .await;
        if let Ok(Ok(value)) = result
            && let Some(engine) = classify(family, &value)
        {
            return Some(engine);
        }
    }
    None
}

fn classify(family: &'static str, v: &Value) -> Option<&'static str> {
    match family {
        "boards" => {
            if v.get("data").is_some()
                || v.get("boards")
                    .unwrap_or(v)
                    .as_array()
                    .is_some_and(|list| list.iter().any(|b| b.get("boardUri").is_some()))
            {
                return (!lynxchan::parse_boards(v).ok()?.is_empty()).then_some("lynxchan");
            }
            (!yotsuba::parse_boards(v).ok()?.is_empty()).then_some("yotsuba")
        }
        "lynxchan" if !lynxchan::parse_boards(v).ok()?.is_empty() => Some("lynxchan"),
        "philomena"
            if v["images"].is_array()
                && (v["total"].is_number() || v["images"][0]["representations"].is_object()) =>
        {
            Some(family)
        }
        "danbooru" if v[0]["files"].is_object() && v[0]["tags"].is_array() => Some("e621"),
        "danbooru" if v["posts"][0]["file"].is_object() && v["posts"][0]["tags"].is_object() => {
            Some("e621")
        }
        "danbooru" | "moebooru" | "dapi" => {
            let first = &v.get("post").unwrap_or(v)[0];
            (first.get("id").is_some()
                && (first["tags"].is_string() || first["tag_string"].is_string()))
            .then_some(family)
        }
        _ => None,
    }
}
