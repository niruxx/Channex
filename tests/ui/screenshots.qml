import QtQuick
import io.github.niruxx.Channex

/// Takes the README's pictures, of the mock site:
///
///   tests/ui/run.sh tests/ui/screenshots.qml screenshots
///
/// They end up in target/uitest/screenshots/shots.
QtObject {
    id: t

    property var app
    property var dev
    property int at: 0

    function shot(name) { dev.grab(dev.env("SHOTS") + "/" + name + ".png") }

    // Each is given time to load and come to rest before the next.
    readonly property var steps: [
        () => App.openThread("mock", "3", "994610"),
        () => shot("thread"),
        () => { Backend.setSetting("catalogViewMode", "grid"); app.listWidth = 620 },
        () => shot("catalog"),
        () => App.viewerRequested(App.feed.files, 4),
        () => { shot("viewer"); dev.key("Escape"); App.showSettings("appearance") },
        () => shot("preferences"),
        () => { App.goBack(); Backend.setSetting("theme", "yotsuba"); Backend.setSetting("catalogViewMode", "list"); app.listWidth = 390 },
        () => shot("skins"),
        () => { app.close(); dev.finish(0) }
    ]
    property Timer timer: Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: t.steps[t.at++]()
    }
}
