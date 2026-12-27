import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.MenuItem {
    id: item

    property string iconName
    /// Shown at the end of the row; the shortcut itself is set elsewhere.
    property string shortcutText

    // A hidden item takes no room.
    height: visible ? implicitHeight : 0
    implicitHeight: Theme.controlHeight - 2
    implicitWidth: label.implicitWidth + keys.implicitWidth + 74
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45

    contentItem: Item {
        IrisIcon {
            x: 9
            scale: item.highlighted && Theme.animated ? 1.12 : 1
            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
            anchors.verticalCenter: parent.verticalCenter
            name: item.checkable ? (item.checked ? "check" : "") : item.iconName
            color: item.checkable ? Theme.accent : Theme.textSecondary
            size: 16
        }
        IrisText {
            id: label
            x: item.highlighted && Theme.animated ? 37 : 34
            Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            width: parent.width - 34 - keys.width - 14
            anchors.verticalCenter: parent.verticalCenter
            text: item.text
        }
        IrisText {
            id: keys
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            text: item.shortcutText
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
        }
    }
    background: Rectangle {
        radius: Theme.radiusS
        color: item.highlighted ? Theme.selected : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        PressGlow { control: item }
    }
}
