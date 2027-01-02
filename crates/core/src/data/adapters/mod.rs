//! Per-engine API access. Each engine module has pure `*_url` builders
//! and `parse_*` functions (tested against fixtures in
//! `tests/fixtures/`), and this module dispatches on [`Site::schema`].

pub mod booru;
pub mod detect;
pub mod jschan;
mod json;
pub mod lynxchan;
pub mod makaba;
pub mod yotsuba;

use super::http::{FetchError, HttpClient};
use super::model::{Board, Post, Schema, Site, Thread};
use super::sites::retired_board;

/// The site's live board list (unmerged - see
/// [`crate::data::sites::merge_default_boards`]).
pub async fn fetch_boards(client: &HttpClient, site: &Site) -> Result<Vec<Board>, FetchError> {
    match site.schema {
        Schema::Makaba | Schema::Jschan => Ok(site.default_boards.clone()),
        Schema::Yotsuba => {
            if site.id.starts_with("allchans-")
                || matches!(site.id.as_str(), "sushichan" | "wizchan")
            {
                return Ok(site.default_boards.clone());
            }
            let value = client.get_json(&yotsuba::boards_url(site)).await?;
            let mut boards = yotsuba::parse_boards(&value)?;
            boards.retain(|board| !retired_board(site, &board.code));
            Ok(boards)
        }
        Schema::Lynxchan => {
            // LynxChan installs differ in which board index they expose.
            let mut last_err = FetchError::Parse("no board list found".into());
            for url in lynxchan::board_list_urls(site) {
                match client
                    .get_json(&url)
                    .await
                    .and_then(|v| lynxchan::parse_boards(&v))
                {
                    Ok(boards) if !boards.is_empty() => return Ok(boards),
                    Ok(_) => {}
                    Err(err) => last_err = err,
                }
            }
            Err(last_err)
        }
        Schema::Booru => booru::boards(),
    }
}

/// A board's catalog, in the order the site sends it (bump order).
pub async fn fetch_catalog(
    client: &HttpClient,
    site: &Site,
    board: &str,
) -> Result<Vec<Post>, FetchError> {
    fetch_catalog_with_query(client, site, board, "").await
}

pub async fn fetch_catalog_with_query(
    client: &HttpClient,
    site: &Site,
    board: &str,
    query: &str,
) -> Result<Vec<Post>, FetchError> {
    fetch_catalog_page(client, site, board, query, 1).await
}

pub async fn fetch_catalog_page(
    client: &HttpClient,
    site: &Site,
    board: &str,
    query: &str,
    page: u32,
) -> Result<Vec<Post>, FetchError> {
    if retired_board(site, board) {
        return Err(FetchError::RetiredBoard(board.to_owned()));
    }
    match site.schema {
        Schema::Makaba => {
            let v = client.get_json(&yotsuba::catalog_url(site, board)).await?;
            makaba::parse_catalog(site, &v)
        }
        Schema::Jschan => {
            let v = client.get_json(&yotsuba::catalog_url(site, board)).await?;
            jschan::parse_catalog(site, &v)
        }
        Schema::Yotsuba => {
            let value = client.get_json(&yotsuba::catalog_url(site, board)).await?;
            yotsuba::parse_catalog(site, board, &value)
        }
        Schema::Lynxchan => {
            let value = client.get_json(&lynxchan::catalog_url(site, board)).await?;
            lynxchan::parse_catalog(site, &value)
        }
        Schema::Booru => {
            let value = client.get_json(&booru::page_url(site, query, page)).await?;
            booru::parse_catalog(site, &value)
        }
    }
}

pub async fn fetch_thread(
    client: &HttpClient,
    site: &Site,
    board: &str,
    thread_id: &str,
) -> Result<Thread, FetchError> {
    if retired_board(site, board) {
        return Err(FetchError::RetiredBoard(board.to_owned()));
    }
    match site.schema {
        Schema::Makaba => {
            let v = client
                .get_json(&yotsuba::thread_url(site, board, thread_id))
                .await?;
            makaba::parse_thread(site, &v)
        }
        Schema::Jschan => {
            let v = client
                .get_json(&format!(
                    "{}/{board}/thread/{thread_id}.json",
                    site.api_origin
                ))
                .await?;
            jschan::parse_thread(site, &v)
        }
        Schema::Yotsuba => {
            let value = client
                .get_json(&yotsuba::thread_url(site, board, thread_id))
                .await?;
            yotsuba::parse_thread(site, board, &value)
        }
        Schema::Lynxchan => {
            let value = client
                .get_json(&lynxchan::thread_url(site, board, thread_id))
                .await?;
            lynxchan::parse_thread(site, thread_id, &value)
        }
        Schema::Booru => {
            let value = client.get_json(&booru::post_url(site, thread_id)).await?;
            booru::parse_thread(site, &value)
        }
    }
}

/// The thread's page on the site itself (open in browser, reply).
pub fn thread_web_url(site: &Site, board: &str, thread_id: &str) -> String {
    match site.schema {
        Schema::Jschan => format!("{}/{board}/thread/{thread_id}.html", site.site_origin),
        Schema::Makaba | Schema::Yotsuba => yotsuba::thread_web_url(site, board, thread_id),
        Schema::Lynxchan => lynxchan::thread_web_url(site, board, thread_id),
        Schema::Booru => booru::thread_web_url(site, thread_id),
    }
}
