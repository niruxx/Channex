import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

/// A sidebar heading, with a count or a button at its end.
RowLayout {
    id: label

    property string text
    property int count: 0
    property bool busy: false
    property string actionIcon
    property string actionTip
    signal action()

    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 6
    Layout.bottomMargin: 4
    spacing: 4

    IrisText {
        Layout.fillWidth: true
        text: label.text
        color: Theme.accent
        font.weight: Font.DemiBold
        Accessible.role: Accessible.Heading
        Accessible.name: text
    }
    IrisLoadingIndicator { size: 14; running: label.busy }
    IrisText {
        visible: label.count > 0 && !label.busy
        text: label.count
        color: Theme.textMuted
        font.pixelSize: Theme.fontSmall
    }
    IrisIconButton {
        visible: label.actionIcon !== ""
        objectName: "sectionAction"
        implicitWidth: 26
        implicitHeight: 26
        iconName: label.actionIcon
        iconSize: 15
        tip: label.actionTip
        onClicked: label.action()
    }
}
