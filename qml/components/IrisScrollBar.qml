import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.ScrollBar {
    id: bar

    implicitWidth: orientation === Qt.Vertical ? 10 : 40
    implicitHeight: orientation === Qt.Vertical ? 40 : 10
    padding: 2
    minimumSize: 0.06
    visible: size < 1
    contentItem: Rectangle {
        implicitWidth: 6
        implicitHeight: 6
        opacity: bar.active || bar.hovered ? 1 : 0.65
        Behavior on opacity { NumberAnimation { duration: Theme.slow } }
        radius: 3
        color: Qt.alpha(Theme.text, bar.pressed ? 0.5 : bar.hovered ? 0.36 : 0.2)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
}
