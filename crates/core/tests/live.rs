//! Checks the adapters against the real sites. Needs network access and
//! depends on those sites being up, so these are ignored by default:
//!
//!     cargo test -p channex-core --test live -- --ignored --nocapture

use channex_core::data::adapters::{fetch_boards, fetch_catalog, fetch_thread};
use channex_core::data::http::HttpClient;
use channex_core::data::sites::preset;

/// Boards → a board's catalog → its busiest thread, checking each step
/// returns sensible data.
async fn walk(site_id: &str, board: &str) {
    let client = HttpClient::new().unwrap();
    let site = preset(site_id).unwrap();

    match fetch_boards(&client, &site).await {
        Ok(boards) => println!("{site_id}: {} boards", boards.len()),
        // Lainchan has no board index; its preset's list is the fallback.
        Err(err) => println!(
            "{site_id}: no board index ({err}); using {} built-in boards",
            site.default_boards.len()
        ),
    }

    let catalog = fetch_catalog(&client, &site, board).await.unwrap();
    assert!(!catalog.is_empty(), "{site_id}/{board}: empty catalog");
    assert!(catalog.iter().all(|p| p.is_op && !p.id.is_empty()));
    let with_file = catalog
        .iter()
        .find(|p| !p.files.is_empty())
        .expect("some thread has an image");
    assert!(with_file.files[0].thumb_url.starts_with("https://"));
    println!(
        "{site_id}/{board}: {} threads, e.g. {:?}",
        catalog.len(),
        with_file.title()
    );

    let busiest = catalog
        .iter()
        .filter(|p| !p.sticky)
        .max_by_key(|p| p.reply_count)
        .unwrap();
    let thread = fetch_thread(&client, &site, board, &busiest.thread_id)
        .await
        .unwrap();
    assert_eq!(thread.op.id, busiest.thread_id);
    let quoted = thread.backlinks().len();
    println!(
        "{site_id}/{board}/{}: {} posts, {} files, {} posts quoted",
        busiest.thread_id,
        thread.post_count(),
        thread.all_files().len(),
        quoted
    );
    assert!(thread.post_count() > 1 || busiest.reply_count == 0);

    // Every real post turns into rows with balanced, safe markup.
    let rows = channex_core::view::post_rows(&site, board, &thread);
    assert_eq!(rows.len(), thread.post_count());
    for row in &rows {
        assert_eq!(
            row.html.matches("<a ").count(),
            row.html.matches("</a>").count(),
            "post {}: {}",
            row.key,
            row.html
        );
        assert!(!row.html.contains("<img") && !row.html.contains("<script"));
    }

    // A thumbnail actually downloads.
    let thumb = client
        .get_bytes(&with_file.files[0].thumb_url)
        .await
        .unwrap();
    assert!(thumb.len() > 100, "thumbnail too small");
}

#[tokio::test]
#[ignore]
async fn fourchan() {
    walk("4chan", "g").await;
}

#[tokio::test]
#[ignore]
async fn lainchan() {
    walk("lainchan", "λ").await;
}

#[tokio::test]
#[ignore]
async fn eightkun_catalog_and_thread() {
    // 8kun's media host is often unreachable, so skip the thumbnail step.
    let client = HttpClient::new().unwrap();
    let site = preset("8kun").unwrap();
    let boards = fetch_boards(&client, &site).await.unwrap();
    assert!(!boards.is_empty());
    let catalog = fetch_catalog(&client, &site, "tech").await.unwrap();
    let thread = fetch_thread(&client, &site, "tech", &catalog[0].thread_id)
        .await
        .unwrap();
    println!(
        "8kun: {} boards, /tech/ {} threads, first thread {} posts",
        boards.len(),
        catalog.len(),
        thread.post_count()
    );
}

/// A LynxChan site that's reachable (8chan.moe isn't): checks the
/// LynxChan adapter end to end, read-only.
fn endchan() -> channex_core::data::model::Site {
    use channex_core::data::model::{PostEngine, Schema, Site};
    Site {
        id: "endchan".into(),
        name: "Endchan".into(),
        schema: Schema::Lynxchan,
        api_origin: "https://endchan.net".into(),
        site_origin: "https://endchan.net".into(),
        media_origin: "https://endchan.net".into(),
        post_engine: PostEngine::Lynxchan,
        ..Default::default()
    }
}

#[tokio::test]
#[ignore]
async fn lynxchan_endchan() {
    let client = HttpClient::new().unwrap();
    let site = endchan();
    let boards = fetch_boards(&client, &site).await.unwrap();
    assert!(!boards.is_empty());
    // Endchan's server cuts off large responses (curl too), so use the
    // first board whose catalog arrives whole.
    let mut found = None;
    for board in boards.iter().take(8) {
        match fetch_catalog(&client, &site, &board.code).await {
            Ok(catalog) if !catalog.is_empty() => {
                found = Some((board.code.clone(), catalog));
                break;
            }
            Ok(_) => {}
            Err(err) => println!("endchan /{}/: {err}", board.code),
        }
    }
    let (board, catalog) = found.expect("no Endchan catalog loaded whole");
    let first = catalog.iter().find(|p| !p.sticky).unwrap_or(&catalog[0]);
    let thread = fetch_thread(&client, &site, &board, &first.thread_id)
        .await
        .unwrap();
    println!(
        "endchan: {} boards, /{board}/ {} threads; thread {}: catalog says {} replies, thread has {}",
        boards.len(),
        catalog.len(),
        first.thread_id,
        first.reply_count,
        thread.replies.len()
    );
    if let Some(file) = thread.all_files().first() {
        let bytes = client.get_bytes(&file.thumb_url).await.unwrap();
        assert!(bytes.len() > 100);
    }
    let captcha = client
        .get_bytes(&channex_core::data::posting::captcha_url(&site, &board, 42))
        .await
        .unwrap();
    assert!(
        captcha.starts_with(&[0xff, 0xd8]) || captcha.starts_with(b"\x89PNG"),
        "captcha isn't an image"
    );
}

