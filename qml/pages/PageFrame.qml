import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A full page: a title row over scrolling content of a readable width.
Rectangle {
    id: frame

    property string title
    property int contentWidth: 760
    property alias buttons: extra.data
    default property alias content: body.data
    property alias scroller: scroller

    color: Theme.background

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Theme.spaceM
            spacing: Theme.spaceS
            IrisIconButton {
                objectName: "pageBack"
                iconName: "back"
                tip: qsTr("Back")
                shortcutText: "Alt+Left"
                outlined: true
                onClicked: App.canGoBack ? App.goBack() : App.page = "browse"
            }
            IrisText {
                Layout.fillWidth: true
                text: frame.title
                font { pixelSize: Theme.fontTitle; weight: Font.DemiBold }
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            RowLayout { id: extra; spacing: Theme.spaceS }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }
        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: body.implicitHeight + Theme.spaceXl * 2
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: IrisScrollBar {}
            ColumnLayout {
                id: body
                x: Math.max(Theme.spaceL, (scroller.width - width) / 2)
                y: Theme.spaceL
                width: Math.min(frame.contentWidth, scroller.width - Theme.spaceL * 2)
                spacing: Theme.spaceM
            }
        }
    }
}
