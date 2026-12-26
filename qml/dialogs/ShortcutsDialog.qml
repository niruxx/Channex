import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

IrisDialog {
    title: qsTr("Keyboard Shortcuts")
    preferredWidth: 460

    Repeater {
        model: [
            { name: qsTr("Browsing"), keys: [
                [qsTr("Search"), "Ctrl+F"], [qsTr("Refresh"), "F5"], [qsTr("Bookmark thread"), "Ctrl+D"], [qsTr("Back"), "Alt+Left"],
                [qsTr("First or last post"), "Home / End"], [qsTr("Move in a list, open"), "↑ ↓ / Enter"]] },
            { name: qsTr("Window"), keys: [
                [qsTr("Bookmarks"), "Ctrl+B"], [qsTr("Downloads"), "Ctrl+J"], [qsTr("Settings"), "Ctrl+,"], [qsTr("Show or hide the sidebar"), "F9"],
                [qsTr("Show or hide the thread list"), "Shift+F9"], [qsTr("Full screen"), "F11"], [qsTr("Keyboard shortcuts"), "Ctrl+?"],
                [qsTr("Close window"), "Ctrl+W"], [qsTr("Quit"), "Ctrl+Q"]] },
            { name: qsTr("Media Viewer"), keys: [
                [qsTr("Previous or next file"), "← / →"], [qsTr("Zoom"), "+ / − / 0"], [qsTr("Zoom with the mouse"), "Ctrl+Scroll"],
                [qsTr("Play or pause"), "Space"], [qsTr("Mute"), "M"], [qsTr("Save"), "S"], [qsTr("Full screen"), "F"], [qsTr("Close"), "Esc"]] }
        ]
        ColumnLayout {
            id: group
            required property var modelData
            Layout.fillWidth: true
            spacing: 6
            IrisText { text: group.modelData.name; color: Theme.accent; font.weight: Font.DemiBold }
            Repeater {
                model: group.modelData.keys
                RowLayout {
                    id: line
                    required property var modelData
                    Layout.fillWidth: true
                    IrisText { Layout.fillWidth: true; text: line.modelData[0] }
                    Rectangle {
                        implicitWidth: keys.implicitWidth + 14
                        implicitHeight: keys.implicitHeight + 6
                        radius: Theme.radiusS
                        color: Theme.surface
                        border.color: Theme.border
                        IrisText { id: keys; anchors.centerIn: parent; text: line.modelData[1]; color: Theme.textSecondary; font.pixelSize: Theme.fontSmall }
                    }
                }
            }
        }
    }
}
