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

    background: Rectangle {
        radius: Theme.radiusM
        color: Theme.surface
        border { width: field.activeFocus ? 2 : 1; color: field.invalid ? Theme.danger : field.activeFocus ? Theme.focus : Theme.border }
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
