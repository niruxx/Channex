//! Built-in sites, custom sites, board-list merging, and resolving a
//! pasted thread link to (site, board, thread).

use url::Url;

use super::comment::{Inline, LinkTarget};
use super::model::{Board, BooruApi, MediaLayout, PostEngine, Schema, Site};

/// 4chan's boards.json can still list boards removed from its directory
/// after the December 2026 Global Rule 5 change.
pub fn retired_board(site: &Site, board: &str) -> bool {
    site.id == "4chan" && matches!(board, "gif" | "hc" | "hm" | "r" | "s" | "soc")
}

/// The built-in sites, in sidebar order.
///
/// 8chan.moe was a preset in the Qt version; it was dropped because its
/// API now sits behind a proof-of-work check meant to keep non-browser
/// clients out.
pub fn presets() -> Vec<Site> {
    let fourchan_boards = [
        ("g", "Technology"),
        ("v", "Video Games"),
        ("a", "Anime & Manga"),
        ("tv", "Television & Film"),
        ("mu", "Music"),
        ("fit", "Fitness"),
        ("ck", "Food & Cooking"),
        ("diy", "Do It Yourself"),
        ("sci", "Science & Math"),
        ("lit", "Literature"),
        ("out", "Outdoors"),
        ("co", "Comics & Cartoons"),
        ("fa", "Fashion"),
        ("int", "International"),
        ("wg", "Wallpapers"),
        ("biz", "Business & Finance"),
    ];
    // Lainchan has no boards.json, so this list is all it gets (taken
    // from the site's own navigation bar; blank titles are boards it
    // doesn't name there).
    let lainchan_boards = [
        ("λ", "Programming"),
        ("Δ", "Do It Yourself"),
        ("Ω", "Technology"),
        ("sec", "Security"),
        ("inter", "Games and Interactive Media"),
        ("lit", "Literature"),
        ("music", "Musical and Audible Media"),
        ("vis", "Visual Media"),
        ("hum", "Humanity"),
        ("drug", "Drugs 3.0"),
        ("zzz", "Consciousness and Dreams"),
        ("layer", "layer"),
        ("culture", ""),
        ("psy", ""),
        ("mega", ""),
        ("q", "Questions and Complaints"),
        ("r", "Random"),
    ];
    let boards = |list: &[(&str, &str)]| {
        list.iter()
            .map(|(c, t)| Board::new(c, t))
            .collect::<Vec<_>>()
    };

    let vichan =
        |id: &str, name: &str, origin: &str, accent: &str, list: &[(&str, &str)], thumb: &str| {
            Site {
                id: id.into(),
                name: name.into(),
                api_origin: origin.into(),
                site_origin: origin.into(),
                media_origin: origin.into(),
                accent: accent.into(),
                nsfw: true,
                favicon: format!("{origin}/favicon.ico"),
                default_boards: boards(list),
                thumb_ext: Some(thumb.into()),
                ..Default::default()
            }
        };
    vec![
        Site {
            id: "4chan".into(),
            name: "4chan".into(),
            schema: Schema::Yotsuba,
            media_layout: MediaLayout::FlatCdn,
            api_origin: "https://a.4cdn.org".into(),
            site_origin: "https://boards.4chan.org".into(),
            media_origin: "https://i.4cdn.org".into(),
            accent: "#3fae6a".into(),
            nsfw: false,
            post_engine: PostEngine::External,
            default_boards: boards(&fourchan_boards),
            favicon: "https://s.4cdn.org/image/favicon.ico".into(),
            ..Default::default()
        },
        Site {
            id: "8kun".into(),
            name: "8kun".into(),
            schema: Schema::Yotsuba,
            media_layout: MediaLayout::FileStore,
            api_origin: "https://8kun.top".into(),
            site_origin: "https://8kun.top".into(),
            media_origin: "https://media.8kun.top".into(),
            accent: "#c9a227".into(),
            nsfw: true,
            // 8kun isn't LynxChan; its posting is captcha-gated like 4chan's.
            post_engine: PostEngine::External,
            ..Default::default()
        },
        Site {
            id: "lainchan".into(),
            name: "Lainchan".into(),
            schema: Schema::Yotsuba,
            media_layout: MediaLayout::BoardDirs,
            api_origin: "https://lainchan.org".into(),
            site_origin: "https://lainchan.org".into(),
            media_origin: "https://lainchan.org".into(),
            accent: "#4fc3c7".into(),
            nsfw: false,
            post_engine: PostEngine::External,
            default_boards: boards(&lainchan_boards),
            favicon: "https://lainchan.org/favicon.ico".into(),
            thumb_ext: Some(".png".into()),
            ..Default::default()
        },
        vichan(
            "sushichan",
            "Sushichan",
            "https://sushigirl.cafe",
            "#da8794",
            &[
                ("lounge", "Lounge"),
                ("yakuza", "Yakuza"),
                ("arcade", "Arcade"),
                ("kawaii", "Kawaii"),
                ("kitchen", "Kitchen"),
                ("tunes", "Tunes"),
                ("culture", "Culture"),
                ("silicon", "Silicon"),
                ("otaku", "Otaku"),
                ("hell", "Hell"),
            ],
            ".png",
        ),
        vichan(
            "wizchan",
            "Wizchan",
            "https://wizchan.org",
            "#8294ae",
            &[
                ("wiz", "Wizardry"),
                ("dep", "Depression"),
                ("hob", "Hobbies"),
                ("lounge", "Lounge"),
                ("jp", "Japan"),
                ("meta", "Meta"),
                ("games", "Games"),
                ("music", "Music"),
            ],
            "original",
        ),
        booru_preset(
            "safebooru",
            "Safebooru",
            "https://safebooru.org",
            "#6688aa",
            BooruApi::Dapi,
        ),
        booru_preset(
            "gelbooru",
            "Gelbooru",
            "https://gelbooru.com",
            "#9b6a9b",
            BooruApi::Dapi,
        ),
        booru_preset(
            "danbooru",
            "Danbooru",
            "https://danbooru.donmai.us",
            "#a68b62",
            BooruApi::Danbooru,
        ),
        booru_preset(
            "yandere",
            "Yandere",
            "https://yande.re",
            "#c8789a",
            BooruApi::Moebooru,
        ),
        booru_preset(
            "konachan",
            "Konachan",
            "https://konachan.com",
            "#7197bb",
            BooruApi::Moebooru,
        ),
        booru_preset(
            "safebooru-donmai",
            "Safe Danbooru",
            "https://safebooru.donmai.us",
            "#538fbe",
            BooruApi::Danbooru,
        ),
        booru_preset(
            "derpibooru",
            "Derpibooru",
            "https://derpibooru.org",
            "#488aca",
            BooruApi::Philomena,
        ),
        booru_preset(
            "e926",
            "e926",
            "https://e926.net",
            "#568fc3",
            BooruApi::E621,
        ),
        booru_preset(
            "e621",
            "e621",
            "https://e621.net",
            "#455b88",
            BooruApi::E621,
        ),
    ]
}

