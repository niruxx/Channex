#!/bin/sh
# Runs a UI script against the real app and a mock site of its own.
#
#   tests/ui/run.sh SCRIPT.qml [PROFILE] [VAR=value…] [-- app arguments]
# FRESH=1 starts with no settings, CORRUPT=1 with broken ones and
# LEGACY=file.json with only the first Qt version's. DISPLAY_SERVER=x11 runs
# on X11 (through Xwayland), DISPLAY_SERVER=xvfb without a GPU (needs openbox),
# SCALE=1.5 with fractional scaling.
#
#   tests/ui/run.sh tests/ui/smoke.qml browse ONLY=browse PORT=47110
#
# Each profile is a folder of its own under target/uitest, so your settings,
# bookmarks and downloads are never touched, and the private D-Bus keeps the
# test away from a Channex that's already running. Runs at the same time need
# different profiles and ports (each uses PORT to PORT+2).
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
script=$(realpath "$1"); shift
mkdir -p "$root/target/uitest"
profile=$root/target/uitest/${1:-default}; [ $# -gt 0 ] && shift
while [ $# -gt 0 ] && [ "$1" != "--" ]; do export "$1"; shift; done
[ $# -gt 0 ] && shift

export PORT="${PORT:-47200}"
python3 "$root/tests/ui/mock_site.py" "$PORT" "$root/target/uitest/media" > "$root/target/uitest/mock-$PORT.log" 2>&1 &
mock=$!
trap 'kill $mock' EXIT
until grep -q ready "$root/target/uitest/mock-$PORT.log"; do kill -0 $mock; sleep 0.1; done

if [ -z "${KEEP_PROFILE:-}" ]; then rm -rf "$profile"; fi
mkdir -p "$profile/downloads" "$profile/data/channex" "$profile/cache" "$profile/config" "$profile/shots"
if [ -n "${LEGACY:-}" ]; then
    mkdir -p "$profile/data/Channex/Channex Qt"
    cp "$LEGACY" "$profile/data/Channex/Channex Qt/channex-qt-data.json"
elif [ -n "${FRESH:-}" ]; then
    : # a first run
elif [ -n "${CORRUPT:-}" ]; then
    echo '{"theme": ' > "$profile/data/channex/channex.json"
elif [ ! -e "$profile/data/channex/channex.json" ]; then
    sed "s/47100/$PORT/; s/47100/$PORT/g; s/47101/$((PORT + 1))/g; s/47102/$((PORT + 2))/g" \
        "$root/tests/ui/profile.json" > "$profile/data/channex/channex.json"
    printf '{"width":%s,"height":%s,"maximized":false,"last_site":"mock","last_board":"3"}' \
        "${WIDTH:-1536}" "${HEIGHT:-1024}" > "$profile/data/channex/window-state.json"
fi
# Downloads too: Qt finds that folder through this file, not the environment.
echo "XDG_DOWNLOAD_DIR=\"$profile/downloads\"" > "$profile/config/user-dirs.dirs"
bus=$profile/bus.conf
cat > "$bus" <<'EOF'
<busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen>
<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
EOF
export XDG_DATA_HOME="$profile/data" XDG_CACHE_HOME="$profile/cache" XDG_CONFIG_HOME="$profile/config"
export CHANNEX_DEV_SCRIPT="$script" SHOTS="$profile/shots" CHANNEX_DEV_WATCHDOG=1
export LIBGL_ALWAYS_SOFTWARE=1 QT_FORCE_STDERR_LOGGING=1 NO_AT_BRIDGE=1 QT_QPA_PLATFORMTHEME=
export XDG_RUNTIME_DIR="$profile/run"
rm -rf "$XDG_RUNTIME_DIR"; mkdir -m 700 "$XDG_RUNTIME_DIR"
unset WAYLAND_DISPLAY DISPLAY
# Only the mock can be reached: tests never contact the real sites.
export http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 no_proxy=127.0.0.1
export BUS_LOG="$profile/bus.log" SECOND_RESULT="$profile/second"

app="$root/target/${BUILD:-debug}/channex"
platform=wayland xwayland=
if [ "${DISPLAY_SERVER:-wayland}" = x11 ]; then platform=xcb xwayland=--xwayland; fi
if [ "${DISPLAY_SERVER:-wayland}" != xvfb ]; then
    # A real compositor with no screen: windows get focus, and can be
    # maximized and resized as usual.
    cat > "$profile/app.sh" <<EOF
#!/bin/sh
dbus-monitor --session "interface='org.freedesktop.Notifications'" > "$profile/bus.log" 2>&1 &
# SECOND: the arguments of another launch, while the first is running.
[ -z "${SECOND:-}" ] || (sleep 3; env -u CHANNEX_DEV_SCRIPT QT_QPA_PLATFORM=$platform timeout 10 "$app" ${SECOND:-}; echo "exit \$?" > "$profile/second") &
QT_QPA_PLATFORM=$platform "$app" "\$@"
echo \$? > "$profile/result"
EOF
    chmod +x "$profile/app.sh"
    echo 1 > "$profile/result"
    dbus-run-session --config-file="$bus" -- timeout "${LIMIT:-60}" \
        kwin_wayland --virtual $xwayland --no-lockscreen --no-global-shortcuts --width 1700 --height 1100 \
        --scale "${SCALE:-1}" --socket "test-$PORT" --exit-with-session "$profile/app.sh $*" || true
    exit "$(cat "$profile/result")"
else
    # For machines without a GPU, where KWin won't draw.
    cat > "$profile/app.sh" <<EOF
#!/bin/sh
openbox & sleep 0.5
dbus-monitor --session "interface='org.freedesktop.Notifications'" > "$profile/bus.log" 2>&1 &
[ -z "${SECOND:-}" ] || (sleep 3; env -u CHANNEX_DEV_SCRIPT timeout 10 "$app" ${SECOND:-}; echo "exit \$?" > "$profile/second") &
"$app" "\$@"
EOF
    chmod +x "$profile/app.sh"
    QT_QPA_PLATFORM=xcb xvfb-run -n "$((PORT - 47000))" -s "-screen 0 1700x1100x24" \
        dbus-run-session --config-file="$bus" -- timeout "${LIMIT:-60}" "$profile/app.sh" "$@"
fi
