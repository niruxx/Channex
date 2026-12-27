import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A multi-line text field that scrolls inside its frame.
Rectangle {
    id: frame

    property alias text: area.text
    property alias placeholderText: area.placeholderText
    property alias area: area
    property string label

    implicitHeight: 150
    radius: Theme.radiusM
    color: Theme.surface
    border { width: area.activeFocus ? 2 : 1; color: area.activeFocus ? Theme.focus : Theme.border }
    Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    Rectangle {
        anchors { fill: parent; margins: -3 }
        radius: parent.radius + 3
        color: "transparent"
        border { width: 3; color: Qt.alpha(Theme.focus, 0.28) }
        opacity: area.activeFocus ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    }

    Flickable {
        id: flick
        anchors { fill: parent; margins: 2 }
        clip: true
        contentWidth: width
        contentHeight: area.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: IrisScrollBar {}
        T.TextArea.flickable: T.TextArea {
            id: area
            padding: 10
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            color: Theme.text
            selectionColor: Theme.accent
            selectedTextColor: Theme.accentText
            font.pixelSize: Theme.fontBody
            selectByMouse: true
            KeyNavigation.priority: KeyNavigation.BeforeItem
            KeyNavigation.tab: nextItemInFocusChain()
            Accessible.name: frame.label
            EditMenu { id: editMenu; target: area }
            TapHandler {
                acceptedButtons: Qt.RightButton
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                onTapped: at => editMenu.popup(area, at.position.x, at.position.y)
            }
            IrisText {
                visible: !area.text && !area.preeditText
                x: area.leftPadding
                y: area.topPadding
                text: area.placeholderText
                color: Theme.textMuted
                Accessible.ignored: true
            }
        }
    }
}
