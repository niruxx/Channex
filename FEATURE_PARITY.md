# Feature parity: GTK → Qt 6

Everything the GTK app (commit `721f0f3`) could do, where it lives now, and
how it was checked. The GTK sources are in that commit.

**How to read the last column**

- **UI:** a step in the named suite of `tests/ui/smoke.qml`, which drives the
  real window with mouse and key events against a mock site.
- **Core:** a Rust test in `crates/core` (unit, or `tests/engine.rs` against a
  local HTTP server).
- **Seen:** looked at in a screenshot; no automatic check.
- **Not tested:** written, but nobody has run it. These are collected
  [at the end](#not-verified).

Status is **Done** for every row: nothing was dropped.

## Sites and boards

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| Built-in sites: 4chan, 8kun, Lainchan, Safebooru, Gelbooru, Danbooru, Yandere, Konachan | `data/sites.rs` | unchanged, `crates/core` | Core (saved responses) |
| Custom 4chan-style and LynxChan sites: add, check, remove | `dialogs/add_site.rs`, `preferences.rs` | `AddSiteDialog.qml`, Settings → Sites | UI `sites`; Core |
| Site switcher, NSFW labels, hidden NSFW sites on request | `window/site_switcher.rs` | `SiteSwitcher.qml` | UI `sites` |
| Live board list with a built-in fallback | `state.rs` | `engine/state.rs`, `src/lists.rs` | UI `browse`, `fresh` (offline) |
| Filter boards | `window/mod.rs` | `Sidebar.qml` | UI `browse` |
| Hide a board (with Undo), show it again | `window/mod.rs`, `preferences.rs` | `Sidebar.qml`, Settings → Hidden Boards | UI `sites`, `settings` |
| Reopen the last site and board | `window_state.rs` | `engine/window_state.rs` | UI `browse`; Core |

## Catalog

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| Grid, compact grid and list, remembered | `pages/catalog.rs` | `CatalogPane.qml`, `IrisThreadItem.qml` | UI `browse` |
| Sort by bump, age, replies, images; stickies first | `data/catalog.rs` | same, plus "newest first" | UI `browse`; Core |
| Search with Ctrl+F or by just typing | `pages/catalog.rs` | `CatalogPane.qml`, `Main.qml` | UI `browse` |
| Paste a thread link to open it | `pages/catalog.rs` | `App.openAddress` | UI `browse`; Core |
| Blur NSFW and spoiler thumbnails until clicked | `widgets/thread_card.rs` | `IrisMediaThumbnail.qml` | UI `browse`, `sites` |
| Bookmark from a card | `widgets/thread_card.rs` | `IrisThreadItem.qml` | UI `library` |
| Refresh in place; failures keep the list | `pages/catalog.rs` | `src/catalog.rs` | UI `browse` |
| Booru rating filter | `pages/catalog.rs` | `CatalogPane.qml` | UI `sites` |
| Danbooru tag type filter | `pages/catalog.rs` | `CatalogPane.qml` | UI `sites` (the filter; the menu only shows on Danbooru) |
| Saved tag searches in the sidebar | `window/mod.rs` | `Sidebar.qml`, `AddTagDialog.qml` | UI `sites` |
| Loading, empty, no-match and error states | `pages/mod.rs` | `IrisEmptyState`, `IrisErrorState`, … | UI `browse`, `fresh` |

## Threads

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| Names, tripcodes, capcodes, flags, OP mark, dates, subjects | `widgets/post.rs` | `IrisPost.qml` | Seen |
| Formatting: greentext, spoilers, code, bold, dead links | `data/comment.rs` (Pango) | `Comment::to_html` (escaped rich text) | Core; UI `browse` |
| Quote links scroll to the post | `pages/thread.rs` | `ThreadPane.qml` | UI `browse` |
| Quote previews on hover | `widgets/post.rs` | `ThreadPane.qml` | UI `browse` |
| Reply lists under posts | `widgets/post.rs` | `IrisPost.qml` | UI `browse` |
| Links to other threads open in the app | `pages/thread.rs` | `App.openLink` | UI `browse` |
| Standard, compact and modern post styles | `widgets/post.rs` | `IrisPost.qml` | UI `settings` |
| Post menu: reply, copy text, copy link, download files | `widgets/post.rs` | `ThreadPane.qml` | UI `browse` (copy link) |
| Post menu: report (4chan) | `widgets/post.rs` | `ThreadPane.qml` | Not tested |
| Bookmark, refresh, open in browser, open download folder | `pages/thread.rs` | `ThreadPane.qml` | UI `library`, `browse` (bookmark, refresh) |
| Booru posts open as a one-post thread | `pages/thread.rs` | `src/thread.rs` | UI `sites` |

## Media viewer

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| Images: click, pinch or scroll to zoom, drag to pan | `viewer/zoom.rs` | `ImageStage.qml` | UI `viewer` (pinch not tested) |
| GIFs that loop | `viewer/animation.rs` | `cpp/animated_media` | UI `viewer` |
| Videos streamed by HTTP ranges, never stored | `viewer/http_stream.rs` | `engine/stream.rs`, `cpp/video_stream` | UI `viewer`; Core |
| Reasons when a file is held up or fails (429, 404, dropped, …) | `viewer/http_stream.rs` | `engine/stream.rs` | Core; UI `viewer` (404) |
| Play, pause, seek, volume, muted by default | GTK controls | `VideoStage.qml` | UI `viewer` |
| Previous and next by button, arrow keys or swipe; filmstrip | `viewer/mod.rs` | `MediaViewer.qml` | UI `viewer` (swipe not tested) |
| Save the file, open in browser | `viewer/mod.rs` | `MediaViewer.qml` | UI `viewer` (save) |

## Bookmarks and downloads

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| Bookmarks with new-reply counts and a badge | `pages/bookmarks.rs` | `BookmarksPane.qml` | UI `library`; Core |
| Pick files: all, none, or one by one | `dialogs/download_files.rs` | `DownloadDialog.qml` | UI `library` |
| Four at a time, a folder per thread, safe unique names | `downloads.rs` | `engine/download_manager.rs` | UI `library`; Core |
| Progress, retry failed, remove, clear history | `pages/downloads.rs` | `DownloadsPage.qml` | UI `library` |
| Open the folder | `pages/downloads.rs` | `Desktop.openFolder` | Not tested |
| Toast when finished | `window/mod.rs` | `Main.qml` | UI `library` |

## Replying

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| LynxChan: in the app, with captcha | `dialogs/reply.rs` | `ReplyDialog.qml`, `src/reply.rs` | UI `sites`; Core |
| Elsewhere: copied, then finished on the site | `dialogs/reply.rs` | `ReplyDialog.qml` | UI `sites` (up to opening the browser) |
| 4chan Pass sign-in link | `dialogs/reply.rs` | `ReplyDialog.qml` | Not tested |

## Settings and data

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| Light, dark, following the system | `theme.rs` | `Theme.qml`: Iris Dark, Iris Light, System | UI `settings` |
| Accent: the system's or your own | `theme.rs` | `AccentPicker.qml` | UI `settings` |
| Five classic skins | `theme.rs`, `style.css` | `Theme.qml` | UI `settings` (Yotsuba); others Seen as previews |
| Blur NSFW, hide NSFW sites, mute videos, birthday hats | `preferences.rs` | Settings → Reading & Content | UI `settings`, `sites` |
| Download folder and folder names | `preferences.rs` | Settings → Downloads | UI `settings` (the file dialog itself not tested) |
| Gelbooru credentials | `preferences.rs` | Settings → Sites | UI `settings` |
| Image cache: size, clear, schedule, limit | `cache.rs` | `engine/state.rs`, Settings → Storage | UI `settings`; Core |
| Same settings file, bookmarks and cache folder | `data/store.rs` | unchanged | Core; UI (starts from a GTK-era file) |
| Import from the first Qt version; broken file kept aside | `data/store.rs` | unchanged | UI `legacy`, `corrupt`; Core |
| Welcome tour | `dialogs/welcome.rs` | `WelcomeDialog.qml` | UI `fresh`, `settings` |

## Window and desktop

| Feature | GTK | Qt 6 | Checked by |
|---|---|---|---|
| Shortcuts: Ctrl+Q, ?, W, F, R, D, comma; F5; F9; Alt+Left; Esc and arrows in the viewer | `application.rs` | `Main.qml`, `MediaViewer.qml` | UI, all suites (Ctrl+Q and Ctrl+W not tested) |
| Main menu, shortcuts list, About | `window.blp` | `HeaderBar.qml` | UI `settings` |
| Size and maximized state kept | `window_state.rs` | `Main.qml` | Core (the file) |
| Down to 360×294 | `window.blp` | `Main.qml` | UI `layout` |
| One instance: a second launch raises the first | GApplication | `cpp/desktop` (same D-Bus interface) | UI `desktop` |
| `channex --help` | GApplication | `src/main.rs` | Package builds |

## New with this version

Three resizable panes, thread search, going back to where a jump started,
automatic thread refresh, cancelling downloads, bookmark search and sorting,
new-reply checks for bookmarks, spoilers that open on click, dropping a
thread link on the window or passing it on the command line, notifications
for finished downloads, full screen, the desktop's reduced-motion setting,
and an optional system title bar.

A bug in the old app was fixed on the way: a bookmark's reply count only grew
when you opened its thread, which also marked it read, so "N new" almost
never showed.

## Not verified

- **The real boorus, and using real sites through the window.** The live tests
  (`cargo test -p channex-core --test live -- --ignored`) passed for 4chan,
  8kun, Lainchan and a LynxChan site on 2026-12-26; they don't cover the
  boorus. Everything else uses saved responses and a mock.
- **The GTK app side by side.** It couldn't be built on the machine this was
  done on (no blueprint-compiler), so its behaviour was read from its source.
- **Touch** (pinch, swipe, long press) and **screen readers**.
- **Desktops other than KWin.** Wayland and X11 (Xwayland) were both run
  there, also at 1.5× scale. GNOME, Niri and Hyprland weren't.
- **Hand-overs to other programs:** the browser, the file manager and the
  folder dialog. Tests stop just before them.
- **The Flatpak and the GitHub workflows.** The Arch, Debian, Fedora and
  AppImage packages were built and started; the Flatpak manifest only parses.
- **Moving and resizing** by the app's own title bar and edges.
