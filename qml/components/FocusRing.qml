import QtQuick
import io.github.niruxx.Channex

/// The outline around whatever the keyboard is on.
Rectangle {
    id: ring

    property Item control: parent

    anchors.fill: parent
    anchors.margins: -2
    visible: control.visualFocus ?? control.activeFocus
    color: "transparent"
    radius: Theme.radiusM + 2
    border { width: 2; color: Theme.focus }
    onVisibleChanged: if (visible && Theme.animated) appear.restart()

    ParallelAnimation {
        id: appear
        NumberAnimation { target: ring; property: "opacity"; from: 0; to: 1; duration: Theme.normal }
        NumberAnimation { target: ring; property: "scale"; from: 1.05; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
    }
}
