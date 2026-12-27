import QtQuick
import io.github.niruxx.Channex

/// Runs `level` from 0 to 1 whenever `target` appears, or on `play()`. The
/// target binds its opacity and position to it.
QtObject {
    id: entrance

    required property Item target
    property bool automatic: true
    property int duration: Theme.slow
    property real level: 1

    function play() {
        if (Theme.animated && target.visible)
            run.restart()
    }

    readonly property NumberAnimation run: NumberAnimation {
        target: entrance
        property: "level"
        from: 0
        to: 1
        duration: entrance.duration
        easing.type: Easing.OutCubic
    }
    readonly property Connections watch: Connections {
        target: entrance.target
        enabled: entrance.automatic
        function onVisibleChanged() { entrance.play() }
    }
    Component.onCompleted: if (automatic) play()
}
