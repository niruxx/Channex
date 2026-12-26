import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.AbstractButton {
    id: button

    property string iconName
    property int iconSize: 19
    /// What it does: the tooltip, and what screen readers say.
    property string tip
    property string shortcutText
    property bool active: false
    property bool outlined: false
    /// A number on the corner, hidden at 0.
    property int badge: 0
    property color ink: active ? Theme.accent : hovered ? Theme.text : Theme.textSecondary
    property color hoverColor: Theme.hover

    implicitWidth: Theme.controlHeight
    implicitHeight: Theme.controlHeight
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4
    Accessible.name: badge > 0 ? tip + ", " + badge : tip
    Accessible.role: Accessible.Button

    contentItem: Item {
        IrisIcon {
            anchors.centerIn: parent
            name: button.iconName
            size: button.iconSize
            color: button.ink
        }
    }
    background: Rectangle {
        radius: Theme.radiusM
        color: button.down ? Theme.pressed : button.hovered ? button.hoverColor : button.active && button.outlined ? Theme.selected : "transparent"
        border { width: button.outlined ? 1 : 0; color: Theme.border }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        FocusRing { control: button }
    }
    Rectangle {
        visible: button.badge > 0
        anchors { right: parent.right; top: parent.top; margins: 1 }
        height: 15
        width: Math.max(height, count.implicitWidth + 8)
        radius: height / 2
        color: Theme.accent
        IrisText {
            id: count
            anchors.centerIn: parent
            text: button.badge > 99 ? "99+" : button.badge
            color: Theme.accentText
            font { pixelSize: 10; weight: Font.Bold }
        }
    }
    IrisTooltip {
        text: button.shortcutText ? button.tip + "  " + button.shortcutText : button.tip
        visible: button.tip !== "" && button.hovered && !button.down
    }
}
