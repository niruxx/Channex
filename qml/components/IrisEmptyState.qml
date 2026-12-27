import QtQuick
import io.github.niruxx.Channex

/// Fills a view that has nothing to show, and says why.
Item {
    id: state_

    property string iconName: "search"
    property string title
    property string message
    property string actionText
    property color iconColor: Theme.accentAlt
    signal action()

    implicitHeight: column.implicitHeight
    Accessible.role: Accessible.StaticText
    opacity: entrance.level
    Entrance { id: entrance; target: state_; duration: Theme.slow * 1.5 }
    Accessible.name: title + ". " + message

    Column {
        id: column
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 360)
        spacing: Theme.spaceS
        transform: Translate { y: (1 - entrance.level) * 16 }
        IrisIcon {
            transform: Scale { origin.x: 20; origin.y: 20; xScale: 0.6 + entrance.level * 0.4; yScale: xScale }
            anchors.horizontalCenter: parent.horizontalCenter
            name: state_.iconName
            size: 40
            color: state_.iconColor
        }
        Item { width: 1; height: 2 }
        IrisText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: state_.title
            font { pixelSize: Theme.fontHeading; weight: Font.DemiBold }
        }
        IrisText {
            width: parent.width
            visible: text !== ""
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: state_.message
            color: Theme.textSecondary
            lineHeight: 1.15
        }
        Item { width: 1; height: 4; visible: action.visible }
        IrisButton {
            id: action
            objectName: "stateAction"
            anchors.horizontalCenter: parent.horizontalCenter
            visible: state_.actionText !== ""
            text: state_.actionText
            onClicked: state_.action()
        }
    }
}
