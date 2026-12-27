import QtQuick
import io.github.niruxx.Channex

/// Makes `target` spring into place when `value` changes.
QtObject {
    id: pop

    required property Item target
    property var value
    property real from: 0.6
    property bool ready: false

    onValueChanged: if (ready && Theme.animated && target.visible) run.restart()
    Component.onCompleted: ready = true

    readonly property NumberAnimation run: NumberAnimation {
        target: pop.target
        property: "scale"
        from: pop.from
        to: 1
        duration: Theme.slow
        easing.type: Easing.OutBack
        easing.overshoot: 2.2
    }
}
