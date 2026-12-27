import QtQuick
import io.github.niruxx.Channex

/// The draggable line between two panes. `size` is the width of the pane
/// before it, which the arrow keys change too.
Item {
    id: handle

    property real size: 300
    property real minimum: 200
    property real maximum: 600
    property string label
    signal resized(real size)

    implicitWidth: 1
    activeFocusOnTab: true
    Accessible.role: Accessible.Splitter
    Accessible.name: label
    Accessible.focusable: true

    function move(to) {
        const size = Math.round(Math.max(minimum, Math.min(maximum, to)))
        if (size !== handle.size)
            resized(size)
    }

    Keys.onLeftPressed: move(size - 16)
    Keys.onRightPressed: move(size + 16)

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: area.pressed || area.containsMouse || handle.activeFocus ? 3 : 1
        height: parent.height
        Behavior on width { NumberAnimation { duration: Theme.fast } }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        color: area.pressed || handle.activeFocus ? Theme.accent : Theme.border
    }
    MouseArea {
        id: area

        property real grabbed

        anchors { fill: parent; leftMargin: -4; rightMargin: -4 }
        hoverEnabled: true
        cursorShape: Qt.SplitHCursor
        preventStealing: true
        onPressed: mouse => grabbed = mapToGlobal(mouse.x, 0).x - handle.size
        onPositionChanged: mouse => {
            if (pressed)
                handle.move(mapToGlobal(mouse.x, 0).x - grabbed)
        }
    }
}
