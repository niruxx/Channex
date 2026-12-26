import QtQuick
import io.github.niruxx.Channex

/// The outline around whatever the keyboard is on.
Rectangle {
    property Item control: parent

    anchors.fill: parent
    anchors.margins: -2
    visible: control.visualFocus ?? control.activeFocus
    color: "transparent"
    radius: Theme.radiusM + 2
    border { width: 2; color: Theme.focus }
}
