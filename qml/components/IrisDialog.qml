import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A modal sheet: a title, content that scrolls if it must, and buttons.
T.Popup {
    id: dialog

    property string title
    property string subtitle
    property int preferredWidth: 480
    default property alias content: body.data
    /// Buttons at the bottom, from left to right.
    property alias actions: footer.data

    parent: T.Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(preferredWidth, (parent?.width ?? 0) - 32)
    height: Math.min(implicitHeight, (parent?.height ?? 0) - 32)
    implicitHeight: contentItem.implicitHeight
    modal: true
    focus: true
    padding: 0
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    T.Overlay.modal: Rectangle {
        color: Theme.scrim
        radius: dialog.parent?.Window.window?.cornerRadius ?? 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.normal }
        NumberAnimation { property: "scale"; from: Theme.animated ? 0.92 : 1; to: 1; duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: Theme.normal }
        NumberAnimation { property: "scale"; to: Theme.animated ? 0.96 : 1; duration: Theme.normal; easing.type: Easing.InCubic }
    }

    background: Rectangle {
        color: Theme.sidebar
        radius: Theme.radiusL
        border.color: Theme.border
    }
    contentItem: ColumnLayout {
        spacing: 0
        Accessible.role: Accessible.Dialog
        Accessible.name: dialog.title

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Theme.spaceL
            Layout.bottomMargin: Theme.spaceS
            ColumnLayout {
                spacing: 3
                IrisText {
                    Layout.fillWidth: true
                    text: dialog.title
                    font { pixelSize: Theme.fontTitle; weight: Font.DemiBold }
                }
                IrisText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: dialog.subtitle
                    color: Theme.textSecondary
                    wrapMode: Text.Wrap
                }
            }
            IrisIconButton {
                Layout.alignment: Qt.AlignTop
                iconName: "close"
                iconSize: 16
                tip: qsTr("Close")
                onClicked: dialog.close()
            }
        }
        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: body.implicitHeight + Theme.spaceS * 2
            contentHeight: implicitHeight
            clip: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: IrisScrollBar {}
            ColumnLayout {
                id: body
                x: Theme.spaceL
                y: Theme.spaceS
                width: scroller.width - Theme.spaceL * 2
                spacing: Theme.spaceM
            }
        }
        RowLayout {
            id: footer
            Layout.fillWidth: true
            Layout.margins: Theme.spaceL
            Layout.topMargin: Theme.spaceS
            visible: children.length > 0
            spacing: Theme.spaceS
        }
    }
}
