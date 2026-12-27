import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.TextField {
    id: field

    property string label: placeholderText
    property bool invalid: false

    implicitHeight: Theme.controlHeight
    implicitWidth: 200
    leftPadding: 11
    rightPadding: 11
    verticalAlignment: TextInput.AlignVCenter
    color: Theme.text
    placeholderTextColor: Theme.textMuted
    selectionColor: Theme.accent
    selectedTextColor: Theme.accentText
    font.pixelSize: Theme.fontBody
    selectByMouse: true
    Accessible.name: label
    transform: Translate { id: nudge }
    onInvalidChanged: if (invalid && Theme.animated) shake.restart()

    SequentialAnimation {
        id: shake
        NumberAnimation { target: nudge; property: "x"; to: -6; duration: 45 }
        NumberAnimation { target: nudge; property: "x"; to: 5; duration: 70 }
        NumberAnimation { target: nudge; property: "x"; to: -3; duration: 60 }
        NumberAnimation { target: nudge; property: "x"; to: 0; duration: 50 }
    }

    background: Rectangle {
        radius: Theme.radiusM
        color: Theme.surface
        border { width: field.activeFocus ? 2 : 1; color: field.invalid ? Theme.danger : field.activeFocus ? Theme.focus : Theme.border }
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
        Rectangle {
            anchors { fill: parent; margins: -3 }
            radius: parent.radius + 3
            color: "transparent"
            border { width: 3; color: Qt.alpha(field.invalid ? Theme.danger : Theme.focus, 0.28) }
            opacity: field.activeFocus ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        }
    }
    IrisText {
        visible: !field.text && !field.preeditText
        x: field.leftPadding
        width: field.width - field.leftPadding - field.rightPadding
        height: field.height
        verticalAlignment: Text.AlignVCenter
        text: field.placeholderText
        color: field.placeholderTextColor
        Accessible.ignored: true
    }
    EditMenu { id: editMenu; target: field }
    TapHandler {
        acceptedButtons: Qt.RightButton
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        onTapped: at => editMenu.popup(field, at.position.x, at.position.y)
    }
}
