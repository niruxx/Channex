import QtQuick
import io.github.niruxx.Channex

/// A turning arc. With reduced motion it only fades.
Item {
    id: spinner

    property int size: 28
    property bool running: true
    property color color: Theme.accent

    implicitWidth: size
    implicitHeight: size
    visible: running
    Accessible.role: Accessible.Animation
    Accessible.name: qsTr("Loading")

    IrisIcon {
        id: arc
        anchors.centerIn: parent
        name: "spinner"
        size: spinner.size
        color: spinner.color
        RotationAnimator on rotation {
            running: spinner.visible && Theme.animated
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
        SequentialAnimation on opacity {
            running: spinner.visible && !Theme.animated
            loops: Animation.Infinite
            NumberAnimation { to: 0.4; duration: 1200 }
            NumberAnimation { to: 1; duration: 1200 }
        }
    }
}
