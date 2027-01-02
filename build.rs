use std::path::{Path, PathBuf};

use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};

/// Every file with this extension under `dir`, sorted.
fn files(dir: &str, extension: &str) -> Vec<PathBuf> {
    let mut found = Vec::new();
    let mut pending = vec![PathBuf::from(dir)];
    while let Some(dir) = pending.pop() {
        println!("cargo::rerun-if-changed={}", dir.display());
        for entry in std::fs::read_dir(&dir).expect("source folder") {
            let path = entry.expect("source file").path();
            if path.is_dir() {
                pending.push(path);
            } else if path.extension().is_some_and(|e| e == extension) {
                found.push(path);
            }
        }
    }
    found.sort();
    found
}

fn main() {
    let qml = files("qml", "qml").into_iter().map(|path| {
        let singleton = std::fs::read_to_string(&path)
            .expect("QML file")
            .starts_with("pragma Singleton");
        QmlFile::from(path).singleton(singleton)
    });
    let module = QmlModule::new("io.github.niruxx.Channex")
        .version(1, 0)
        .qml_files(qml);

    // Debug builds can be driven by a script (see tests/ui).
    let dev = std::env::var("PROFILE").is_ok_and(|profile| profile != "release");
    let is_dev_driver = |path: &Path| path.file_stem().is_some_and(|name| name == "dev_driver");
    let native = ["h", "cpp"]
        .into_iter()
        .flat_map(|extension| files("cpp", extension))
        .filter(|path| dev || !is_dev_driver(path));

    // Web views are optional on distributions without Qt WebEngine.
    println!("cargo::rerun-if-env-changed=CHANNEX_NO_WEBENGINE");
    let web = std::env::var_os("CHANNEX_NO_WEBENGINE").is_none()
        && std::process::Command::new("pkg-config")
            .args(["--exists", "Qt6WebEngineQuick"])
            .status()
            .is_ok_and(|s| s.success());
    let mut qt_modules = vec![
        "DBus",
        "Multimedia",
        "Network",
        "Quick",
        "QuickControls2",
        "Svg",
        "Widgets",
    ];
    if web {
        qt_modules.push("WebEngineQuick");
    }
    let mut builder = CxxQtBuilder::new_qml_module(module)
        .files(["src/ffi.rs", "src/native.rs"])
        .cpp_files(native)
        .include_dir("cpp")
        .qrc("resources.qrc");
    for &name in &qt_modules {
        builder = builder.qt_module(name);
    }

    // SAFETY: only adds a macro that our own sources look for.
    let builder = unsafe {
        builder.cc_builder(move |cc| {
            if web {
                cc.define("CHANNEX_WEBENGINE", None);
            }
            if dev {
                cc.define("CHANNEX_DEV", None);
            }
        })
    };
    builder.build();

    // cxx-qt puts Qt's libraries before the code that needs them. GNU ld,
    // which is all some distributions have, only looks in what comes after.
    if std::env::var("CARGO_CFG_TARGET_OS").is_ok_and(|os| os == "linux") {
        for name in qt_modules.iter().chain(&["Qml", "Gui", "Core"]) {
            println!("cargo::rustc-link-arg-bins=-lQt6{name}");
        }
    }
}
