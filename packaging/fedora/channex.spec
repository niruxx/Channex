# Fedora / RHEL-family package, built from source. Needs Qt 6.8+.
# Build with packaging/fedora/build-rpm.sh.
Name:           channex
Version:        2026.12.1
Release:        1%{?dist}
Summary:        Native Qt 6 viewer for chan-style imageboards
License:        LicenseRef-unknown
URL:            https://github.com/niruxx/Channex
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  cargo
BuildRequires:  rust
BuildRequires:  gcc-c++
BuildRequires:  cmake
BuildRequires:  qt6-qtbase-devel >= 6.8
BuildRequires:  qt6-qtdeclarative-devel >= 6.8
BuildRequires:  qt6-qtmultimedia-devel >= 6.8
BuildRequires:  qt6-qtsvg-devel >= 6.8
BuildRequires:  qt6-qtwebengine-devel >= 6.8
BuildRequires:  desktop-file-utils
BuildRequires:  make

# The QML modules, which automatic dependencies don't see.
Requires:       qt6-qtdeclarative%{?_isa} >= 6.8
Requires:       qt6-qtmultimedia%{?_isa} >= 6.8
Requires:       ca-certificates
Recommends:     qt6-qtimageformats

%global appid io.github.niruxx.Channex
# Rust binaries don't produce useful debuginfo packages here.
%global debug_package %{nil}
# GCC's LTO objects from the bundled TLS library can't be linked by Rust.
%global _lto_cflags %{nil}

%description
Browse 4chan, 8kun, Lainchan and other 4chan-API-compatible or LynxChan
imageboards in a native app: catalogs, threads with quote
previews, bookmarks, downloads, a media viewer, and classic skins.

%prep
%autosetup

%build
cargo build --release --frozen

%install
install -Dm755 target/release/channex %{buildroot}%{_bindir}/channex
install -Dm644 data/%{appid}.desktop %{buildroot}%{_datadir}/applications/%{appid}.desktop
install -Dm644 data/%{appid}.metainfo.xml %{buildroot}%{_datadir}/metainfo/%{appid}.metainfo.xml
install -Dm644 data/icons/hicolor/scalable/apps/%{appid}.svg %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/%{appid}.svg

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/%{appid}.desktop
cargo test --workspace --release --frozen

%files
%{_bindir}/channex
%{_datadir}/applications/%{appid}.desktop
%{_datadir}/metainfo/%{appid}.metainfo.xml
%{_datadir}/icons/hicolor/scalable/apps/%{appid}.svg

%changelog
* Thu Dec 31 2026 niruxxdaboi <perezkyle6@gmail.com> - 2026.12.1-1
- Update time to 0.3.47 and require Rust 1.88.

* Tue Dec 29 2026 niruxxdaboi <perezkyle6@gmail.com> - 2026.12-1
- First full release of Iris, the Qt 6 interface
- Versions are now the year and month of the release

* Sun Dec 27 2026 niruxxdaboi <perezkyle6@gmail.com> - 1.0.0~rc1-1
- The waves behind the header and sidebar drift all the time
- Reply drafts are kept however quickly the dialog is closed

* Sun Dec 27 2026 niruxxdaboi <perezkyle6@gmail.com> - 0.3.0~rc1-1
- Qt 6 interface, Iris, replacing GTK 4 and libadwaita

* Wed Nov 04 2026 niruxxdaboi <perezkyle6@gmail.com> - 0.2.0-1
- GTK 4 + libadwaita rewrite in Rust