fn booru_preset(id: &str, name: &str, origin: &str, accent: &str, booru_api: BooruApi) -> Site {
    Site {
        id: id.into(),
        name: name.into(),
        schema: Schema::Booru,
        booru_api,
        api_origin: origin.into(),
        site_origin: origin.into(),
        media_origin: origin.into(),
        accent: accent.into(),
        nsfw: true,
        favicon: format!("{origin}/favicon.ico"),
        default_boards: vec![Board::new("posts", "Posts")],
        ..Default::default()
    }
}

/// One preset by id.
pub fn preset(id: &str) -> Option<Site> {
    presets().into_iter().find(|s| s.id == id)
}

/// Presets followed by the user's custom sites.
pub fn all_sites(custom: &[Site]) -> Vec<Site> {
    let mut sites = presets();
    sites.extend(custom.iter().cloned());
    sites
}

/// Adds the site's built-in boards to what discovery found (discovery
/// wins on conflicts), sorted by board code.
pub fn merge_default_boards(mut discovered: Vec<Board>, defaults: &[Board]) -> Vec<Board> {
    for board in defaults {
        if !discovered.iter().any(|b| b.code == board.code) {
            discovered.push(board.clone());
        }
    }
    discovered.sort_by(|a, b| a.code.cmp(&b.code));
    discovered
}

