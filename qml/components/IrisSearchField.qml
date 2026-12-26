import QtQuick
import io.github.niruxx.Channex

/// A text field with a search icon, a clear button, and `edited` once
/// typing pauses.
IrisTextField {
    id: field

    property int delay: 180
    /// The text after typing paused (or at once, on Enter or clearing).
    signal edited(string text)

    leftPadding: 34
    rightPadding: text ? 32 : 10

    function settle() {
        pause.stop()
        edited(text)
    }

    /// Adds text as if it had been typed here.
    function typeText(more) {
        insert(length, more)
        pause.restart()
    }

    onTextEdited: pause.restart()
    onAccepted: settle()
    Keys.onEscapePressed: event => {
        if (text) {
            clear()
            settle()
        } else {
            event.accepted = false
        }
    }

    Timer { id: pause; interval: field.delay; onTriggered: field.edited(field.text) }

    IrisIcon {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        name: "search"
        size: 16
        color: field.activeFocus ? Theme.accent : Theme.textMuted
    }
    IrisIconButton {
        visible: field.text !== ""
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        implicitWidth: 26
        implicitHeight: 26
        iconName: "close"
        iconSize: 13
        tip: qsTr("Clear")
        focusPolicy: Qt.NoFocus
        onClicked: {
            field.clear()
            field.settle()
        }
    }
}
