import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.Switch {
    id: control

    implicitWidth: 42
    implicitHeight: 24
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45
    indicator: Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: control.checked ? Theme.accent : Theme.mix(Theme.surface, Theme.text, control.hovered ? 0.16 : 0.1)
        border { width: control.checked ? 0 : 1; color: Theme.border }
        Behavior on color { ColorAnimation { duration: Theme.normal } }
        Rectangle {
            // Stretches towards where it will go.
            width: control.down && Theme.animated ? 23 : 18
            Behavior on width { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Theme.normal } }
            height: 18
            radius: 9
            x: 3 + control.visualPosition * (parent.width - width - 6)
            anchors.verticalCenter: parent.verticalCenter
            color: control.checked ? Theme.accentText : Theme.textSecondary
            Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        }
        FocusRing { control: control; radius: height / 2 }
    }
}
