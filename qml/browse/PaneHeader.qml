import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

/// The top row of a list pane: back, a title, and the pane's buttons.
RowLayout {
    id: header

    property string code
    property string title
    default property alias buttons: extra.data

    Layout.fillWidth: true
    Layout.margins: Theme.spaceM
    Layout.bottomMargin: Theme.spaceXs
    spacing: Theme.spaceS

    IrisIconButton {
        objectName: "back"
        visible: App.canGoBack
        iconName: "back"
        tip: qsTr("Back")
        shortcutText: "Alt+Left"
        outlined: true
        onClicked: App.goBack()
    }
    IrisText {
        visible: text !== ""
        text: header.code
        font { pixelSize: Theme.fontHeading + 1; weight: Font.Bold }
        color: Theme.accent
    }
    IrisText {
        Layout.fillWidth: true
        text: header.title
        font { pixelSize: Theme.fontHeading + 1; weight: Font.DemiBold }
        Accessible.role: Accessible.Heading
        Accessible.name: header.code + " " + text
        HoverHandler { id: hover }
        IrisTooltip { text: header.title; visible: hover.hovered && parent.truncated }
    }
    RowLayout { id: extra; spacing: 2 }
}
