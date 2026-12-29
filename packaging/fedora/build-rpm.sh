#!/bin/sh
set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
# Cargo's 2026.12.0 is 2026.12 here, and 0.3.0-rc1 is 0.3.0~rc1, which sorts before 0.3.0.
version=$(sed -n 's/^version = "\(.*\)"/\1/p' "$root/Cargo.toml" | head -n1 | sed 's/\.0$//' | tr - '~')
spec=$root/packaging/fedora/channex.spec
spec_version=$(rpmspec -q --srpm --qf '%{version}\n' "$spec")
if [ "$version" != "$spec_version" ]; then
  echo "RPM spec version $spec_version does not match Cargo version $version" >&2
  exit 1
fi

top=$(mktemp -d)
trap 'rm -rf "$top"' EXIT
source=$top/channex-$version
mkdir -p "$top/SOURCES" "$source/.cargo"
cp -R "$root/Cargo.toml" "$root/Cargo.lock" "$root/build.rs" \
  "$root/resources.qrc" "$root/src" "$root/crates" "$root/cpp" "$root/qml" "$root/data" "$source/"
(
  cd "$source"
  cargo vendor --locked > .cargo/config.toml
)
tar -czf "$top/SOURCES/channex-$version.tar.gz" -C "$top" "channex-$version"

rpmbuild --define "_topdir $top" -ba "$spec"
mkdir -p "$root/dist"
for package in "$top"/RPMS/*/channex-*.rpm "$top"/SRPMS/channex-*.src.rpm; do
  rpm -qpl "$package"
  install -m644 "$package" "$root/dist/"
done
