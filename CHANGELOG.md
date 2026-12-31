# Changelog

All notable changes to Channex are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions
are the year and month of the release (2026.12). Up to 1.0.0-rc1 they followed
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [2026.12.1] - 2026-12-31

- Declare libgcc and libstdc++ as Arch runtime dependencies.
- Wait for the mock site to change before running dependent UI tests.
- Update the time crate to 0.3.47 and require Rust 1.88.

## [2026.12] - 2026-12-29

The first full release with **Iris**, the Qt 6 interface. It has everything
listed under 1.0.0-rc1 and 0.3.0-rc1 below.

### Changed

- **Versions** are now the year and month of the release.
- Updated the `cookie` library to 0.18.4.

## [1.0.0-rc1] - 2026-12-27

A release candidate: please report what breaks.

### Changed

- **Waves:** the waves behind the header and sidebar drift all the time, and
  faster while something loads. They rest while the window is in the
  background, and with reduced motion.

### Fixed

- **Reply drafts:** text typed while the reply dialog was still opening was
  lost if the dialog was closed right away.

## [0.3.0-rc1] - 2026-12-27

A release candidate: please report what breaks.

The interface is new: **Iris**, built with Qt 6 / QML, replaces GTK 4 and
libadwaita. Settings, bookmarks and the image cache carry over, and every
feature is still there ([FEATURE_PARITY.md](FEATURE_PARITY.md)).

### Added

- **Three panes:** boards, threads and the open thread side by side,
  resizable and hideable. Narrow windows show one at a time.
- **Themes:** Iris Dark (the default for new users), Iris Light, and System,
  which uses your desktop's colors and accent. The classic themes are kept.
- **Threads:** search in a thread, go back to where a jump started, refresh
  automatically (off by default), click a spoiler to read it.
- **Motion:** controls respond to hovering and pressing, lists, pages and
  dialogs ease in, new posts glow, and zooming and keyboard scrolling are
  smooth. Nothing moves if the desktop asks for reduced motion.
- **Bookmarks:** search, sorting, and a button that checks for new replies.
- **Downloads:** cancel a running download; a notification when one
  finishes while Channex is in the background.
- **Opening links:** `channex <thread link>`, or drop a link on the window.
- **Newest first** as a catalog order, full screen (F11), and an optional
  system title bar.
- **Linux packages:** build scripts for Debian/Ubuntu (`.deb`), Fedora
  (`.rpm`) and an AppImage, alongside the existing Arch package and
  Flatpak. The release workflow now builds all of them.
- **Birthday hats:** party hats on post images and thread thumbnails every
  October 1st (4chan's birthday). They can be turned off in Preferences →
  Content.
- **Storage settings** (Preferences → Storage):
  - see how much space the image cache uses, and clear it;
  - clear it automatically every day, week or month;
  - keep it under a size limit (100 MB to 2 GB), removing the oldest
    images first.
- **Video status messages:** when a site holds a video up, a note over
  the video says why, for example "The site is limiting how fast files
  load. Trying again in 3 s…". A note also appears after 15 seconds of
  loading.
- **Clear reasons when a file can't be shown:**
  - rate limited (HTTP 429);
  - file deleted (404);
  - another error from the site;
  - connection lost;
  - missing GStreamer plugins, with the packages to install.

### Changed

- **Packages need Qt 6.8+** instead of GTK 4.18 and libadwaita 1.8. Videos
  play through Qt Multimedia (FFmpeg) instead of GStreamer.
- Preferences is now a Settings page.
- **Videos stream instead of downloading.** Channex fetches only the parts
  of a video it needs, over HTTP range requests through its own
  connection. Nothing is written to disk, and seeking fetches just that
  part.
- **Fewer requests to rate-limited sites:**
  - video data already received (up to 8 MB per video) is reused from
    memory;
  - retries wait as long as the site asks (`Retry-After`, up to 10 s) and
    stop after two attempts.

### Fixed

- **Updates that never showed.** When two things finished at the same
  moment, such as the last files of a download, one of them could go
  unnoticed and leave the window waiting.
- **Bookmarks almost never showed new replies:** the count only grew when
  the thread was opened, which also marked it read.
- **Code blocks** ran on from the text before them.
- **Videos and GIFs not opening at all** on most desktops. Channex was
  handing GTK an `https://` address, which only works when a gvfs HTTP
  backend is running.
- **Hard freeze when switching or closing a video.** A network wait during
  video start-up could block the whole window, without end under rate
  limiting.
- **Videos stuck on "loading" forever when rate-limited.** After the
  retries ran out, the video player kept requesting other parts of the
  file. Now the video stops, the reason is shown, and no more requests
  are made.
- **GIFs freezing on their last frame instead of looping.** GIFs are now
  decoded in memory and loop forever.

## [0.2.0] - 2026-11-04

A full rewrite of Channex as a native **GTK 4 + libadwaita** app in Rust,
replacing the Qt 6 / QML version. The last Qt version is commit `7cef950`.

### Added

- **Sites:** 4chan, 8kun and Lainchan built in. Any custom site with a
  4chan-style API or running LynxChan can be added, with live board lists
  and hideable boards.
- **Catalog:** grid, compact grid and list views, with search and sorting.
  Paste a thread link to jump straight to it. NSFW and spoiler thumbnails
  are blurred until clicked.
- **Threads:**
  - quote links, hover previews and reply lists;
  - three post styles;
  - a right-click menu to reply, copy, download, or report (on 4chan).
- **Media viewer:**
  - images, GIFs and videos full-window;
  - swipe or the arrow keys to move between files;
  - click or pinch to zoom;
  - a filmstrip of every file in the thread.
- **Bookmarks** that count new replies.
- **Downloads:** choose which of a thread's files to save. Four download
  at a time into a folder per thread, with progress and retries.
- **Replying:** in the app on LynxChan sites. On 4chan, Lainchan and 8kun,
  write your reply in Channex and finish on the site.
- **Appearance:**
  - follows the system's light/dark style and accent color, or set your
    own;
  - five classic imageboard skins.
- **Keyboard shortcuts** and a welcome tour.
- Settings and bookmarks from the Qt version are imported automatically.

### Removed

- **8chan.moe:** its API now blocks apps that aren't web browsers.
- The Qt / QML code and its dependencies.

## [0.1.2] - Qt version

The last release of the Qt 6 / QML version.

[Unreleased]: https://github.com/niruxx/Channex/compare/v2026.12.1...HEAD
[2026.12.1]: https://github.com/niruxx/Channex/compare/v2026.12...v2026.12.1
[2026.12]: https://github.com/niruxx/Channex/compare/v1.0.0-rc1...v2026.12
[1.0.0-rc1]: https://github.com/niruxx/Channex/compare/v0.3.0-rc1...v1.0.0-rc1
[0.3.0-rc1]: https://github.com/niruxx/Channex/compare/0.2.0...v0.3.0-rc1
[0.2.0]: https://github.com/niruxx/Channex/compare/0.1.2-1...0.2.0
[0.1.2]: https://github.com/niruxx/Channex/releases/tag/0.1.2-1
