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
  cargo_version=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -n1)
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
