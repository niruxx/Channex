pragma Singleton

import QtQuick
import io.github.niruxx.Channex

/// The one clock behind every `Waves`. They drift all the time and surge
/// while something loads, but rest when nobody would see them: every step
/// redraws the window.
QtObject {
    id: tide

    /// Set by the main window: it's in use, and nothing covers the waves.
    property bool watched: false
    /// Goes round from 0 to 2π.
    property real phase: 0
    property real speed: 0

    readonly property bool flowing: watched && Theme.animated
    readonly property bool busy: App.catalog.loading || App.feed.loading
    // Radians a second.
    readonly property real calm: 2 * Math.PI / 12
    readonly property real surge: 2 * Math.PI / 3

    readonly property Connections pages: Connections {
        target: App
        function onPageChanged() { if (tide.flowing) tide.speed = tide.surge }
    }
    // 30 steps a second are enough for something this slow, whatever the
    // screen's refresh rate.
    readonly property Timer clock: Timer {
        interval: 33
        repeat: true
        running: tide.flowing || (tide.speed > 0 && Theme.animated)
        onTriggered: {
            const wanted = !tide.flowing ? 0 : tide.busy ? tide.surge : tide.calm
            const next = tide.speed + (wanted - tide.speed) * 0.08
            tide.speed = wanted === 0 && next < 0.02 ? 0 : next
            tide.phase = (tide.phase + tide.speed * interval / 1000) % (2 * Math.PI)
        }
    }
}
