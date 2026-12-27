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

    /// Where the icon leans while hovered: the way it points.
    readonly property point lean: !Theme.animated || !hovered ? Qt.point(0, 0) : ({
        "back": Qt.point(-2, 0), "chevron-left": Qt.point(-2, 0), "chevron-right": Qt.point(2, 0), "reply": Qt.point(-2, 0),
        "arrow-up": Qt.point(0, -2), "chevron-up": Qt.point(0, -2), "arrow-down": Qt.point(0, 2), "chevron-down": Qt.point(0, 2),
        "download": Qt.point(0, 2), "minimize": Qt.point(0, 2), "external": Qt.point(1.5, -1.5)
    })[iconName] ?? Qt.point(0, 0)
    readonly property int turn: !Theme.animated || !hovered ? 0 : ({ "refresh": 70, "settings": 90, "close": 90, "plus": 90, "undo": -40 })[iconName] ?? 0

    implicitWidth: Theme.controlHeight
    implicitHeight: Theme.controlHeight
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4
    Accessible.name: badge > 0 ? tip + ", " + badge : tip
    Accessible.role: Accessible.Button

    Behavior on opacity { NumberAnimation { duration: Theme.normal } }

    contentItem: Item {
        scale: !Theme.animated ? 1 : button.down ? 0.82 : button.hovered ? 1.1 : 1
        rotation: button.turn
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
        Behavior on rotation { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        IrisIcon {
            anchors.centerIn: parent
            transform: Translate {
                x: button.lean.x
                y: button.lean.y
                Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            }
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
        PressGlow { control: button }
        FocusRing { control: button }
    }
    Rectangle {
        id: bubble
        visible: button.badge > 0
        Pop { target: bubble; value: button.badge }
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