#[tokio::test]
#[ignore]
async fn new_sushichan() {
    walk("sushichan", "silicon").await;
}

#[tokio::test]
#[ignore]
async fn new_wizchan() {
    walk("wizchan", "lounge").await;
}

async fn check_booru(id: &str) {
    let client = HttpClient::new().unwrap();
    let site = preset(id).unwrap();
    println!("Checking {id}");
    let posts = fetch_catalog(&client, &site, "posts").await.unwrap();
    let post = posts
        .iter()
        .find(|p| !p.files.is_empty())
        .expect("a post with media");
    assert!(!post.id.is_empty());
    assert!(post.files[0].thumb_url.starts_with("https://"));
    tokio::time::sleep(std::time::Duration::from_secs(1)).await;
    let thread = fetch_thread(&client, &site, "posts", &post.id)
        .await
        .unwrap();
    assert_eq!(thread.op.id, post.id);
    assert_eq!(thread.op.files[0].url, post.files[0].url);
    let (tags, rating) = match id {
        "derpibooru" => ("safe", "safe"),
        "e621" | "e926" => ("rating:s", "s"),
        _ => ("rating:g", "g"),
    };
    tokio::time::sleep(std::time::Duration::from_secs(1)).await;
    let page = channex_core::data::adapters::fetch_catalog_page(&client, &site, "posts", tags, 2)
        .await
        .unwrap();
    assert!(!page.is_empty());
    assert!(page.iter().all(|p| p.rating == rating), "{id} rating");
    let thumb = &page.iter().find_map(|p| p.files.first()).unwrap().thumb_url;
    assert!(!client.get_bytes(thumb).await.unwrap().is_empty());
}

#[tokio::test]
#[ignore]
async fn new_derpibooru() {
    check_booru("derpibooru").await;
}

#[tokio::test]
#[ignore]
async fn new_e926() {
    check_booru("e926").await;
}

#[tokio::test]
#[ignore]
async fn new_e621() {
    check_booru("e621").await;
}

#[tokio::test]
#[ignore]
async fn new_safebooru_donmai() {
    check_booru("safebooru-donmai").await;
}

#[tokio::test]
#[ignore]
async fn new_danbooru() {
    check_booru("danbooru").await;
}

#[tokio::test]
#[ignore]
async fn global_booru_search() {
    use channex_core::data::{
        adapters::booru,
        catalog::SortMode,
        model::{BooruApi, BooruTagCategory},
    };
    let client = HttpClient::new().unwrap();
    for id in ["danbooru", "safebooru-donmai", "derpibooru", "e621", "e926"] {
        let site = preset(id).unwrap();
        let category =
            (site.booru_api == BooruApi::Danbooru).then_some(BooruTagCategory::Character);
        let mut last = None;
        for page in 1..=2 {
            let url = booru::search_url(&site, "", page, SortMode::Oldest, category);
            let posts = booru::parse_catalog(&site, &client.get_json(&url).await.unwrap()).unwrap();
            assert!(!posts.is_empty());
            if let Some(kind) = category {
                assert!(
                    posts.iter().all(|p| p.tag_categories.contains_key(&kind)),
                    "{id} category"
                );
            }
            let key = |p: &channex_core::data::model::Post| {
                if site.booru_api == BooruApi::Philomena {
                    p.timestamp
                } else {
                    p.id.parse().unwrap()
                }
            };
            let first = key(&posts[0]);
            assert!(last.is_none_or(|prev| prev <= first), "{id} page order");
            last = Some(key(posts.last().unwrap()));
            println!("{id} page {page}: {first} to {}", last.unwrap());
            tokio::time::sleep(std::time::Duration::from_secs(1)).await;
        }
    }
}

#[tokio::test]
#[ignore]
async fn allchans_native_sites() {
    use channex_core::data::allchans::DIRECTORY;
    let client = HttpClient::new().unwrap();
    let mut tasks = tokio::task::JoinSet::new();
    let limit = std::sync::Arc::new(tokio::sync::Semaphore::new(4));
    for entry in DIRECTORY.iter().filter(|e| e.engine.is_some()) {
        let site = entry.native_site().unwrap();
        let client = client.clone();
        let limit = limit.clone();
        tasks.spawn(async move {
            let _permit = limit.acquire().await.unwrap();
            let board = &site.default_boards[0].code;
            let result = async {
                let posts = fetch_catalog(&client, &site, board).await?;
                let post = posts
                    .iter()
                    .find(|p| !p.files.is_empty())
                    .or(posts.first())
                    .unwrap();
                let t = fetch_thread(&client, &site, board, &post.id).await?;
                assert_eq!(t.op.id, post.id);
                Ok::<_, channex_core::data::http::FetchError>(t.post_count())
            }
            .await;
            println!("{} /{} / {:?}", site.name, board, result);
            result.is_ok()
        });
    }
    let mut failures = 0;
    while let Some(item) = tasks.join_next().await {
        if !item.unwrap() {
            failures += 1;
        }
    }
    assert_eq!(failures, 0);
}
