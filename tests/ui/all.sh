#!/bin/sh
# Runs every UI suite, a few at a time. Build with `cargo build` first.
#
#   tests/ui/all.sh [SUITE…]
#
# Logs and screenshots go to target/uitest/. JOBS sets how many run at once.
set -eu
cd "$(dirname "$0")/../.."
[ $# -gt 0 ] || set -- browse library viewer sites settings layout motion desktop fresh legacy corrupt directory
mkdir -p target/uitest

if [ -z "${INNER:-}" ]; then
    # The test media is made once, before the runs that share it.
    python3 tests/ui/mock_site.py --media target/uitest/media
    port=47300
    for suite in "$@"; do
        echo "$suite $port"
        port=$((port + 10))
    done | INNER=1 xargs -P "${JOBS:-4}" -L 1 "$0"
    exit
fi

script=tests/ui/smoke.qml
suite=$1 port=$2 log=target/uitest/$1.log
case $suite in
    directory) script=tests/ui/directory.qml; set -- ;;
    fresh) set -- FRESH=1 ;;
    corrupt) set -- CORRUPT=1 ;;
    legacy) set -- LEGACY=tests/ui/legacy.json ;;
    desktop) set -- "SECOND=http://127.0.0.1:$port/3/res/994624.html" ;;
    *) set -- ;;
esac
if tests/ui/run.sh "$script" "$suite" "ONLY=$suite" "PORT=$port" "$@" > "$log" 2>&1; then
    grep '^PASSED' "$log"
else
    grep -E '^(FAIL|WATCHDOG)' "$log" || tail -20 "$log"
    exit 1
fi
