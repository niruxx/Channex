pragma Singleton

import QtQuick
import io.github.niruxx.Channex

/// Party hats on October 1st, 4chan's birthday, as the site does it.
QtObject {
    /// Set by UI tests to pretend it's the day.
    property bool pretend: false
    readonly property bool today: (Backend.settings.birthdayHats ?? true) && (pretend || isTheDay)
    property bool isTheDay: check()
    readonly property Timer timer: Timer {
        interval: 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: Birthday.isTheDay = Birthday.check()
    }

    function check() {
        const now = new Date()
        return now.getMonth() === 9 && now.getDate() === 1
    }
}
