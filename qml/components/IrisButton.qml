import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.Button {
    id: button

    /// Name of an icon to show before the text.
    property string iconName
    /// The main action of a dialog or page.
    property bool primary: false
    /// No background until hovered.
    property bool flat_: false
    property bool danger: false
    property string tip

    implicitHeight: Theme.controlHeight
    implicitWidth: Math.max(implicitHeight, contentItem.implicitWidth + leftPadding + rightPadding)
    leftPadding: 14
    rightPadding: 14
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1 : 0.45
    hoverEnabled: true
    scale: down && Theme.animated ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    Accessible.name: text

    readonly property color ink: primary ? Theme.accentText : danger ? Theme.danger : flat_ ? Theme.accent : Theme.text

    contentItem: Item {
        // From the label itself: the row's own width depends on the button's.
        implicitWidth: Math.ceil(label.implicitWidth) + (button.iconName ? (button.text ? 23 : 16) : 0)
        implicitHeight: row.implicitHeight
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 7
            IrisIcon {
                visible: button.iconName !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: button.iconName
                color: button.ink
                size: 16
                rotation: Theme.animated && button.hovered && button.iconName === "plus" ? 90 : 0
                Behavior on rotation { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            }
            IrisText {
                id: label
                visible: text !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(0, button.width - button.leftPadding - button.rightPadding - (button.iconName ? 23 : 0)))
                text: button.text
                color: button.ink
                font.weight: button.primary ? Font.DemiBold : Font.Medium
            }
        }
    }
    background: Rectangle {
        radius: Theme.radiusM
        color: button.primary
               ? Qt.darker(Theme.accent, button.down ? 1.18 : button.hovered ? 1.08 : 1)
               : button.flat_
                 ? (button.down ? Theme.pressed : button.hovered ? Theme.hover : "transparent")
                 : Theme.mix(Theme.surface, Theme.text, button.down ? 0.12 : button.hovered ? 0.07 : 0)
        border { width: button.primary || button.flat_ ? 0 : 1; color: Theme.border }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        PressGlow { control: button; ink: button.primary ? Theme.accentText : Theme.accent }
        FocusRing { control: button }
    }
    IrisTooltip {
        text: button.tip
        visible: button.tip !== "" && button.hovered
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