/// What the "Add Site" form collects.
#[derive(Debug, Clone)]
pub struct CustomSiteInput {
    pub name: String,
    /// e.g. `https://example.org` - where the API and pages live.
    pub origin: String,
    /// Optional separate media host; defaults to `origin`.
    pub media_origin: Option<String>,
    pub schema: Schema,
    pub media_layout: MediaLayout,
    pub nsfw: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum CustomSiteError {
    #[error("Enter a name for the site")]
    MissingName,
    #[error("Enter the site's address, starting with https:// or http://")]
    BadOrigin,
}

/// Builds a custom site from the form. `id` should be unique (the UI
/// uses a timestamp, like the Qt version did).
pub fn custom_site(id: String, input: &CustomSiteInput) -> Result<Site, CustomSiteError> {
    let name = input.name.trim();
    if name.is_empty() {
        return Err(CustomSiteError::MissingName);
    }
    let origin = normalize_origin(&input.origin).ok_or(CustomSiteError::BadOrigin)?;
    let media_origin = match input
        .media_origin
        .as_deref()
        .map(str::trim)
        .filter(|m| !m.is_empty())
    {
        Some(m) => normalize_origin(m).ok_or(CustomSiteError::BadOrigin)?,
        None => origin.clone(),
    };
    Ok(Site {
        id,
        name: name.to_owned(),
        schema: input.schema,
        booru_api: BooruApi::default(),
        media_layout: input.media_layout,
        favicon: format!("{origin}/favicon.ico"),
        api_origin: origin.clone(),
        site_origin: origin,
        media_origin,
        api_user_id: String::new(),
        api_key: String::new(),
        accent: String::new(),
        is_custom: true,
        nsfw: input.nsfw,
        thumb_ext: None,
        post_engine: match input.schema {
            Schema::Lynxchan => PostEngine::Lynxchan,
            Schema::Yotsuba | Schema::Makaba | Schema::Jschan | Schema::Booru => {
                PostEngine::External
            }
        },
        default_boards: Vec::new(),
    })
}

/// `https://example.org/` → `https://example.org`; anything that isn't
/// an http(s) URL with a host → `None`.
pub(crate) fn normalize_origin(input: &str) -> Option<String> {
    let url = Url::parse(input.trim()).ok()?;
    if !matches!(url.scheme(), "http" | "https") || url.host_str().is_none() {
        return None;
    }
    Some(url.as_str().trim_end_matches('/').to_owned())
}

/// Where a thread link points.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ThreadRef {
    pub site_id: String,
    pub board: String,
    pub thread_id: String,
}

/// Resolves a pasted thread URL against known sites:
/// `/<board>/thread/<id>` (4chan) or `/<board>/res/<id>.html` (vichan,
/// LynxChan), on the host of one of `sites`.
pub fn resolve_thread_url(input: &str, sites: &[Site]) -> Option<ThreadRef> {
    let url = Url::parse(input.trim()).ok()?;
    let host = url.host_str()?;
    sites.iter().find_map(|site| {
        let origin = Url::parse(&site.site_origin).ok()?;
        if origin.host_str()? != host || origin.port() != url.port() {
            return None;
        }
        let (board, thread_id) = if site.schema == Schema::Booru {
            let path = url.path().trim_end_matches('/');
            let id = match site.booru_api {
                BooruApi::Philomena => path.strip_prefix("/images/")?.to_owned(),
                BooruApi::Moebooru => path
                    .strip_prefix("/post/show/")?
                    .split('/')
                    .next()?
                    .to_owned(),
                BooruApi::Dapi => {
                    let param = |key: &str| {
                        url.query_pairs()
                            .find(|(k, _)| k == key)
                            .map(|(_, v)| v.into_owned())
                    };
                    if path != "/index.php" || param("page")? != "post" || param("s")? != "view" {
                        return None;
                    }
                    param("id")?
                }
                _ => path.strip_prefix("/posts/")?.to_owned(),
            };
            if id.is_empty() || !id.bytes().all(|b| b.is_ascii_digit()) {
                return None;
            }
            ("posts".into(), id)
        } else {
            thread_path(&url)?
        };
        (!retired_board(site, &board)).then(|| ThreadRef {
            site_id: site.id.clone(),
            board,
            thread_id,
        })
    })
}

