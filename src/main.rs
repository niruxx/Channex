//! Channex's Qt 6 front end. The work is split three ways:
//!
//! - `channex-core` (crates/core): sites, threads, bookmarks, downloads and
//!   streaming, with no UI in it;
//! - this crate: the objects QML talks to (`ffi`, `backend`, `catalog`, …)
//!   and the C++ they need (cpp/);
//! - qml/: everything on screen.

mod backend;
mod catalog;
mod convert;
mod downloads;
mod ffi;
mod lists;
mod media;
mod native;
mod reply;
mod thread;

use cxx_qt_lib::QString;

const HELP: &str = "\
Channex, a native imageboard browser

Usage: channex [THREAD-URL]

Options:
  -h, --help     Show this help
  -V, --version  Show the version";

/// Releases are named by year and month. Cargo wants a third number, which is
/// only shown when a month has more than one release.
fn version() -> &'static str {
    let version = env!("CARGO_PKG_VERSION");
    version.strip_suffix(".0").unwrap_or(version)
}

fn main() {
    let mut url = String::new();
    for arg in std::env::args().skip(1) {
        match arg.as_str() {
            "-h" | "--help" => return println!("{HELP}"),
            "-V" | "--version" => return println!("channex {}", version()),
            option if option.starts_with('-') => {
                eprintln!("channex: unknown option {option}\n\n{HELP}");
                std::process::exit(2);
            }
            _ => url = arg,
        }
    }
    let version = QString::from(version());
    std::process::exit(native::ffi::runApp(&version, &QString::from(&url)));
}
