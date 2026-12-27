import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A sidebar row: an icon or a bold code, a title, and a count.
T.AbstractButton {
    id: item

    property string iconName
    /// "/g/", shown in bold before the title.
    property string code
    property bool current: false
    property int badge: 0
    property bool badgeStrong: false
    property string tip

    implicitHeight: Theme.rowHeight
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    Accessible.role: Accessible.ListItem
    Accessible.name: (code ? code + " " : "") + text
    Accessible.selected: current

    contentItem: Item {
        transform: Translate {
            x: Theme.animated && item.hovered && !item.current ? 3 : 0
            Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        }
        IrisIcon {
            id: glyph
            visible: item.iconName !== ""
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            name: item.iconName
            color: item.current ? Theme.accent : Theme.textSecondary
            scale: !Theme.animated ? 1 : item.down ? 0.85 : item.hovered ? 1.12 : 1
            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
        }
        IrisText {
            id: codeText
            visible: item.code !== ""
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            text: item.code
            font.weight: Font.Bold
        }
        IrisText {
            x: item.code ? Math.max(58, codeText.x + codeText.implicitWidth + 8) : item.iconName ? 40 : 12
            width: parent.width - x - (pill.visible ? pill.width + 14 : dot.visible ? 24 : 10)
            anchors.verticalCenter: parent.verticalCenter
            text: item.text
            color: item.current || !item.code ? Theme.text : Theme.textSecondary
        }
        Rectangle {
            id: dot
            visible: item.current && !pill.visible
            onVisibleChanged: if (visible && Theme.animated) arrive.restart()
            NumberAnimation { id: arrive; target: dot; property: "scale"; from: 0; to: 1; duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 3 }
            anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter }
            width: 6
            height: 6
            radius: 3
            color: Theme.accent
        }
        Rectangle {
            id: pill
            visible: item.badge > 0
            Pop { target: pill; value: item.badge }
            Behavior on color { ColorAnimation { duration: Theme.normal } }
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            height: 18
            width: Math.max(height, number.implicitWidth + 12)
            radius: 9
            color: item.badgeStrong ? Theme.accent : Theme.pressed
            IrisText {
                id: number
                anchors.centerIn: parent
                text: item.badge
                color: item.badgeStrong ? Theme.accentText : Theme.textSecondary
                font { pixelSize: Theme.fontTiny; weight: Font.DemiBold }
            }
        }
    }
    background: Rectangle {
        radius: Theme.radiusM
        color: item.current ? Theme.selected : item.down ? Theme.pressed : item.hovered ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        PressGlow { control: item }
        FocusRing { control: item; anchors.margins: 0 }
    }
    IrisTooltip {
        text: item.tip
        visible: item.tip !== "" && item.hovered && !item.down
        delay: 800
    }
}