/// The board and thread number in a thread page's path.
fn thread_path(url: &Url) -> Option<(String, String)> {
    let segments: Vec<String> = url
        .path_segments()?
        .map(|s| {
            percent_encoding::percent_decode_str(s)
                .decode_utf8_lossy()
                .into_owned()
        })
        .collect();
    let (board, thread_id) = match segments.as_slice() {
        [board, kind, id, ..] if kind == "thread" => {
            (board.clone(), id.trim_end_matches(".html").to_owned())
        }
        [board, kind, file, ..] if kind == "res" => {
            (board.clone(), file.strip_suffix(".html")?.to_owned())
        }
        _ => return None,
    };
    let valid =
        !board.is_empty() && !thread_id.is_empty() && thread_id.chars().all(|c| c.is_ascii_digit());
    valid.then_some((board, thread_id))
}

/// Where a link in a comment goes, for a post in `thread_id` on
/// `site`/`board`. Relative links are resolved against the site; only
/// http(s) and mailto addresses are ever handed to the desktop.
pub fn resolve_link(site: &Site, board: &str, thread_id: &str, node: &Inline) -> LinkTarget {
    let (href, quoted) = match node {
        Inline::Quote { post_id, href, .. } => (href.as_str(), Some(post_id)),
        Inline::Link { url, .. } => (url.as_str(), None),
        _ => return LinkTarget::None,
    };
    // Resolved against the thread's own address, so "#p1" stays here.
    let base = super::adapters::thread_web_url(site, board, thread_id);
    let url = Url::parse(&base).and_then(|b| b.join(href.trim())).ok();
    let same_site = url
        .as_ref()
        .is_some_and(|u| Url::parse(&site.site_origin).is_ok_and(|o| o.host_str() == u.host_str()));
    if same_site && let Some((b, t)) = url.as_ref().and_then(thread_path) {
        let post_id = match quoted {
            Some(id) => id.clone(),
            None => url
                .as_ref()
                .and_then(Url::fragment)
                .map(|f| f.trim_start_matches(['p', 'q']))
                .filter(|f| !f.is_empty() && f.chars().all(|c| c.is_ascii_digit()))
                .unwrap_or(&t)
                .to_owned(),
        };
        if b == board && t == thread_id {
            return LinkTarget::Post(post_id);
        }
        return LinkTarget::Thread {
            board: b,
            thread_id: t,
            post_id,
        };
    }
    if let Some(id) = quoted {
        return LinkTarget::Post(id.clone());
    }
    match url {
        Some(u) if matches!(u.scheme(), "http" | "https" | "mailto") => {
            LinkTarget::Web(u.to_string())
        }
        _ => LinkTarget::None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn presets_are_complete() {
        let ids: Vec<_> = presets().into_iter().map(|s| s.id).collect();
        assert_eq!(
            ids,
            [
                "4chan",
                "8kun",
                "lainchan",
                "sushichan",
                "wizchan",
                "safebooru",
                "gelbooru",
                "danbooru",
                "yandere",
                "konachan",
                "safebooru-donmai",
                "derpibooru",
                "e926",
                "e621"
            ]
        );
        assert!(!preset("lainchan").unwrap().default_boards.is_empty());
    }

    #[test]
    fn merge_keeps_discovered_and_sorts() {
        let discovered = vec![Board::new("v", "Live V"), Board::new("a", "Anime")];
        let defaults = vec![Board::new("v", "Default V"), Board::new("g", "Tech")];
        let merged = merge_default_boards(discovered, &defaults);
        let codes: Vec<_> = merged.iter().map(|b| b.code.as_str()).collect();
        assert_eq!(codes, ["a", "g", "v"]);
        assert_eq!(merged[2].title, "Live V");
    }

    #[test]
    fn retired_boards_are_specific_to_fourchan() {
        let sites = presets();
        for board in ["gif", "hc", "hm", "r", "s", "soc"] {
            let url = format!("https://boards.4chan.org/{board}/thread/123");
            assert!(resolve_thread_url(&url, &sites).is_none());
            assert!(!retired_board(&preset("lainchan").unwrap(), board));
        }
        for board in ["r9k", "trash", "wsg", "wsr", "h"] {
            assert!(!retired_board(&preset("4chan").unwrap(), board));
        }
    }

    #[test]
    fn booru_links_round_trip() {
        let sites = presets();
        for site in sites.iter().filter(|s| s.schema == Schema::Booru) {
            let url = crate::data::adapters::thread_web_url(site, "posts", "123");
            let target = resolve_thread_url(&url, &sites).unwrap();
            assert_eq!(target.site_id, site.id);
            assert_eq!(target.thread_id, "123");
            assert_eq!(target.board, "posts");
        }
    }

    #[test]
    fn resolves_thread_links() {
        let sites = presets();
        assert_eq!(
            resolve_thread_url(
                "https://boards.4chan.org/g/thread/105076684/some-slug#p1",
                &sites
            ),
            Some(ThreadRef {
                site_id: "4chan".into(),
                board: "g".into(),
                thread_id: "105076684".into()
            })
        );
        assert_eq!(
            resolve_thread_url("https://lainchan.org/%CE%BB/res/42742.html#42750", &sites),
            Some(ThreadRef {
                site_id: "lainchan".into(),
                board: "λ".into(),
                thread_id: "42742".into()
            })
        );
        assert_eq!(
            resolve_thread_url("https://example.org/g/thread/1", &sites),
            None
        );
        assert_eq!(
            resolve_thread_url("https://boards.4chan.org/g/catalog", &sites),
            None
        );
        assert_eq!(resolve_thread_url("not a url", &sites), None);
    }

    #[test]
    fn custom_site_validation() {
        let input = CustomSiteInput {
            name: " My Board ".into(),
            origin: "https://example.org/".into(),
            media_origin: None,
            schema: Schema::Lynxchan,
            media_layout: MediaLayout::BoardDirs,
            nsfw: false,
        };
        let site = custom_site("custom-1".into(), &input).unwrap();
        assert_eq!(site.name, "My Board");
        assert_eq!(site.api_origin, "https://example.org");
        assert_eq!(site.media_origin, "https://example.org");
        assert_eq!(site.favicon, "https://example.org/favicon.ico");
        assert_eq!(site.post_engine, PostEngine::Lynxchan);
        assert!(site.is_custom);

        let bad = CustomSiteInput {
            origin: "example.org".into(),
            ..input.clone()
        };
        assert_eq!(
            custom_site("x".into(), &bad),
            Err(CustomSiteError::BadOrigin)
        );
        let unnamed = CustomSiteInput {
            name: "  ".into(),
            ..input
        };
        assert_eq!(
            custom_site("x".into(), &unnamed),
            Err(CustomSiteError::MissingName)
        );
    }

    #[test]
    fn comment_links() {
        let site = preset("4chan").unwrap();
        let quote = |href: &str, id: &str| {
            resolve_link(
                &site,
                "g",
                "100",
                &Inline::Quote {
                    post_id: id.into(),
                    href: href.into(),
                    text: String::new(),
                },
            )
        };
        let link = |url: &str| {
            resolve_link(
                &site,
                "g",
                "100",
                &Inline::Link {
                    url: url.into(),
                    children: vec![],
                },
            )
        };
        assert_eq!(quote("#p101", "101"), LinkTarget::Post("101".into()));
        assert_eq!(
            quote("/g/thread/100#p101", "101"),
            LinkTarget::Post("101".into())
        );
        let elsewhere = LinkTarget::Thread {
            board: "v".into(),
            thread_id: "9".into(),
            post_id: "12".into(),
        };
        assert_eq!(quote("/v/thread/9#p12", "12"), elsewhere);
        assert_eq!(link("https://boards.4chan.org/v/thread/9#p12"), elsewhere);
        assert_eq!(
            link("//boards.4chan.org/g/"),
            LinkTarget::Web("https://boards.4chan.org/g/".into())
        );
        assert_eq!(
            link("https://x.org/a"),
            LinkTarget::Web("https://x.org/a".into())
        );
        for bad in [
            "file:///etc/passwd",
            "JavaScript:alert(1)",
            "data:text/html,x",
        ] {
            assert_eq!(link(bad), LinkTarget::None, "{bad}");
        }
    }
}
