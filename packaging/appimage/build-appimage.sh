#!/bin/sh
# Builds dist/Channex-<version>-<arch>.AppImage with linuxdeploy and its
# Qt plugin, which bundle Qt, the QML modules in use and their libraries.
#
# The AppImage runs on distros whose glibc is at least as new as the
# build machine's, so build it on the oldest system you want to support
# that still has Qt 6.8+.
#
# On first run this downloads linuxdeploy and linuxdeploy-plugin-qt from
# their GitHub releases into build/tools/.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
APPID=io.github.niruxx.Channex
VERSION=$(sed -n 's/^version = "\(.*\)"/\1/p' "$ROOT/Cargo.toml" | head -n1 | sed 's/\.0$//')
ARCH=$(uname -m)
TOOLS=$ROOT/build/tools
mkdir -p "$TOOLS"

if [ ! -x "$TOOLS/linuxdeploy-$ARCH.AppImage" ]; then
  curl -fsSL -o "$TOOLS/linuxdeploy-$ARCH.AppImage" \
    "https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-$ARCH.AppImage"
  chmod +x "$TOOLS/linuxdeploy-$ARCH.AppImage"
fi
if [ ! -x "$TOOLS/linuxdeploy-plugin-qt-$ARCH.AppImage" ]; then
  curl -fsSL -o "$TOOLS/linuxdeploy-plugin-qt-$ARCH.AppImage" \
    "https://github.com/linuxdeploy/linuxdeploy-plugin-qt/releases/download/continuous/linuxdeploy-plugin-qt-$ARCH.AppImage"
  chmod +x "$TOOLS/linuxdeploy-plugin-qt-$ARCH.AppImage"
fi

BIN=${CHANNEX_BIN:-$ROOT/target/release/channex}
if [ ! -x "$BIN" ]; then
  (cd "$ROOT" && cargo build --release --locked)
fi

APPDIR=$(mktemp -d)/AppDir
trap 'rm -rf "$(dirname "$APPDIR")"' EXIT
install -Dm755 "$BIN" "$APPDIR/usr/bin/channex"
install -Dm644 "$ROOT/data/$APPID.metainfo.xml" "$APPDIR/usr/share/metainfo/$APPID.appdata.xml"

mkdir -p "$ROOT/dist"
cd "$ROOT/dist"
# Works without FUSE (containers, CI).
export APPIMAGE_EXTRACT_AND_RUN=1
# linuxdeploy's own strip and patchelf are too old for current distributions'
# libraries: one fails, the other leaves them crashing on load.
export NO_STRIP=1
PATCHELF=${PATCHELF:-$(command -v patchelf)} || { echo "patchelf is needed" >&2; exit 1; }
export PATCHELF
# These have to match the desktop's own libwayland-client, which AppImages
# never bundle, and patching them for the bundle breaks them.
export LINUXDEPLOY_EXCLUDED_LIBRARIES="libwayland-*"
QMAKE=${QMAKE:-$(command -v qmake6 || command -v qmake-qt6)}
export QMAKE
# Where the plugin looks for the QML imports to bundle.
export QML_SOURCES_PATHS="$ROOT/qml"
# Wayland plugins: their names changed over Qt 6's life, so take what's there.
plugins=$("$QMAKE" -query QT_INSTALL_PLUGINS)
EXTRA_PLATFORM_PLUGINS=$(cd "$plugins/platforms" && ls libqwayland*.so 2>/dev/null | paste -sd ';')
export EXTRA_PLATFORM_PLUGINS
# The Qt plugin misses these, without which nothing is drawn on Wayland.
graphics=wayland-graphics-integration-client
mkdir -p "$APPDIR/usr/plugins"
cp -R "$plugins/$graphics" "$APPDIR/usr/plugins/"
export EXTRA_QT_MODULES="svg;multimedia;waylandclient"
export PATH="$TOOLS:$PATH"
export OUTPUT="Channex-$VERSION-$ARCH.AppImage"
"$TOOLS/linuxdeploy-$ARCH.AppImage" \
  --appdir "$APPDIR" \
  --desktop-file "$ROOT/data/$APPID.desktop" \
  --icon-file "$ROOT/data/icons/hicolor/scalable/apps/$APPID.svg" \
  --deploy-deps-only "$APPDIR/usr/plugins/$graphics" \
  --plugin qt \
  --output appimage
ls -la "$ROOT/dist/$OUTPUT"
