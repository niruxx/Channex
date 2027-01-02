<p align="center">
  <img src="data/branding/banner.svg" width="100%" alt="Channex: imageboards, in a fast native desktop app">
</p>

<p align="center">
  <a href="https://github.com/niruxx/Channex/releases"><b>Download</b></a> ·
  <a href="#features">Features</a> ·
  <a href="#installing">Installing</a> ·
  <a href="#building">Building</a> ·
  <a href="CHANGELOG.md">Changelog</a>
</p>

Channex is a native desktop app for browsing threaded imageboards and
tag-based boorus. Its
interface, **Iris**, is Qt 6 / QML on top of a Rust core, and looks the same
on every desktop.

> **2026.12 is the first full release with Iris.** Please
> [report](https://github.com/niruxx/Channex/issues) anything that breaks.
> The last version with the GTK 4 interface is
> [0.2.0](https://github.com/niruxx/Channex/releases/tag/0.2.0).

![Boards, a board's threads and an open thread side by side](screenshots/thread.png)

| Catalog as a grid | Media viewer |
|---|---|
| ![A catalog as a grid of cards](screenshots/catalog.png) | ![An image filling the window, with a filmstrip below](screenshots/viewer.png) |
| **Settings** | **Classic themes** |
| ![The Appearance settings](screenshots/preferences.png) | ![A thread in the Yotsuba theme](screenshots/skins.png) |

(The pictures show the test suite's made-up site.)

<img src="data/branding/animated/divider.svg" width="100%" alt="">

## Features

| | | |
|---|---|---|
| <img src="data/branding/animated/panes.svg" width="48" alt=""><br>**Three panes**<br>Boards, threads and the open thread, side by side | <img src="data/branding/animated/threads.svg" width="48" alt=""><br>**Real threads**<br>Quote previews, reply lists, search and jumps back | <img src="data/branding/animated/viewer.svg" width="48" alt=""><br>**Media viewer**<br>Images, GIFs and streamed videos, full-window |
| <img src="data/branding/animated/bookmarks.svg" width="48" alt=""><br>**Bookmarks**<br>They count new replies since you last looked | <img src="data/branding/animated/downloads.svg" width="48" alt=""><br>**Downloads**<br>Pick files from a thread, with progress and retries | <img src="data/branding/animated/themes.svg" width="48" alt=""><br>**Themes**<br>Dark, light, your desktop's colors, or five classics |

### Browse AllChans

Choose **Browse AllChans** in the site switcher or main menu. Search by
name or domain. The directory uses a 31 December 2026 snapshot of
[AllChans](https://allchans.org/) with 120 entries.

- **Native** lists the built-in sites and additional sites with compatible
  catalogs and threads. **Add** saves a site in the sidebar. Remove it
  under Settings → Sites. Sites without a board index use a bundled list.
- **Web** opens the original site in a separate private Channex window.
  Native filters, thumbnail blurring, saved threads and downloads do not
  apply to web pages. The external browser button opens the current URL.
  The directory includes 5chan.app as a web entry.
- **Responding** includes sites that returned an access check. This
  records the last review, not live uptime. **All entries** also shows
  sites that were unavailable. A responding address may lead to an
  archive, redirect, or verification page.

### In detail

- **Three panes:** boards, threads and the open thread side by side. Each
  can be resized or hidden, and narrow windows show one at a time.
- **Sites and boards** include 4chan, 8kun, Lainchan, Sushichan and Wizchan.
  Channex uses built-in board lists where a site has no public index.
  You can filter boards and hide them from the sidebar.
- **Boorus** include Safebooru, Gelbooru, Danbooru, Safe Danbooru,
  Yandere, Konachan, Derpibooru, e926 and e621.
- **Add Site** accepts a base URL such as `https://example.org`. Leave the
  engine on Automatic to check for a 4chan-style, LynxChan, Danbooru,
  Gelbooru (DAPI), Moebooru, Philomena or e621 API. The hostname becomes
  the name if you leave it blank. Built-in addresses open the existing site.
  If detection fails, choose the engine manually. For custom 4chan-style
  sites, manual setup also lets you adjust media folders and thumbnail format.
  Sites that require authentication or block app requests may still be unavailable.
- **Catalog:** grid, compact grid or list; just type to search (or paste a thread link
  to jump to it); sort by latest bump, replies, images or age, with
  stickies first. NSFW and spoiler thumbnails are blurred until clicked.
  Booru catalogs can filter by rating. Danbooru also supports
  filtering by tag type. For Philomena, separate tags with commas
  (for example, `landscape, blue sky`).
  Use the arrows below the catalog to browse more results. Changing
  the search, rating, sort order or tag category returns to page one.
  The site sorts and filters results before pagination. Danbooru may
  reject combined filters that exceed its guest search limit.
  Saved tag searches appear in the sidebar under each booru's Posts board.
- **Threads:** quote links scroll to the quoted post, hovering one shows a
  preview, and every post lists its replies. Search within a thread, and go
  back to where you were after a jump. Three post styles. Right-click
  a post to reply, copy it, download its files, or (on 4chan) report it.
- **Media viewer:** images, GIFs and videos full-window, with swipe or
  arrow keys between files, click or pinch to zoom, looping GIFs, and a
  filmstrip of every file in the thread. When a site holds a video up
  (for example by rate limiting), the viewer says why.
- **Bookmarks** that count new replies since you last looked, with search
  and sorting.
- **Downloads:** pick which of a thread's files to save; four download at
  a time, into a folder per thread (named by number or subject), with
  progress, retries, and a notification when done.
- **Replying:** in the app on LynxChan sites (with their captcha). On
  4chan, Lainchan, Sushichan, Wizchan and 8kun, write your reply in Channex and continue on
  the site, whose captcha only works there.
- **Appearance:** Iris Dark, Iris Light, or your desktop's own colors and
  accent; any accent color; five classic imageboard skins (Yotsuba, Yotsuba B,
  Futaba, Photon, Burichan). Party hats on post images every October 1st,
  4chan's birthday (can be turned off).
- **Motion:** controls, lists, pages and dialogs are animated, and stay still
  if your desktop asks for reduced motion.
- **Storage:** the image cache can be cleared by hand, on a schedule, or
  kept under a size limit. Videos stream and are never stored.
- **Keyboard:** Ctrl+F search, F5 refresh, Ctrl+D bookmark, F9 sidebar,
  Alt+Left back, Ctrl+, settings, Ctrl+? for the full list.
- A welcome tour on first launch. Settings, bookmarks and the image cache of
  the GTK version are used as they are.

### Not yet

- **Windows** builds are the last item on the [roadmap](ROADMAP.md). Linux is
  the main platform.
- **8chan.moe** is available through the web view. Its proof-of-work
  check prevents native API support and may also limit web access.

## Installing

The release workflow builds Arch, Debian, Fedora, AppImage, and Flatpak
packages for [GitHub Releases](https://github.com/niruxx/Channex/releases).
Channex needs Qt 6.8 or newer. The native packages target Arch, Debian
testing, and Fedora 43+; elsewhere, build the package on the release you
use or install the Flatpak.

| Distro | Install |
|---|---|
| Arch | `sudo pacman -U channex-2026.12.1-1-x86_64.pkg.tar.zst` |
| Debian testing | `sudo apt install ./channex_2026.12.1-1_amd64.deb` |
| Fedora | `sudo dnf install ./channex-2026.12.1-1.fc43.x86_64.rpm` |
| Flatpak | `flatpak install --user ./channex.flatpak` |
| AppImage | `chmod +x Channex-2026.12-x86_64.AppImage`, then run it |

For anything else, build it as shown below.

Videos play through Qt Multimedia's FFmpeg backend, which these packages
bring in. The AppImage brings
its own Qt and uses the system's OpenGL and Wayland libraries. On Fedora, H.264 (mp4) needs the full `ffmpeg` from RPM Fusion.

### Building the packages yourself

| Package | Command | Needs |
|---|---|---|
| Arch | `cd packaging/arch && makepkg -si` | base-devel |
| Debian | `packaging/debian/build-deb.sh` | `build-essential dpkg-dev debhelper cargo rustc pkgconf cmake ca-certificates qt6-base-dev qt6-declarative-dev qt6-multimedia-dev qt6-svg-dev qt6-webengine-dev desktop-file-utils` |
| Fedora | `packaging/fedora/build-rpm.sh` | `rpm-build cargo rust gcc-c++ cmake make tar gzip qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtmultimedia-devel qt6-qtsvg-devel qt6-qtwebengine-devel desktop-file-utils` |
| AppImage | `packaging/appimage/build-appimage.sh` | the Fedora packages above, `patchelf` and `curl`; downloads linuxdeploy |

The Debian and Fedora scripts write to `dist/`. Fedora also produces a
source RPM with the locked Cargo dependencies bundled for offline rebuilds.
Arch writes to `packaging/arch/`. Build on the target distribution so the
package picks up that distribution’s system libraries. The release workflow
produces x86-64 binaries.

## Building

The embedded browser is enabled when pkg-config finds Qt6WebEngineQuick
at build time. Install Qt WebEngine and its QML module for in-app browsing.
Builds without it open web entries in the system browser. Set
`CHANNEX_NO_WEBENGINE=1` to build without the embedded browser.

Requires Rust 1.88+, a C++ compiler, Qt 6.8+ (Base, Declarative, Multimedia
and SVG) and CMake (for the TLS library).

```sh
# Arch
sudo pacman -S --needed base-devel rust cmake qt6-base qt6-declarative \
  qt6-multimedia qt6-multimedia-ffmpeg qt6-svg
# Fedora
sudo dnf install rust cargo gcc-c++ cmake qt6-qtbase-devel \
  qt6-qtdeclarative-devel qt6-qtmultimedia-devel qt6-qtsvg-devel
# Debian, Ubuntu
sudo apt install cargo build-essential cmake qt6-base-dev qt6-declarative-dev \
  qt6-multimedia-dev qt6-svg-dev qml6-module-qtquick-controls \
  qml6-module-qtquick-dialogs qml6-module-qtquick-layouts \
  qml6-module-qtquick-shapes qml6-module-qtquick-templates \
  qml6-module-qtquick-window qml6-module-qtmultimedia qt6-svg-plugins

cargo run
```

If several Qt versions are installed, set `QMAKE` to the one to use.

### Flatpak

```sh
# Needs flatpak-builder, the KDE 6.10 SDK and the Rust SDK extension.
pip install aiohttp tomlkit
curl -LO https://raw.githubusercontent.com/flatpak/flatpak-builder-tools/master/cargo/flatpak-cargo-generator.py
python3 flatpak-cargo-generator.py Cargo.lock -o packaging/flatpak/cargo-sources.json
flatpak-builder --user --install --force-clean packaging/flatpak/build-dir \
  packaging/flatpak/io.github.niruxx.Channex.json
```

### Releases

Pushing a `v*` tag runs `.github/workflows/release.yml`, which builds the
Arch, Debian, Fedora, AppImage, and Flatpak artifacts and attaches them to the release.
Versions are the year and month: `2026.12.0` in `Cargo.toml`, `2026.12` in the
packages and `v2026.12` as the tag. A second release in the same month is
`2026.12.1`. Tags with a hyphen, like `v0.3.0-rc1`, become pre-releases.

The pictures above are taken by
`tests/ui/run.sh tests/ui/screenshots.qml screenshots`, which leaves them in
`target/uitest/screenshots/shots/`.

## Development

```sh
cargo test --workspace                       # offline tests
cargo test -p channex-core --test live -- --ignored   # against the real sites
cargo clippy --workspace --all-targets -- -D warnings
cargo build && tests/ui/all.sh               # the real window, driven by scripts
```

### UI tests

`tests/ui/all.sh` runs the debug build inside a KWin with no screen, against
a made-up site it serves itself, and works it with mouse and key events. It
needs `kwin_wayland`, `dbus-run-session`, Python 3 and ffmpeg. Your own
settings, bookmarks and downloads aren't touched, and nothing is requested
from real sites.

Suites can be run alone (`tests/ui/all.sh browse viewer`). Logs and
screenshots end up in `target/uitest/`; `tests/ui/run.sh` lists the options
for X11 and fractional scaling.

[FEATURE_PARITY.md](FEATURE_PARITY.md) lists every feature and how it's
checked.

## Architecture

| Where | What |
|---|---|
| `crates/core/src/data/` | Sites, API parsing, comments, settings, bookmarks. No UI |
| `crates/core/src/engine/` | Network work: state, images, video streaming, downloads |
| `crates/core/src/view.rs` | What each list row shows |
| `src/` | The objects QML uses, through [cxx-qt](https://github.com/KDAB/cxx-qt) |
| `cpp/` | What needs Qt's C++ API: list models, image providers, the video source, desktop integration |
| `qml/theme/` | Every color, size and duration |
| `qml/components/` | The Iris controls |
| `qml/shell/`, `browse/`, `thread/`, `viewer/`, `pages/`, `dialogs/` | The window's parts |
| `data/` | Icons, desktop entry, metainfo |
| `packaging/` | Arch, Debian, Fedora, AppImage and Flatpak packaging |

Text from sites is untrusted: comments are parsed into a small tree and
written out again as escaped markup with no images or scripts, everything
else is shown as plain text, and only web and mail links can leave the app.

The controls are Channex's own, built on Qt Quick Templates. Kirigami isn't
used: it would add KDE Frameworks to every install for components that Iris
restyles anyway.

## History

Channex started as a Tauri + React app, was rebuilt in Qt 6 / QML (last
commit `7cef950`), then in GTK 4 / libadwaita (version 0.2.0; last commit
`721f0f3`), and is now Qt 6 again, on the Rust core of the GTK version.

## AI usage disclaimer

Parts of this project (code, documentation, and/or assets) were written or assisted by AI tools. Review changes accordingly.
