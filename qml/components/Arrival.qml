import QtQuick
import io.github.niruxx.Channex

/// Brings a list's rows in from the top down after `play()`. One animation
/// serves the whole list, and rows scrolled to later are simply there.
QtObject {
    id: arrival

    required property Flickable view
    property real progress: 1

    function play() {
        if (Theme.animated)
            run.restart()
    }

    /// How far `item`, a delegate of the view, has come in: 0 to 1.
    function levelOf(item) {
        if (progress >= 1)
            return 1
        const down = (item.y - view.contentY) / Math.max(1, view.height)
        const across = item.x / Math.max(1, view.width)
        const rank = Math.max(0, Math.min(1, down * 0.85 + across * 0.15))
        return Math.max(0, Math.min(1, progress * 2 - rank))
    }

    readonly property NumberAnimation run: NumberAnimation {
        target: arrival
        property: "progress"
        from: 0
        to: 1
        duration: Theme.slow * 1.7
        easing.type: Easing.OutQuad
    }
}
