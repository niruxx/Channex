#!/bin/sh
set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/source"

# Copy build inputs so debhelper only modifies the temporary tree.
cp -R "$root/Cargo.toml" "$root/Cargo.lock" "$root/build.rs" \
  "$root/resources.qrc" "$root/src" "$root/crates" "$root/cpp" "$root/qml" "$root/data" "$work/source/"
cp -R "$root/packaging/debian/debian" "$work/source/"
(
  cd "$work/source"
  version=$(dpkg-parsechangelog -S Version)
  # Cargo's 2026.12.0 is 2026.12 here, and 0.3.0-rc1 is 0.3.0~rc1, which sorts before 0.3.0.
  cargo_version=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -n1 | sed 's/\.0$//' | tr - '~')
  if [ "${version%-*}" != "$cargo_version" ]; then
    echo "Debian changelog version $version does not match Cargo version $cargo_version" >&2
    exit 1
  fi
  cargo fetch --locked
  dpkg-buildpackage --build=binary --unsigned-changes
)
mkdir -p "$root/dist"
for package in "$work"/*.deb; do
  dpkg-deb --contents "$package"
  install -m644 "$package" "$root/dist/"
done
